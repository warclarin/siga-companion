/// The languages the app speaks.
enum Language {
  english('en', 'English'),
  filipino('fil', 'Filipino');

  const Language(this.code, this.label);

  final String code;

  /// In the language itself, so that anyone can find their own.
  final String label;
}

/// The language of every text the app shows. Change it through
/// languageProvider, which also updates what is on the screen.
Language appLanguage = Language.english;

/// A text in both languages, side by side so that none can be forgotten.
String t(String english, String filipino) => switch (appLanguage) {
  Language.english => english,
  Language.filipino => filipino,
};
