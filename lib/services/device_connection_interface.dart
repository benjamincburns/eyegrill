import 'package:eyegrill/models/device_state.dart';

abstract class IDeviceConnection {
  /// Stream of device state updates containing connection status, temperatures, etc.
  Stream<DeviceState> get stateStream;

  /// Get the current state synchronously
  DeviceState get currentState;

  /// Start scanning and connect to the device
  Future<void> connect();

  /// Disconnect from the device
  Future<void> disconnect();

  /// Re-enable real-time temperature notifications
  Future<void> enableRealtimeTemperatures();

  /// Fetch the current battery voltage
  Future<void> readBattery();

  /// Put device alarms into silent mode
  Future<void> sendSilenceCommand();

  /// Factory reset the device
  Future<void> factoryReset();

  /// Set device display to Celsius or Fahrenheit
  Future<void> setUnitPreference({required bool isFahrenheit});
}
