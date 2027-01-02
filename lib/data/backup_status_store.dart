import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'backup_status.dart';

/// Keeps when the last backup was made on this device. Not part of a backup.
class BackupStatusStore {
  static const _key = 'backup_status';

  Future<BackupStatus> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      return switch (jsonDecode(prefs.getString(_key) ?? '{}')) {
        final Map<String, dynamic> json => BackupStatus.fromJson(json),
        _ => const BackupStatus(),
      };
    } on FormatException {
      return const BackupStatus();
    }
  }

  Future<void> save(BackupStatus status) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, jsonEncode(status.toJson()))) {
      throw Exception('Could not write $_key.');
    }
  }
}
