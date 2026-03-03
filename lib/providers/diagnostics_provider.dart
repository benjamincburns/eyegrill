import 'package:flutter/foundation.dart';

class DiagnosticLog {
  final DateTime timestamp;
  final String message;
  final LogSeverity severity;

  DiagnosticLog({required this.message, this.severity = LogSeverity.info})
    : timestamp = DateTime.now();

  String get formattedTime =>
      "${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}:${timestamp.second.toString().padLeft(2, '0')}";
}

enum LogSeverity { info, warning, error, bleComms }

class DiagnosticsProvider with ChangeNotifier {
  final List<DiagnosticLog> _logs = [];
  final int _maxLogs = 500;

  List<DiagnosticLog> get logs => List.unmodifiable(_logs);

  void log(String message, {LogSeverity severity = LogSeverity.info}) {
    _logs.insert(0, DiagnosticLog(message: message, severity: severity));
    if (_logs.length > _maxLogs) {
      _logs.removeLast();
    }
    notifyListeners();
  }

  void clear() {
    _logs.clear();
    notifyListeners();
  }
}
