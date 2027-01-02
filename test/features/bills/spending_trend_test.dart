import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/bills/spending_trend.dart';

import '../../helpers.dart';

Bill _bill(int month, {String account = 'home', double amount = 100}) => bill(
  '$account $month',
  accountId: account,
  period: DateTime(2026, month),
  amount: amount,
);

void main() {
  List<(int, double)> totals(List<Bill> bills) => [
    for (final t in monthlyTotals(bills)) (t.month.month, t.total),
  ];

  test('adds up the accounts for each month, oldest first', () {
    expect(
      totals([
        _bill(12, amount: 30),
        _bill(11, amount: 10),
        _bill(11, account: 'rental', amount: 5),
        _bill(12, account: 'rental', amount: 2),
      ]),
      [(11, 15), (12, 32)],
    );
  });

  test('a month that misses an account is left out', () {
    expect(
      totals([
        for (final month in [9, 10, 11, 12]) _bill(month),
        for (final month in [9, 11]) _bill(month, account: 'rental'),
      ]),
      [(9, 200), (11, 200)],
    );
  });

  test('covers six months, also across a year', () {
    final bills = [
      for (var i = 0; i < 9; i++) bill('$i', period: DateTime(2026, 2 - i)),
    ];
    final months = monthlyTotals(bills);
    expect(months, hasLength(6));
    expect(months.first.month, DateTime(2025, 9));
    expect(months.last.month, DateTime(2026, 2));
  });

  test('no bills, no months', () => expect(monthlyTotals(const []), isEmpty));

  const accounts = [home, SavedAccount(id: 'rental', nickname: 'Rental')];

  testWidgets('Home shows the trend from three months on', (tester) async {
    await pumpApp(tester, accounts: accounts, bills: [_bill(11), _bill(12)]);
    expect(find.byType(SpendingTrend), findsNothing);

    await pumpApp(
      tester,
      accounts: accounts,
      bills: [_bill(10), _bill(11), _bill(12, amount: 250)],
    );
    expect(find.byType(SpendingTrend), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(r'from ₱100\.00 in Oct 2026 to ₱250\.00 in Dec 2026'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('large text gets the room instead', (tester) async {
    useNarrowLargeText(tester);
    await pumpApp(
      tester,
      accounts: accounts,
      bills: [_bill(10), _bill(11), _bill(12)],
    );
    expect(find.byType(SpendingTrend), findsNothing);
  });
}
