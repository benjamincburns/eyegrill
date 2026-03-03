import 'dart:async';
import 'dart:math';
import 'package:eyegrill/models/device_state.dart';
import 'package:eyegrill/services/device_connection_interface.dart';

class SimulatorService implements IDeviceConnection {
  final _stateController = StreamController<DeviceState>.broadcast();
  DeviceState _currentState = DeviceState(
    connectionState: DeviceConnectionState.disconnected,
  );

  Timer? _tempUpdateTimer;
  final Random _random = Random();

  // Simulator Controls
  bool simulateBatteryDrain = false;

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
    _updateState(
      _currentState.copyWith(connectionState: DeviceConnectionState.connecting),
    );

    // Simulate connection delay
    await Future.delayed(const Duration(seconds: 2));

    final initialReadings = List.generate(
      6,
      (index) => ProbeReading(
        index: index,
        currentTemperature: index < 2
            ? 75 + _random.nextInt(10)
            : 0, // Probe 1 & 2 have data
        hasData: index < 2,
      ),
    );

    _updateState(
      _currentState.copyWith(
        connectionState: DeviceConnectionState.connected,
        readings: initialReadings,
        firmwareVersion: "Simulated 1.0.0",
      ),
    );

    _startSimulatedTemperatures();
  }

  @override
  Future<void> disconnect() async {
    _tempUpdateTimer?.cancel();
    _updateState(
      _currentState.copyWith(
        connectionState: DeviceConnectionState.disconnected,
      ),
    );
  }

  void _startSimulatedTemperatures() {
    _tempUpdateTimer?.cancel();
    _tempUpdateTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (_currentState.connectionState != DeviceConnectionState.connected) {
        return;
      }

      final newReadings = _currentState.readings.map((reading) {
        if (!reading.hasData) return reading;

        // Randomly drift temperature up or down slightly
        int newTemp = reading.currentTemperature + (_random.nextInt(5) - 2);
        return ProbeReading(
          index: reading.index,
          currentTemperature: max(0, newTemp),
          hasData: true,
        );
      }).toList();

      int newBattery = _currentState.batteryLevel;
      if (simulateBatteryDrain && newBattery > 0) {
        newBattery -= 1;
      }

      _updateState(
        _currentState.copyWith(readings: newReadings, batteryLevel: newBattery),
      );
    });
  }

  // --- External Simulator Controls --- //

  /// Forces a connection drop for testing
  void simulateDropConnection() {
    disconnect();
  }

  /// Forces a spike in a specific probe
  void simulateTemperatureSpike(int probeIndex, int desiredTemp) {
    if (_currentState.connectionState != DeviceConnectionState.connected) {
      return;
    }

    final newReadings = List<ProbeReading>.from(_currentState.readings);
    if (probeIndex >= 0 && probeIndex < newReadings.length) {
      newReadings[probeIndex] = ProbeReading(
        index: probeIndex,
        currentTemperature: desiredTemp,
        hasData: true,
      );
    }
    _updateState(_currentState.copyWith(readings: newReadings));
  }

  void simulateUnplugProbe(int probeIndex) {
    if (_currentState.connectionState != DeviceConnectionState.connected) {
      return;
    }

    final newReadings = List<ProbeReading>.from(_currentState.readings);
    if (probeIndex >= 0 && probeIndex < newReadings.length) {
      newReadings[probeIndex] = ProbeReading(
        index: probeIndex,
        currentTemperature: 0,
        hasData: false,
      );
    }
    _updateState(_currentState.copyWith(readings: newReadings));
  }

  @override
  Future<void> enableRealtimeTemperatures() async {
    // No-op for simulator as it's always running
  }

  @override
  Future<void> factoryReset() async {
    // No-op for simulator
  }

  @override
  Future<void> readBattery() async {
    // Battery updates natively in simulator loop
  }

  @override
  Future<void> sendSilenceCommand() async {
    // No-op for simulator (managed by app state)
  }

  @override
  Future<void> setUnitPreference({required bool isFahrenheit}) async {
    // No-op for simulator (managed by app state)
  }
}
