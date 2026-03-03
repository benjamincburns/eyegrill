import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:eyegrill/models/device_state.dart';
import 'package:eyegrill/services/background_client_service.dart';
import 'package:eyegrill/services/device_connection_interface.dart';

import 'package:eyegrill/services/simulator_service.dart';
import 'package:eyegrill/services/ble_service.dart';
import 'package:eyegrill/providers/diagnostics_provider.dart';
import 'package:eyegrill/providers/alarm_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GrillEyeProvider with ChangeNotifier {
  IDeviceConnection _connectionService;
  final DiagnosticsProvider _diagnostics;
  final AlarmManager _alarmManager;

  StreamSubscription<DeviceState>? _stateSubscription;
  DeviceState _currentState = DeviceState(
    connectionState: DeviceConnectionState.disconnected,
  );

  bool _useSimulator = false;
  bool _isFahrenheit = false;

  // History tracking for charts
  final Map<int, List<FlSpot>> _probeHistory = {};

  // Custom Probe Names (index -> name string)
  final Map<int, String> _probeNames = {};

  final bool isBackground;

  GrillEyeProvider(
    this._diagnostics,
    this._alarmManager, {
    this.isBackground = false,
  }) : _connectionService = isBackground
           ? BleService()
           : BackgroundClientService() {
    _initService();
    _loadPrefs();
  }

  DeviceState get state => _currentState;
  bool get isSimulatorActive => _useSimulator;
  bool get isFahrenheit => _isFahrenheit;
  IDeviceConnection get activeConnection => _connectionService;

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _isFahrenheit = prefs.getBool('isFahrenheit') ?? false;
    notifyListeners();
  }

  Future<void> setFahrenheit(bool val) async {
    _isFahrenheit = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isFahrenheit', val);
    notifyListeners();
  }

  void _initService() {
    _stateSubscription?.cancel();
    _stateSubscription = _connectionService.stateStream.listen((newState) {
      if (newState.connectionState != _currentState.connectionState) {
        _diagnostics.log(
          "Connection changed: ${_currentState.connectionState.name} -> ${newState.connectionState.name}",
          severity: LogSeverity.bleComms,
        );
      }

      _currentState = newState.copyWith(
        isSimulator: isBackground ? _useSimulator : newState.isSimulator,
      );

      if (!isBackground) {
        _useSimulator = _currentState.isSimulator;
      }

      // Feed temperatures to Alarm Manager & History
      final tempMap = <int, int>{};
      for (var reading in _currentState.readings) {
        if (reading.hasData) {
          tempMap[reading.index] = reading.currentTemperature;
          _probeHistory.putIfAbsent(reading.index, () => []);
          _probeHistory[reading.index]!.add(
            FlSpot(
              DateTime.now().millisecondsSinceEpoch.toDouble(),
              reading.currentTemperature.toDouble(),
            ),
          );
          if (_probeHistory[reading.index]!.length > 100) {
            _probeHistory[reading.index]!.removeAt(0);
          }
        }
      }
      final nameMap = <int, String>{};
      for (var reading in _currentState.readings) {
        if (reading.hasData) {
          nameMap[reading.index] = getProbeName(reading.index);
        }
      }
      _alarmManager.checkAlarms(tempMap, probeNames: nameMap);

      notifyListeners();
    });
  }

  Future<void> toggleSimulator(bool enable) async {
    if (_useSimulator == enable) return;

    _useSimulator = enable;

    if (!isBackground) {
      if (_connectionService is BackgroundClientService) {
        (_connectionService as BackgroundClientService).simulateToggle(enable);
      }
      notifyListeners();
      return;
    }

    _diagnostics.log(
      "Switching engine. Simulator: $enable",
      severity: LogSeverity.info,
    );

    // Disconnect existing
    await _connectionService.disconnect();

    _useSimulator = enable;
    if (_useSimulator) {
      _connectionService = SimulatorService();
    } else {
      _connectionService = BleService();
    }

    _initService();
    notifyListeners();
  }

  Future<void> connect() async {
    _diagnostics.log(
      "Attempting connect using ${_useSimulator ? 'Simulator' : 'BLE Context'}",
      severity: LogSeverity.info,
    );
    try {
      await _connectionService.connect();
    } catch (e) {
      _diagnostics.log("Connect failed: $e", severity: LogSeverity.error);
    }
  }

  Future<void> disconnect() async {
    _diagnostics.log("Disconnecting...", severity: LogSeverity.info);
    await _connectionService.disconnect();
  }

  // -- Custom Probe Management -- //
  String getProbeName(int probeIndex) {
    return _probeNames[probeIndex] ?? "Probe ${probeIndex + 1}";
  }

  List<FlSpot> getHistory(int probeIndex) {
    return _probeHistory[probeIndex] ?? const [FlSpot(0, 0)];
  }

  void setProbeName(int probeIndex, String name) {
    if (name.isEmpty) {
      _probeNames.remove(probeIndex);
    } else {
      _probeNames[probeIndex] = name;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    super.dispose();
  }
}
