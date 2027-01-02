import 'models/bill.dart';
import 'models/saved_account.dart';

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

  /// [bills] are all of the account's bills. Without one in [year], there is no
  /// [average] or [highest].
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
  /// has a bill.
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

/// One account's part of a [YearOverview].
class AccountYear {
  const AccountYear._({
    required this.account,
    required this.bills,
    required this.total,
    required this.percent,
  });

  final SavedAccount account;

  /// How many bills it has in the year. Can be 0.
  final int bills;
  final double total;

  /// Its share of the total. Null when there is nothing to take a share of.
  final double? percent;
}

/// Every account's bills for one year, added up.
class YearOverview {
  const YearOverview._({
    required this.year,
    required this.total,
    required this.accounts,
    required this.comparison,
  });

  /// Bills of accounts that are not in [accounts] are left out.
  factory YearOverview.of(
    List<SavedAccount> accounts,
    List<Bill> bills,
    int year,
  ) {
    final summaries = [
      for (final account in accounts)
        (
          account: account,
          year: YearSummary.of([
            for (final bill in bills)
              if (bill.accountId == account.id) bill,
          ], year),
        ),
    ];
    final total = summaries.fold(0.0, (sum, s) => sum + s.year.total);
    // Made for each account, so one account's bill never stands in for
    // another's.
    final shared = [for (final s in summaries) ?s.year.comparison];
    return YearOverview._(
      year: year,
      total: total,
      accounts: [
        for (final s in summaries)
          AccountYear._(
            account: s.account,
            bills: s.year.months.length,
            total: s.year.total,
            percent: total > 0 ? s.year.total / total * 100 : null,
          ),
      ]..sort(_highestFirst),
      comparison: shared.isEmpty
          ? null
          : (
              bills: shared.fold(0, (sum, c) => sum + c.months),
              change: AmountChange(
                now: shared.fold(0, (sum, c) => sum + c.change.now),
                before: shared.fold(0, (sum, c) => sum + c.change.before),
              ),
            ),
    );
  }

  final int year;
  final double total;

  /// Highest total first. Accounts without a bill in the year go last.
  final List<AccountYear> accounts;

  /// The bills whose account also has one for the same month last year, added
  /// up. Null when there are none.
  final ({int bills, AmountChange change})? comparison;

  int get bills => accounts.fold(0, (sum, account) => sum + account.bills);

  int get accountsWithBills =>
      accounts.where((account) => account.bills > 0).length;

  static int _highestFirst(AccountYear a, AccountYear b) {
    final byTotal = b.total.compareTo(a.total);
    if (byTotal != 0) return byTotal;
    final byBills = b.bills.compareTo(a.bills);
    if (byBills != 0) return byBills;
    return a.account.nickname.compareTo(b.account.nickname);
  }
}
