import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/features/bills/number_input.dart';

void main() {
  test('reads the ways people write an amount', () {
    const inputs = {
      '2310.8': 2310.8,
      '2,310.80': 2310.8,
      '₱2,310.80': 2310.8,
      ' ₱ 2310 ': 2310.0,
      '1,234,567.89': 1234567.89,
      '2310.': 2310.0,
      '.5': 0.5,
      '0': 0.0,
      '999999999.99': 999999999.99,
    };
    for (final MapEntry(key: input, value: number) in inputs.entries) {
      expect(parseNumber(input), number, reason: '"$input"');
    }
  });

  test('rejects anything that is not a plausible amount', () {
    const inputs = [
      '', ' ', '.', '₱', '-5', '1,23', '1,2345', ',123', '1234,567', //
      '1.2.3', '1.234,50', '12 34', 'abc', '1e5', 'NaN', 'Infinity',
      '1000000000', '1,000,000,000',
    ];
    for (final input in inputs) {
      expect(parseNumber(input), isNull, reason: '"$input"');
    }
  });

  test('a saved number is shown in full, and reads back the same', () {
    final shown = {
      2184.35: '2184.35',
      300.0: '300',
      176.25: '176.25',
      0.0: '0',
    };
    for (final MapEntry(key: number, value: text) in shown.entries) {
      expect(numberText(number), text);
      expect(parseNumber(text), number);
    }
  });
}
