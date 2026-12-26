import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'reminders.dart';

/// Keeps the user's choice of reminders on this device.
class ReminderStore {
  static const _key = 'reminder_settings';

  /// Everything is off until something was saved.
  Future<ReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      return switch (jsonDecode(prefs.getString(_key) ?? '{}')) {
        final Map<String, dynamic> json => ReminderSettings.fromJson(json),
        _ => const ReminderSettings(),
      };
    } on FormatException {
      return const ReminderSettings();
    }
  }

  Future<void> save(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, jsonEncode(settings.toJson()))) {
      throw Exception('Could not write $_key.');
    }
  }
}
