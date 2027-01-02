import 'package:shared_preferences/shared_preferences.dart';

import '../core/language.dart';

/// Keeps the user's choice of language on this device.
class LanguageStore {
  static const _key = 'language';

  /// English unless a choice was saved.
  Future<Language> load() async {
    final prefs = await SharedPreferences.getInstance();
    return Language.values.asNameMap()[prefs.getString(_key)] ??
        Language.english;
  }

  Future<void> save(Language language) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key, language.name)) {
      throw Exception('Could not write $_key.');
    }
  }
}
