import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/year_summary.dart';

import '../helpers.dart';

Bill _bill(int year, int month, double amount, {bool paid = false}) => bill(
  '$year-$month',
  period: DateTime(year, month),
  amount: amount,
  paid: paid,
);

void main() {
  test('lists the years with a bill, oldest first', () {
    expect(
      yearsWithBills([
        _bill(2026, 1, 1),
        _bill(2023, 12, 1),
        _bill(2026, 2, 1),
      ]),
      [2023, 2026],
    );
    expect(yearsWithBills([]), isEmpty);
  });

  test('adds up paid and unpaid bills of that year only', () {
    final summary = YearSummary.of([
      _bill(2025, 12, 1000),
      _bill(2026, 1, 100, paid: true),
      _bill(2026, 12, 300),
      _bill(2027, 1, 1000),
    ], 2026);

    expect(summary.total, 400);
    expect(summary.average, 200);
    expect(summary.highest.period, DateTime(2026, 12));
    expect(summary.months.map((m) => m.bill.period.month), [12, 1]);
    expect(summary.missingMonths, 10);
  });

  test('a bill belongs to its month, not to the day it was paid', () {
    final late = bill(
      'd',
      period: DateTime(2025, 12),
      paid: true,
      paidDate: DateTime(2026, 1, 5),
    );

    expect(yearsWithBills([late]), [2025]);
  });

  test('a full year has no missing months', () {
    final summary = YearSummary.of([
      for (var month = 1; month <= 12; month++) _bill(2026, month, 10),
    ], 2026);

    expect(summary.missingMonths, 0);
  });

  test('of equal months, the latest is the highest', () {
    final summary = YearSummary.of([
      _bill(2026, 3, 50),
      _bill(2026, 1, 50),
      _bill(2026, 2, 10),
    ], 2026);

    expect(summary.highest.period.month, 3);
  });

  group('compared with last year', () {
    test('counts only months with a bill in both years', () {
      final summary = YearSummary.of([
        _bill(2025, 1, 100),
        _bill(2025, 2, 100),
        _bill(2025, 3, 5000),
        _bill(2026, 1, 150),
        _bill(2026, 2, 100),
        _bill(2026, 4, 9000),
      ], 2026);

      final comparison = summary.comparison!;
      expect(comparison.months, 2);
      expect(comparison.change.now, 250);
      expect(comparison.change.before, 200);
      expect(comparison.change.difference, 50);
      expect(comparison.change.percent, 25);
      expect(summary.months.map((m) => m.change?.difference), [null, 0, 50]);
    });

    test('is left out without a shared month', () {
      expect(YearSummary.of([_bill(2026, 1, 1)], 2026).comparison, isNull);
      expect(
        YearSummary.of([_bill(2025, 2, 1), _bill(2026, 1, 1)], 2026).comparison,
        isNull,
      );
      // Two years back is not last year.
      expect(
        YearSummary.of([_bill(2024, 1, 1), _bill(2026, 1, 1)], 2026).comparison,
        isNull,
      );
    });

    test('has no percentage of zero', () {
      final summary = YearSummary.of([
        _bill(2025, 1, 0),
        _bill(2026, 1, 90),
      ], 2026);

      expect(summary.comparison!.change.difference, 90);
      expect(summary.comparison!.change.percent, isNull);
      expect(summary.months.single.change!.percent, isNull);
    });

    test('down to zero is 100% less', () {
      final summary = YearSummary.of([
        _bill(2025, 1, 90),
        _bill(2026, 1, 0),
      ], 2026);

      expect(summary.comparison!.change.percent, -100);
      expect(summary.average, 0);
    });
  });

  group('all accounts together', () {
    const rental = SavedAccount(id: 'rental', nickname: 'Rental');
    const farm = SavedAccount(id: 'farm', nickname: 'Farm');
    const accounts = [farm, home, rental];
    Bill of(String account, int year, int month, double amount) => bill(
      '$account-$year-$month',
      accountId: account,
      period: DateTime(year, month),
      amount: amount,
    );

    test('adds up each account, highest first', () {
      final overview = YearOverview.of(accounts, [
        of('home', 2026, 1, 100),
        of('rental', 2026, 1, 200),
        of('rental', 2026, 2, 100),
        of('rental', 2025, 2, 5000),
        of('deleted', 2026, 1, 9000),
      ], 2026);

      expect(overview.total, 400);
      expect(overview.bills, 3);
      expect(overview.accountsWithBills, 2);
      expect(
        [
          for (final a in overview.accounts)
            (a.account.id, a.bills, a.total, a.percent),
        ],
        [('rental', 2, 300, 75), ('home', 1, 100, 25), ('farm', 0, 0, 0)],
      );
    });

    test('has no shares of zero', () {
      final overview = YearOverview.of(accounts, [
        of('rental', 2026, 1, 0),
      ], 2026);

      expect(overview.total, 0);
      // A bill for nothing still comes before no bill.
      expect(overview.accounts.first.account.id, 'rental');
      expect(overview.accounts.map((a) => a.percent), everyElement(isNull));
    });

    test('compares only bills of the same account and month', () {
      final overview = YearOverview.of(accounts, [
        of('home', 2025, 1, 100),
        of('home', 2026, 1, 150),
        of('rental', 2025, 2, 200),
        of('rental', 2026, 2, 210),
        // Missing this year: not a saving.
        of('home', 2025, 3, 5000),
        // March is there, but for another account.
        of('rental', 2026, 3, 70),
        of('deleted', 2025, 1, 1000),
        of('deleted', 2026, 1, 1),
      ], 2026);

      final comparison = overview.comparison!;
      expect(comparison.bills, 2);
      expect(comparison.change.before, 300);
      expect(comparison.change.now, 360);
      expect(comparison.change.percent, 20);
    });

    test('compares nothing when only other accounts share a month', () {
      final overview = YearOverview.of(accounts, [
        of('home', 2025, 1, 100),
        of('rental', 2026, 1, 50),
      ], 2026);

      expect(overview.comparison, isNull);
    });

    test('has no percentage of a year that was zero', () {
      final overview = YearOverview.of(accounts, [
        of('home', 2025, 1, 0),
        of('home', 2026, 1, 50),
      ], 2026);

      expect(overview.comparison!.change.percent, isNull);
    });
  });
}
