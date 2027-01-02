import 'models/bill.dart';

/// An amount next to the one it is compared with.
class AmountChange {
  const AmountChange({required this.now, required this.before});

  final double now;
  final double before;

  double get difference => now - before;

  /// Null when there was nothing before to take a percentage of.
  double? get percent => before > 0 ? difference / before * 100 : null;
}

/// The years that have a bill, oldest first.
List<int> yearsWithBills(List<Bill> bills) =>
    {for (final bill in bills) bill.period.year}.toList()..sort();

/// One account's bills for one year. A bill belongs to the year of its billing
/// month, whenever it was paid.
class YearSummary {
  const YearSummary._({
    required this.year,
    required this.months,
    required this.comparison,
  });

  /// [bills] are all of the account's bills, with at least one in [year].
  factory YearSummary.of(List<Bill> bills, int year) {
    final lastYear = {
      for (final bill in bills)
        if (bill.period.year == year - 1) bill.period.month: bill.amount,
    };
    final months = [
      for (final bill in bills)
        if (bill.period.year == year)
          (
            bill: bill,
            change: switch (lastYear[bill.period.month]) {
              final before? => AmountChange(now: bill.amount, before: before),
              null => null,
            },
          ),
    ]..sort((a, b) => b.bill.period.compareTo(a.bill.period));
    final shared = [for (final month in months) ?month.change];
    return YearSummary._(
      year: year,
      months: months,
      comparison: shared.isEmpty
          ? null
          : (
              months: shared.length,
              change: AmountChange(
                now: shared.fold(0, (sum, change) => sum + change.now),
                before: shared.fold(0, (sum, change) => sum + change.before),
              ),
            ),
    );
  }

  final int year;

  /// Newest first, each with the change from the same month last year if that
  /// has a bill. Never empty.
  final List<({Bill bill, AmountChange? change})> months;

  /// The months that have a bill both this year and last year, added up. Null
  /// when there are none.
  final ({int months, AmountChange change})? comparison;

  double get total => months.fold(0, (sum, month) => sum + month.bill.amount);

  double get average => total / months.length;

  /// The latest one, if several are equally high.
  Bill get highest => months
      .map((month) => month.bill)
      .reduce((a, b) => b.amount > a.amount ? b : a);

  int get missingMonths => DateTime.monthsPerYear - months.length;
}
