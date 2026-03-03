class BleCommands {
  static const List<int> cmdManualPair = [
    32,
    7,
    6,
    5,
    4,
    3,
    2,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
  ];
  static const List<int> cmdAutoPair = [
    33,
    7,
    6,
    5,
    4,
    3,
    2,
    1,
    -72,
    34,
    0,
    0,
    0,
    0,
    0,
  ];
  static const List<int> cmdReadBattery = [8, 36, 0, 0, 0, 0];
  static const List<int> cmdReadFwVersion = [8, 35, 0, 0, 0, 0];
  static const List<int> cmdSilence = [18, 3, 0, 0, 0, 0];
  static const List<int> cmdSetFahrenheit = [2, 1, 0, 0, 0, 0];
  static const List<int> cmdSetCelsius = [2, 0, 0, 0, 0, 0];
  static const List<int> cmdAlarmEnable = [-3, 1, 1, 1, 0, 0];
  static const List<int> cmdAlarmDisable = [-3, 1, 0, 1, 0, 0];
  static const List<int> cmdEnableRealtimeTemp = [11, 1, 0, 0, 0, 0];
  static const List<int> cmdFactoryReset = [4, -1, 0, 0, 0, 0];

  // Converts Java's signed bytes (-128 to 127) to Dart's unsigned 8-bit integers (0 to 255)
  static List<int> toUnsigned(List<int> signedBytes) {
    return signedBytes.map((b) => b < 0 ? b + 256 : b).toList();
  }
}
