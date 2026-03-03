enum DeviceConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
}

class ProbeReading {
  final int index;
  final int currentTemperature;
  final bool hasData;

  ProbeReading({
    required this.index,
    required this.currentTemperature,
    this.hasData = true,
  });

  Map<String, dynamic> toJson() => {
    'index': index,
    'currentTemperature': currentTemperature,
    'hasData': hasData,
  };

  factory ProbeReading.fromJson(Map<String, dynamic> json) => ProbeReading(
    index: json['index'],
    currentTemperature: json['currentTemperature'],
    hasData: json['hasData'] ?? true,
  );
}

class DeviceState {
  final DeviceConnectionState connectionState;
  final List<ProbeReading> readings;
  final int batteryLevel;
  final String firmwareVersion;
  final bool isSimulator;

  DeviceState({
    required this.connectionState,
    this.readings = const [],
    this.batteryLevel = 100,
    this.firmwareVersion = 'Unknown',
    this.isSimulator = false,
  });

  DeviceState copyWith({
    DeviceConnectionState? connectionState,
    List<ProbeReading>? readings,
    int? batteryLevel,
    String? firmwareVersion,
    bool? isSimulator,
  }) {
    return DeviceState(
      connectionState: connectionState ?? this.connectionState,
      readings: readings ?? this.readings,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      firmwareVersion: firmwareVersion ?? this.firmwareVersion,
      isSimulator: isSimulator ?? this.isSimulator,
    );
  }

  Map<String, dynamic> toJson() => {
    'connectionState': connectionState.index,
    'readings': readings.map((r) => r.toJson()).toList(),
    'batteryLevel': batteryLevel,
    'firmwareVersion': firmwareVersion,
    'isSimulator': isSimulator,
  };

  factory DeviceState.fromJson(Map<String, dynamic> json) => DeviceState(
    connectionState: DeviceConnectionState.values[json['connectionState']],
    readings: (json['readings'] as List)
        .map((r) => ProbeReading.fromJson(Map<String, dynamic>.from(r)))
        .toList(),
    batteryLevel: json['batteryLevel'],
    firmwareVersion: json['firmwareVersion'],
    isSimulator: json['isSimulator'] ?? false,
  );
}
