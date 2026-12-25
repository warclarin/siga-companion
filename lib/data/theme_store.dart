import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the user's choice of light or dark on this device.
class ThemeStore {
  static const _key = 'theme_mode';

  /// Follows the phone unless a choice was saved.
  Future<ThemeMode> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ThemeMode.values.asNameMap()[prefs.getString(_key)] ??
        ThemeMode.system;
  }

  Future<void> save(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, mode.name)) {
      throw Exception('Could not write $_key.');
    }
  }
}
