import 'dart:math';

import 'models/bill.dart';

/// A guess at a bill that has not come yet, with the lowest and highest of the
/// bills it is based on.
typedef NextBill = ({
  DateTime period,
  double amount,
  double lowest,
  double highest,
});

/// How many bills the guess is based on.
const _basedOn = 3;

/// Those bills must be from this many months, so one month may be missing.
const _within = 4;

/// The month after the latest of one account's [bills], as the average of the
/// latest three, to the nearest ₱10. Null when there are too few recent bills,
/// or when that month is long past.
NextBill? estimateNextBill(List<Bill> bills, DateTime today) {
  final newest = [...bills]..sort((a, b) => b.period.compareTo(a.period));
  if (newest.length < _basedOn) return null;
  final latest = newest.first.period;
  final period = DateTime(latest.year, latest.month + 1);
  final used = newest.take(_basedOn);
  if (used.last.period.isBefore(
        DateTime(latest.year, latest.month - _within + 1),
      ) ||
      period.isBefore(DateTime(today.year, today.month - 1))) {
    return null;
  }
  final amounts = [for (final bill in used) bill.amount];
  final average = amounts.reduce((a, b) => a + b) / _basedOn;
  return (
    period: period,
    amount: (average / 10).roundToDouble() * 10,
    lowest: amounts.reduce(min),
    highest: amounts.reduce(max),
  );
}
