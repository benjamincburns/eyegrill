import 'dart:io';
import 'package:flutter/services.dart';

class SystemRingtone {
  final String title;
  final String uri;

  SystemRingtone({required this.title, required this.uri});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SystemRingtone &&
          runtimeType == other.runtimeType &&
          uri == other.uri;

  @override
  int get hashCode => uri.hashCode;
}

class SystemRingtoneService {
  static const _channel = MethodChannel('com.example.eyegrill/ringtones');

  /// Whether the platform supports browsing system alarm sounds.
  /// Android: yes (RingtoneManager). iOS: no (Apple doesn't expose this).
  static bool get isSupported => Platform.isAndroid;

  /// Returns a list of available alarm sounds from the system.
  /// Returns an empty list on iOS (not supported by the platform).
  static Future<List<SystemRingtone>> getAlarmSounds() async {
    if (!isSupported) return [];
    try {
      final List<dynamic> result = await _channel.invokeMethod(
        'getAlarmSounds',
      );
      return result
          .cast<Map<dynamic, dynamic>>()
          .map(
            (m) => SystemRingtone(
              title: m['title'] as String,
              uri: m['uri'] as String,
            ),
          )
          .toList();
    } on PlatformException {
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Copies a system ringtone (content:// URI) to a local file that the alarm
  /// package can play. Returns the absolute file path, or null on failure.
  /// Returns null on iOS.
  static Future<String?> copyRingtoneToFile(String uri, String filename) async {
    if (!isSupported) return null;
    try {
      final String? path = await _channel.invokeMethod('copyRingtoneToFile', {
        'uri': uri,
        'filename': filename,
      });
      return path;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Plays a preview of the given ringtone URI.
  static Future<void> previewSound(String uri) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('previewSound', {'uri': uri});
    } on PlatformException {
      // Silently fail – preview is non-critical
    } on MissingPluginException {
      // Not available on this platform
    }
  }

  /// Stops any currently playing preview.
  static Future<void> stopPreview() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('stopPreview');
    } on PlatformException {
      // Silently fail
    } on MissingPluginException {
      // Not available on this platform
    }
  }
}
