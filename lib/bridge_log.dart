import 'dart:convert';

import 'package:flutter/foundation.dart';

enum LogLevel { info, warn, error }

class LogEntry {
  LogEntry(this.handler, {this.args, this.result, this.level = LogLevel.info, this.prefix = '[host]'})
    : time = DateTime.now();

  final DateTime time;
  final String handler;
  final Object? args;
  final Object? result;
  final LogLevel level;
  final String prefix;

  String get timeLabel {
    String two(int v) => v.toString().padLeft(2, '0');
    final ms = time.millisecond.toString().padLeft(3, '0');
    return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}.$ms';
  }

  @override
  String toString() {
    final buf = StringBuffer('$timeLabel ${level == LogLevel.info ? '' : '${level.name.toUpperCase()} '}$handler');
    if (args != null) buf.write(' args=${_json(args)}');
    if (result != null) buf.write(' → ${_json(result)}');
    return buf.toString();
  }

  static String _json(Object? v) {
    try {
      return jsonEncode(v);
    } catch (_) {
      return v.toString();
    }
  }
}

final ValueNotifier<List<LogEntry>> bridgeLog = ValueNotifier(const []);
final ValueNotifier<Map<String, int>> handlerCounts = ValueNotifier(const {});

void addLog(LogEntry e) {
  bridgeLog.value = [...bridgeLog.value, e];
  debugPrint('${e.prefix} $e');
}

void countCall(String handler) {
  final m = Map<String, int>.from(handlerCounts.value);
  m[handler] = (m[handler] ?? 0) + 1;
  handlerCounts.value = m;
}

void clearLog() {
  bridgeLog.value = const [];
  handlerCounts.value = const {};
}
