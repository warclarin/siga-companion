import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/next_bill.dart';

import '../helpers.dart';

/// One bill for each month counted from Jan 2026, so 12 is Dec 2026.
List<Bill> _bills(Map<int, double> amounts) => [
  for (final MapEntry(key: month, value: amount) in amounts.entries)
    bill('$month', period: DateTime(2026, month), amount: amount),
];

void main() {
  final today = DateTime(2026, 12, 25);

  test('averages the latest three bills, whatever their order', () {
    final estimate = estimateNextBill(
      _bills({12: 2400, 8: 9000, 10: 1900, 11: 2155}),
      today,
    )!;

    expect(estimate.amount, 2150);
    expect(estimate.lowest, 1900);
    expect(estimate.highest, 2400);
  });

  test('December is followed by January of the next year', () {
    final estimate = estimateNextBill(
      _bills({10: 100, 11: 100, 12: 100}),
      today,
    )!;

    expect(estimate.period, DateTime(2027));
  });

  test('reads bills on both sides of a new year', () {
    final estimate = estimateNextBill(
      _bills({11: 100, 12: 200, 13: 300}),
      DateTime(2027, 1, 31),
    )!;

    expect(estimate.period, DateTime(2027, 2));
    expect(estimate.amount, 200);
  });

  test('rounds to the nearest ten', () {
    double? amount(double each) =>
        estimateNextBill(_bills({10: each, 11: each, 12: each}), today)?.amount;

    expect(amount(2144.99), 2140);
    expect(amount(2145), 2150);
  });

  test('bills of zero give an estimate of zero', () {
    final estimate = estimateNextBill(_bills({10: 0, 11: 0, 12: 0}), today)!;

    expect(estimate.amount, 0);
    expect(estimate.highest, 0);
  });

  test('needs three bills', () {
    expect(estimateNextBill([], today), isNull);
    expect(estimateNextBill(_bills({11: 100, 12: 100}), today), isNull);
  });

  test('allows one missing month, not two', () {
    expect(estimateNextBill(_bills({9: 1, 11: 1, 12: 1}), today), isNotNull);
    expect(estimateNextBill(_bills({8: 1, 11: 1, 12: 1}), today), isNull);
  });

  test('is left out once it is more than a month behind', () {
    final bills = _bills({9: 100, 10: 100, 11: 100});

    // For Dec 2026.
    expect(estimateNextBill(bills, DateTime(2026, 12)), isNotNull);
    expect(estimateNextBill(bills, DateTime(2027, 1, 31)), isNotNull);
    expect(estimateNextBill(bills, DateTime(2027, 2)), isNull);
  });
}
