import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/account_number.dart';
import 'package:siga_companion/data/models/saved_account.dart';

/// [text] with the cursor at the "|".
TextEditingValue _value(String text) => TextEditingValue(
  text: text.replaceFirst('|', ''),
  selection: TextSelection.collapsed(offset: text.indexOf('|')),
);

String _type(String before, String after) {
  final result = AccountNumberFormatter().formatEditUpdate(
    _value(before),
    _value(after),
  );
  final cursor = result.selection.extentOffset;
  return '${result.text.substring(0, cursor)}|${result.text.substring(cursor)}';
}

void main() {
  test('shows dashes after the second and the seventh digit', () {
    for (final (digits, shown) in [
      ('', ''),
      ('1', '1'),
      ('12', '12'),
      ('123', '12-3'),
      ('1234567', '12-34567'),
      ('12345678', '12-34567-8'),
      ('1234567890', '12-34567-890'),
    ]) {
      expect(formatAccountNumber(digits), shown);
    }
  });

  test('leaves numbers in another format alone', () {
    expect(formatAccountNumber('12345678901'), '12345678901');
    expect(formatAccountNumber('AB-12 34'), 'AB-12 34');
  });

  test('a number saved with dashes is read without them', () {
    String load(String number) => SavedAccount.fromJson({
      'id': 'a',
      'nickname': 'Home',
      'accountNumber': number,
    }).accountNumber;
    expect(load('12-34567-890'), '1234567890');
    expect(load(' 12 34567 890 '), '1234567890');
    expect(load('AB-12 34'), 'AB-12 34');
  });

  test('typing adds the dashes and keeps the cursor in place', () {
    for (final (before, after, result) in [
      ('1|', '12|', '12|'),
      ('12|', '123|', '12-3|'),
      ('12-34567|', '12-345678|', '12-34567-8|'),
      // Pasted, with or without dashes.
      ('|', '1234567890|', '12-34567-890|'),
      ('|', 'No. 12-34567-890|', '12-34567-890|'),
      // Deleting the last digit after a dash also removes the dash.
      ('12-3|', '12-|', '12|'),
      // Deleting a dash steps over it.
      ('12-|34567', '12|34567', '12|-34567'),
      // In the middle.
      ('12|-34567', '129|-34567', '12-9|3456-7'),
      // Letters are ignored.
      ('12|', '12a|', '12|'),
      // More than ten digits is refused, not cut off.
      ('12-34567-890|', '12-34567-8901|', '12-34567-890|'),
      ('|', '12345678901|', '|'),
    ]) {
      expect(_type(before, after), result, reason: '$before to $after');
    }
  });
}
