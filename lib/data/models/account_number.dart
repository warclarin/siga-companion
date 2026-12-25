import 'package:flutter/services.dart';

/// How many digits an account number has.
const accountNumberLength = 10;

final _separators = RegExp(r'[\s-]');
final _onlyDigits = RegExp(r'^\d+$');

/// [number] as it is saved and copied, without dashes: payment apps want
/// only digits. A number in another format is left as it is.
String plainAccountNumber(String number) {
  final plain = number.replaceAll(_separators, '');
  return _onlyDigits.hasMatch(plain) ? plain : number.trim();
}

/// [number] as it is printed on the bill: 1234567890 -> "12-34567-890". Works
/// while it is still being typed. A number in another format is left as it is.
String formatAccountNumber(String number) {
  if (number.length > accountNumberLength || !_onlyDigits.hasMatch(number)) {
    return number;
  }
  return [
    number.substring(0, number.length.clamp(0, 2)),
    if (number.length > 2) number.substring(2, number.length.clamp(2, 7)),
    if (number.length > 7) number.substring(7),
  ].join('-');
}

/// Adds the dashes while the user types only digits.
class AccountNumberFormatter extends TextInputFormatter {
  static String _digits(String text) => text.replaceAll(RegExp(r'\D'), '');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = _digits(newValue.text);
    // Cutting off the end would quietly leave a wrong number.
    if (digits.length > accountNumberLength) return oldValue;
    final text = formatAccountNumber(digits);
    // Keep the cursor behind the same digit.
    final end = newValue.selection.extentOffset;
    final before = end < 0
        ? digits.length
        : _digits(newValue.text.substring(0, end)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: formatAccountNumber(digits.substring(0, before)).length,
      ),
    );
  }
}
