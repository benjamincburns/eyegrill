import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:alarm/alarm.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eyegrill/services/system_ringtone_service.dart';

class ProbeAlarmConfig {
  final int probeIndex;
  final int? targetTemperature;
  final int? dropTemperatureWarning;

  ProbeAlarmConfig({
    required this.probeIndex,
    this.targetTemperature,
    this.dropTemperatureWarning,
  });

  // Sentinel value to distinguish "not provided" from "explicitly null"
  static const _absent = -999999;

  ProbeAlarmConfig copyWith({
    int? targetTemperature = _absent,
    int? dropTemperatureWarning = _absent,
  }) {
    return ProbeAlarmConfig(
      probeIndex: probeIndex,
      targetTemperature: targetTemperature == _absent
          ? this.targetTemperature
          : targetTemperature,
      dropTemperatureWarning: dropTemperatureWarning == _absent
          ? this.dropTemperatureWarning
          : dropTemperatureWarning,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'probeIndex': probeIndex,
      'targetTemperature': targetTemperature,
      'dropTemperatureWarning': dropTemperatureWarning,
    };
  }

  factory ProbeAlarmConfig.fromJson(Map<String, dynamic> json) {
    return ProbeAlarmConfig(
      probeIndex: json['probeIndex'],
      targetTemperature: json['targetTemperature'],
      dropTemperatureWarning: json['dropTemperatureWarning'],
    );
  }
}

class AlarmManager with ChangeNotifier {
  // We use the `alarm` package to construct an AlarmSettings object which takes
  // care of waking the device and bypassing Do Not Disturb (if permission is granted).
  bool _overrideSilentMode = false;
  bool _isAlarming = false;
  bool _isPendingAlarmCommand = false;
  bool _isInitialized = false;
  bool _isBackgroundMode = false;
  bool _isDismissed =
      false; // User dismissed alarm, don't re-trigger until conditions clear

  // Selected alarm sound
  String? _selectedSoundUri;
  String _selectedSoundTitle = 'Device Default';
  String? _localSoundFilePath;
  String _alarmReason = '';

  // Track high water marks for "drop" logic
  final Map<int, int> _peakTemperatures = {};

  final Map<int, ProbeAlarmConfig> _configs = {};

  bool get isAlarming => _isAlarming;
  bool get overrideSilentMode => _overrideSilentMode;
  String? get selectedSoundUri => _selectedSoundUri;
  String get selectedSoundTitle => _selectedSoundTitle;
  String get alarmReason => _alarmReason;

  Future<void> init({bool isBackground = false}) async {
    _isBackgroundMode = isBackground;

    // Only the background service should initialize the alarm plugin.
    // The foreground instance never calls Alarm.set()/stop(), and
    // calling Alarm.init() from both isolates can interfere.
    if (_isBackgroundMode) {
      await Alarm.init();
      // Clear any stale alarm persisted from a previous app session
      await Alarm.stop(42);
    }

    await loadConfigs();
    await _loadSoundPreference();

    // Request basic notification permissions so alarms can be seen/heard on Android 13+
    if (!isBackground) {
      if (await Permission.notification.isDenied) {
        await Permission.notification.request();
      }
    }

    _isInitialized = true;
  }

  Future<void> _loadSoundPreference() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedSoundUri = prefs.getString('alarm_sound_uri');
    _selectedSoundTitle =
        prefs.getString('alarm_sound_title') ?? 'Device Default';
    _localSoundFilePath = prefs.getString('alarm_sound_local_path');

    // Verify the cached local file still exists
    if (_localSoundFilePath != null &&
        !File(_localSoundFilePath!).existsSync()) {
      _localSoundFilePath = null;
    }
  }

  /// Sets the alarm sound to a system ringtone. Pass null to use device default.
  Future<void> setAlarmSound(String? uri, String title) async {
    _selectedSoundUri = uri;
    _selectedSoundTitle = title;
    _localSoundFilePath = null;

    if (uri != null) {
      // Copy the system sound to a local file the alarm package can access
      _localSoundFilePath = await SystemRingtoneService.copyRingtoneToFile(
        uri,
        'selected_alarm.ogg',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    if (uri != null) {
      await prefs.setString('alarm_sound_uri', uri);
    } else {
      await prefs.remove('alarm_sound_uri');
    }
    await prefs.setString('alarm_sound_title', title);
    if (_localSoundFilePath != null) {
      await prefs.setString('alarm_sound_local_path', _localSoundFilePath!);
    } else {
      await prefs.remove('alarm_sound_local_path');
    }

    notifyListeners();
  }

  Future<void> loadConfigs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // Ensure we get the latest from disk
    final String? configsJson = prefs.getString('alarm_configs');
    if (configsJson != null) {
      final List<dynamic> decoded = jsonDecode(configsJson);
      _configs.clear();
      for (var item in decoded) {
        final config = ProbeAlarmConfig.fromJson(item as Map<String, dynamic>);
        _configs[config.probeIndex] = config;
      }
    }

    // Also reload alarm sound preference (so background isolate picks up changes)
    _localSoundFilePath = prefs.getString('alarm_sound_local_path');
    if (_localSoundFilePath != null &&
        !File(_localSoundFilePath!).existsSync()) {
      _localSoundFilePath = null;
    }
  }

  Future<void> saveConfigs() async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> encoded = _configs.values
        .map((c) => c.toJson())
        .toList();
    await prefs.setString('alarm_configs', jsonEncode(encoded));
  }

  void setOverrideSilentMode(bool override) async {
    _overrideSilentMode = override;

    if (override) {
      // Actually request permission to bypass Do Not Disturb on Android
      if (await Permission.accessNotificationPolicy.isDenied) {
        await Permission.accessNotificationPolicy.request();
      }
    }

    notifyListeners();
  }

  ProbeAlarmConfig getConfig(int probeIndex) {
    return _configs[probeIndex] ?? ProbeAlarmConfig(probeIndex: probeIndex);
  }

  Future<void> updateConfig(ProbeAlarmConfig config) async {
    _configs[config.probeIndex] = config;
    if (config.targetTemperature == null &&
        config.dropTemperatureWarning == null) {
      _peakTemperatures.remove(config.probeIndex);
    }
    await saveConfigs();
    notifyListeners();
  }

  void checkAlarms(Map<int, int> currentTemps, {Map<int, String>? probeNames}) {
    bool shouldAlarm = false;
    final reasons = <String>[];

    for (var entry in currentTemps.entries) {
      int idx = entry.key;
      int currentTemp = entry.value;
      var config = getConfig(idx);

      if (config.targetTemperature == null &&
          config.dropTemperatureWarning == null) {
        continue;
      }

      final name = probeNames?[idx] ?? 'Probe ${idx + 1}';

      // Track Peak
      if (!_peakTemperatures.containsKey(idx) ||
          currentTemp > _peakTemperatures[idx]!) {
        _peakTemperatures[idx] = currentTemp;
      }

      // Check Target Temp
      if (config.targetTemperature != null &&
          currentTemp >= config.targetTemperature!) {
        shouldAlarm = true;
        reasons.add(
          '$name: ${currentTemp}° hit target ${config.targetTemperature}°',
        );
      }

      // Check Drop Alarm (Is the fire going out?)
      if (config.dropTemperatureWarning != null &&
          _peakTemperatures[idx]! > 100) {
        if (currentTemp <= config.dropTemperatureWarning!) {
          shouldAlarm = true;
          reasons.add(
            '$name: ${currentTemp}° dropped below ${config.dropTemperatureWarning}°',
          );
        }
      }
    }

    if (!_isInitialized) return;

    final mode = _isBackgroundMode ? 'BG' : 'FG';

    // If the user dismissed the alarm, wait until conditions clear before re-arming
    if (_isDismissed) {
      if (!shouldAlarm) {
        _isDismissed = false;
      }
      return;
    }

    if (shouldAlarm && !_isAlarming && !_isPendingAlarmCommand) {
      _alarmReason = reasons.join('\n');
      debugPrint('AlarmManager[$mode]: STARTING alarm: $_alarmReason');
      _startAlarm();
    } else if (shouldAlarm && _isAlarming) {
      // Update the reason even if already alarming (temps may change)
      _alarmReason = reasons.join('\n');
    } else if (!shouldAlarm && _isAlarming && !_isPendingAlarmCommand) {
      debugPrint('AlarmManager[$mode]: STOPPING alarm (temps=$currentTemps)');
      _stopAlarm();
    }
  }

  Future<void> _startAlarm() async {
    _isPendingAlarmCommand = true;
    _isAlarming = true;
    notifyListeners();

    // Only the background service's AlarmManager should control the native alarm.
    // The foreground instance just tracks _isAlarming for UI purposes.
    if (!_isBackgroundMode) {
      _isPendingAlarmCommand = false;
      return;
    }

    try {
      final String? audioPath = _localSoundFilePath;

      final alarmSettings = AlarmSettings(
        id: 42,
        dateTime: DateTime.now().add(const Duration(milliseconds: 500)),
        assetAudioPath: audioPath,
        loopAudio: true,
        vibrate: true,
        androidFullScreenIntent: true,
        volumeSettings: VolumeSettings.fade(
          volume: 1.0,
          fadeDuration: const Duration(seconds: 3),
          volumeEnforced: _overrideSilentMode,
        ),
        notificationSettings: NotificationSettings(
          title: 'BBQ Alarm!',
          body: _alarmReason.isNotEmpty
              ? _alarmReason
              : 'A temperature threshold has been breached!',
        ),
      );

      await Alarm.set(alarmSettings: alarmSettings);
    } catch (e) {
      _isAlarming = false;
      debugPrint('AlarmManager: Failed to start alarm: $e');
    } finally {
      _isPendingAlarmCommand = false;
    }
  }

  Future<void> _stopAlarm() async {
    _isPendingAlarmCommand = true;
    _isAlarming = false;
    notifyListeners();

    if (!_isBackgroundMode) {
      _isPendingAlarmCommand = false;
      return;
    }

    try {
      await Alarm.stop(42);
    } catch (e) {
      debugPrint('AlarmManager: Failed to stop alarm: $e');
    } finally {
      _isPendingAlarmCommand = false;
    }
  }

  /// User-initiated alarm dismiss. Stops the alarm and clears configs
  /// so it doesn't immediately re-trigger.
  Future<void> dismissAlarm() async {
    _isAlarming = false;
    _isDismissed = true;
    _isPendingAlarmCommand = false;
    notifyListeners();

    if (_isBackgroundMode) {
      try {
        await Alarm.stop(42);
      } catch (e) {
        debugPrint('AlarmManager: Failed to dismiss alarm: $e');
      }
    }
  }

  @override
  void dispose() {
    if (_isBackgroundMode) {
      Alarm.stop(42);
    }
    super.dispose();
  }
}
