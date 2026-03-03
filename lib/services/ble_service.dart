import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:eyegrill/models/device_state.dart';
import 'package:eyegrill/services/device_connection_interface.dart';
import 'package:eyegrill/utils/ble_uuids.dart';
import 'package:eyegrill/utils/ble_commands.dart';

class BleService implements IDeviceConnection {
  final _stateController = StreamController<DeviceState>.broadcast();
  DeviceState _currentState = DeviceState(
    connectionState: DeviceConnectionState.disconnected,
  );

  BluetoothDevice? _connectedDevice;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;

  // Characteristic References
  BluetoothCharacteristic? _authResponseChar;
  BluetoothCharacteristic? _pairingWriteChar;
  BluetoothCharacteristic? _temperatureDataChar;
  BluetoothCharacteristic? _commandWriteChar;
  BluetoothCharacteristic? _firmwareVersionChar;

  @override
  Stream<DeviceState> get stateStream => _stateController.stream;

  @override
  DeviceState get currentState => _currentState;

  void _updateState(DeviceState newState) {
    _currentState = newState;
    if (!_stateController.isClosed) {
      _stateController.add(_currentState);
    }
  }

  @override
  Future<void> connect() async {
    if (_currentState.connectionState == DeviceConnectionState.connecting ||
        _currentState.connectionState == DeviceConnectionState.connected) {
      return;
    }

    _updateState(
      _currentState.copyWith(connectionState: DeviceConnectionState.connecting),
    );

    // Check if Bluetooth is on
    if (await FlutterBluePlus.adapterState.first == BluetoothAdapterState.off) {
      _updateState(
        _currentState.copyWith(
          connectionState: DeviceConnectionState.disconnected,
        ),
      );
      throw Exception("Bluetooth is off");
    }

    _scanSubscription = FlutterBluePlus.onScanResults.listen((results) {
      for (ScanResult r in results) {
        if (r.device.platformName.startsWith("iBBQ") ||
            r.device.platformName == "GrillEye") {
          _stopScanAndConnect(r.device);
          break;
        }
      }
    });

    FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));
  }

  Future<void> _stopScanAndConnect(BluetoothDevice device) async {
    FlutterBluePlus.stopScan();
    _connectedDevice = device;

    _connectionSubscription = device.connectionState.listen((state) async {
      if (state == BluetoothConnectionState.connected) {
        _updateState(
          _currentState.copyWith(
            connectionState: DeviceConnectionState.connected,
          ),
        );
        await _discoverServices();
      } else if (state == BluetoothConnectionState.disconnected) {
        _updateState(
          _currentState.copyWith(
            connectionState: DeviceConnectionState.disconnected,
          ),
        );
        _cleanupCharacteristics();
      }
    });

    await device.connect(autoConnect: false);
  }

  Future<void> _discoverServices() async {
    if (_connectedDevice == null) return;
    List<BluetoothService> services = await _connectedDevice!
        .discoverServices();

    for (var service in services) {
      final String serviceUuid = service.uuid.toString();

      if (serviceUuid == BleUuids.serviceBbq) {
        for (var char in service.characteristics) {
          final String charUuid = char.uuid.toString();

          if (charUuid == BleUuids.charAuthResponse) {
            _authResponseChar = char;
            await _authResponseChar!.setNotifyValue(true);
            _authResponseChar!.lastValueStream.listen(_handleAuthResponse);
          } else if (charUuid == BleUuids.charPairingWrite) {
            _pairingWriteChar = char;
          } else if (charUuid == BleUuids.charTemperatureData) {
            _temperatureDataChar = char;
          } else if (charUuid == BleUuids.charCommandWrite) {
            _commandWriteChar = char;
          }
        }
      } else if (serviceUuid == BleUuids.serviceDeviceInfo) {
        for (var char in service.characteristics) {
          if (char.uuid.toString() == BleUuids.charFirmwareVersion) {
            _firmwareVersionChar = char;
            try {
              List<int> value = await _firmwareVersionChar!.read();
              String fwString = String.fromCharCodes(value);
              _updateState(_currentState.copyWith(firmwareVersion: fwString));
            } catch (e) {
              /* ignore read failure */
            }
          }
        }
      }
    }

    // Automatically attempt pairing sequence per GrillEye protocol
    _startPairingSequence();
  }

  void _startPairingSequence() async {
    if (_pairingWriteChar == null) return;

    // Send Auto Pair Command (per java source)
    await _pairingWriteChar!.write(
      BleCommands.toUnsigned(BleCommands.cmdAutoPair),
      withoutResponse: false,
    );
  }

  void _handleAuthResponse(List<int> value) {
    if (value.isEmpty) return;
    // value[0] == 33 (0x21) usually signifies connection paired/verified
    // value[0] == 32 (0x20) is pairing key payload (ignoring for simplified impl)
    if (value[0] == 33) {
      if (value.length > 1 && value[1] == 0) {
        // Pairing successful — now enable temp and send init commands
        _onPairingSuccess();
      } else {
        // Pairing failed
        _updateState(
          _currentState.copyWith(
            connectionState: DeviceConnectionState.disconnected,
          ),
        );
        disconnect();
      }
    } else if (value[0] == 36 && value.length >= 5) {
      // Battery payload 0x24 (36)
      // Parse battery
      final ByteData data = ByteData.sublistView(Uint8List.fromList(value));
      int currentVolts = data.getUint16(1, Endian.little);
      int maxVolts = data.getUint16(3, Endian.little);

      int batteryPct = 100;
      if (maxVolts > 0) {
        batteryPct = ((currentVolts / maxVolts) * 100).clamp(0, 100).toInt();
      }
      _updateState(_currentState.copyWith(batteryLevel: batteryPct));
    }
  }

  Future<void> _onPairingSuccess() async {
    // Now enable temperature notifications (fff4)
    if (_temperatureDataChar != null) {
      await _temperatureDataChar!.setNotifyValue(true);
      _temperatureDataChar!.lastValueStream.listen(_handleTemperatureData);
    }

    // Send Read battery and enable temp
    await readBattery();
    await enableRealtimeTemperatures();
  }

  void _handleTemperatureData(List<int> value) {
    // Temperatues are little endian shorts, index/10 = actual temp
    // Empty spots indicate unplugged probes, usually returning massive distinct values
    // Max probes typically 6

    List<ProbeReading> readings = [];
    final ByteData data = ByteData.sublistView(Uint8List.fromList(value));

    int probeCount = value.length ~/ 2;
    for (int i = 0; i < probeCount; i++) {
      int rawVal = data.getUint16(i * 2, Endian.little);

      // Per Java code: valid temps are < 300C, values outside map to 'no data'
      int temp = (rawVal / 10).round();
      bool hasData = temp >= 1 && temp <= 300;

      readings.add(
        ProbeReading(index: i, currentTemperature: temp, hasData: hasData),
      );
    }
    _updateState(_currentState.copyWith(readings: readings));
  }

  void _cleanupCharacteristics() {
    _authResponseChar = null;
    _pairingWriteChar = null;
    _temperatureDataChar = null;
    _commandWriteChar = null;
    _firmwareVersionChar = null;
  }

  @override
  Future<void> disconnect() async {
    _updateState(
      _currentState.copyWith(
        connectionState: DeviceConnectionState.disconnecting,
      ),
    );

    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    await _connectedDevice?.disconnect();

    _updateState(
      _currentState.copyWith(
        connectionState: DeviceConnectionState.disconnected,
      ),
    );
  }

  @override
  Future<void> enableRealtimeTemperatures() async {
    if (_commandWriteChar == null) return;
    await _commandWriteChar!.write(
      BleCommands.toUnsigned(BleCommands.cmdEnableRealtimeTemp),
      withoutResponse: false,
    );
  }

  @override
  Future<void> factoryReset() async {
    if (_commandWriteChar == null) return;
    await _commandWriteChar!.write(
      BleCommands.toUnsigned(BleCommands.cmdFactoryReset),
      withoutResponse: false,
    );
  }

  @override
  Future<void> readBattery() async {
    if (_commandWriteChar == null) return;
    await _commandWriteChar!.write(
      BleCommands.toUnsigned(BleCommands.cmdReadBattery),
      withoutResponse: false,
    );
  }

  @override
  Future<void> sendSilenceCommand() async {
    if (_commandWriteChar == null) return;
    await _commandWriteChar!.write(
      BleCommands.toUnsigned(BleCommands.cmdSilence),
      withoutResponse: false,
    );
  }

  @override
  Future<void> setUnitPreference({required bool isFahrenheit}) async {
    if (_commandWriteChar == null) return;
    List<int> cmd = isFahrenheit
        ? BleCommands.toUnsigned(BleCommands.cmdSetFahrenheit)
        : BleCommands.toUnsigned(BleCommands.cmdSetCelsius);
    await _commandWriteChar!.write(cmd, withoutResponse: false);
  }
}
