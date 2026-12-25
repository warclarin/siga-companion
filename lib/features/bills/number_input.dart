final _number = RegExp(r'^₱?\s*((\d{1,3}(,\d{3})+|\d+)(\.\d*)?|\.\d+)$');

/// Reads a typed amount or usage, such as "2310.8" or "₱2,310.80". Null if it
/// is not a number, is negative, or is too large to be real.
double? parseNumber(String input) {
  final digits = _number.firstMatch(input.trim())?.group(1);
  if (digits == null) return null;
  final number = double.parse(digits.replaceAll(',', ''));
  return number < 1e9 ? number : null;
}

/// [number] as the user would type it, with every decimal kept.
String numberText(double number) => number == number.roundToDouble()
    ? number.toStringAsFixed(0)
    : number.toString();
