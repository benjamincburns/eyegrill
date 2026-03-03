import 'dart:async';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:eyegrill/models/device_state.dart';
import 'package:eyegrill/services/device_connection_interface.dart';

/// A proxy class that implements IDeviceConnection but routes all commands
/// to the persistent flutter_background_service isolate, where the TRUE
/// BleService is running.
class BackgroundClientService implements IDeviceConnection {
  final _stateController = StreamController<DeviceState>.broadcast();
  DeviceState _currentState = DeviceState(
    connectionState: DeviceConnectionState.disconnected,
  );

  BackgroundClientService() {
    FlutterBackgroundService().on('stateUpdate').listen((event) {
      if (event != null && event['state'] != null) {
        _currentState = DeviceState.fromJson(
          Map<String, dynamic>.from(event['state']),
        );
        _stateController.add(_currentState);
      }
    });
  }

  @override
  Stream<DeviceState> get stateStream => _stateController.stream;

  @override
  DeviceState get currentState => _currentState;

  @override
  Future<void> connect() async {
    FlutterBackgroundService().invoke('connect');
  }

  @override
  Future<void> disconnect() async {
    FlutterBackgroundService().invoke('disconnect');
  }

  /// Tells the background service to dismiss the active alarm.
  Future<void> dismissAlarm() async {
    FlutterBackgroundService().invoke('dismissAlarm');
  }

  @override
  Future<void> enableRealtimeTemperatures() async {
    FlutterBackgroundService().invoke('enableRealtimeTemperatures');
  }

  @override
  Future<void> readBattery() async {
    FlutterBackgroundService().invoke('readBattery');
  }

  @override
  Future<void> sendSilenceCommand() async {
    FlutterBackgroundService().invoke('sendSilenceCommand');
  }

  @override
  Future<void> factoryReset() async {
    FlutterBackgroundService().invoke('factoryReset');
  }

  @override
  Future<void> setUnitPreference({required bool isFahrenheit}) async {
    FlutterBackgroundService().invoke('setUnitPreference', {
      'isFahrenheit': isFahrenheit,
    });
  }

  // --- Simulator Proxy Methods ---
  Future<void> simulateDropConnection() async {
    FlutterBackgroundService().invoke('simulateDropConnection');
  }

  Future<void> simulateTemperatureSpike(int index, int temp) async {
    FlutterBackgroundService().invoke('simulateTemperatureSpike', {
      'index': index,
      'temp': temp,
    });
  }

  Future<void> simulateUnplugProbe(int index) async {
    FlutterBackgroundService().invoke('simulateUnplugProbe', {'index': index});
  }

  Future<void> simulateToggle(bool enable) async {
    FlutterBackgroundService().invoke('toggleSimulator', {'enable': enable});
  }

  /// Cleanly stops the background service, disconnects, and cancels all notifications.
  Future<void> stopService() async {
    FlutterBackgroundService().invoke('stopService');
  }
}
