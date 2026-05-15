import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

class AuditLog {
  final String timestamp;
  final String action;
  final String status;
  final String details;

  AuditLog({
    required this.timestamp,
    required this.action,
    required this.status,
    required this.details,
  });

  Map<String, dynamic> toMap() => {
    'timestamp': timestamp,
    'action': action,
    'status': status,
    'details': details,
  };

  factory AuditLog.fromMap(Map<dynamic, dynamic> map) => AuditLog(
    timestamp: map['timestamp'],
    action: map['action'],
    status: map['status'],
    details: map['details'],
  );
}

class AuditService {
  static const String _boxName = 'audit_logs';
  late Box _box;

  Future<void> init() async {
    _box = await Hive.openBox(_boxName);
  }

  Future<void> log(String action, String status, {String details = ''}) async {
    final timestamp = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
    final entry = AuditLog(
      timestamp: timestamp,
      action: action,
      status: status,
      details: details,
    );
    await _box.add(entry.toMap());
    
    // Keep only last 50 logs
    if (_box.length > 50) {
      await _box.deleteAt(0);
    }
  }

  List<AuditLog> getLogs() {
    return _box.values.map((e) => AuditLog.fromMap(e)).toList().reversed.toList();
  }

  Future<void> clear() async {
    await _box.clear();
  }
}
