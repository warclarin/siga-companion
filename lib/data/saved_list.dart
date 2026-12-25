import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A list kept on this device under [key], as `{"version": 1, "items": [...]}`.
///
/// When the format changes, raise [version] and convert older data in [load].
class SavedList {
  const SavedList(this.key);

  static const version = 1;

  final String key;

  /// Throws [FormatException] for data this version cannot read. The data is
  /// left as it is, so nothing the user entered is lost.
  Future<List<Map<String, dynamic>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return [];
    final items = switch (jsonDecode(raw)) {
      // Before versions existed, the list was stored on its own.
      final List<dynamic> items => items,
      {'version': version, 'items': final List<dynamic> items} => items,
      _ => throw FormatException('Cannot read the data in $key.'),
    };
    return [for (final item in items) item as Map<String, dynamic>];
  }

  Future<void> save(Iterable<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final data = jsonEncode({'version': version, 'items': items.toList()});
    var saved = false;
    try {
      saved = await prefs.setString(key, data);
    } finally {
      // It keeps the new data in memory even when the write fails.
      if (!saved) await prefs.reload();
    }
    if (!saved) throw Exception('Could not write $key.');
  }
}
