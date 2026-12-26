import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/core/format.dart';

void main() {
  test('formats pesos', () {
    expect(formatPeso(18742.6), '₱18,742.60');
    expect(formatPeso(0), '₱0.00');
    expect(formatPeso(1234567), '₱1,234,567.00');
    expect(formatPeso(-0.35), '-₱0.35');
  });

  test('formats usage without needless decimals', () {
    expect(formatKwh(176), '176 kWh');
    expect(formatKwh(1176.5), '1,176.5 kWh');
    expect(formatKwh(0), '0 kWh');
  });

  test('formats dates and months', () {
    expect(formatDate(DateTime(2027, 1, 4)), 'Jan 4, 2027');
    expect(formatMonth(DateTime(2026, 12)), 'Dec 2026');
  });

  test('days of the month read as ordinals', () {
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 30, 31].map(ordinal), [
      '1st', '2nd', '3rd', '4th', '11th', '12th', //
      '13th', '21st', '22nd', '23rd', '30th', '31st',
    ]);
  });
}
