import 'language.dart';

List<String> get monthNames => switch (appLanguage) {
  Language.english => const [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ],
  Language.filipino => const [
    'Ene', 'Peb', 'Mar', 'Abr', 'May', 'Hun', //
    'Hul', 'Ago', 'Set', 'Okt', 'Nob', 'Dis',
  ],
};

String _withCommas(String digits) =>
    digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

/// 18742.6 -> "₱18,742.60".
String formatPeso(double amount) {
  final [whole, fraction] = amount.abs().toStringAsFixed(2).split('.');
  return '${amount < 0 ? '-' : ''}₱${_withCommas(whole)}.$fraction';
}

/// 1176.5 -> "1,176.5 kWh". Whole numbers have no decimals.
String formatKwh(double kwh) {
  final [whole, fraction] = kwh.toStringAsFixed(1).split('.');
  return '${_withCommas(whole)}${fraction == '0' ? '' : '.$fraction'} kWh';
}

/// "Jan 4, 2027".
String formatDate(DateTime date) =>
    '${monthNames[date.month - 1]} ${date.day}, ${date.year}';

/// "Dec 2026".
String formatMonth(DateTime date) =>
    '${monthNames[date.month - 1]} ${date.year}';

/// 23 -> "23rd", or "ika-23" in Filipino.
String ordinal(int number) {
  if (appLanguage == Language.filipino) return 'ika-$number';
  final suffix = switch ((number % 10, number % 100)) {
    (_, 11 || 12 || 13) => 'th',
    (1, _) => 'st',
    (2, _) => 'nd',
    (3, _) => 'rd',
    _ => 'th',
  };
  return '$number$suffix';
}
