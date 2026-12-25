import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/core/widgets/surfaces.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/accounts/accounts_hero.dart';

import '../../helpers.dart';

Finder inHero(Finder finder) =>
    find.descendant(of: find.byType(AccountsHero), matching: finder);

void main() {
  const accounts = [home, SavedAccount(id: 'rental', nickname: 'Rental')];
  final december = DateTime(2026, 12);
  final november = DateTime(2026, 11);
  final past = DateTime(2026, 12, 24);
  final overdue = bill('1', period: november, amount: 2184.35, dueDate: past);
  final unpaid = bill(
    '2',
    accountId: 'rental',
    period: december,
    amount: 18742.6,
  );
  final paid = bill('3', period: december, dueDate: past, paid: true);
  final deletedAccounts = bill('4', accountId: 'gone', period: december);

  for (final (bills, total, count, late) in [
    ([unpaid, paid], '₱18,742.60', '1 unpaid bill', null),
    ([overdue, paid], '₱2,184.35', null, '1 bill overdue'),
    (
      [overdue, unpaid, deletedAccounts],
      '₱20,926.95',
      '2 unpaid bills',
      '1 bill overdue',
    ),
    // The status comes from the bills, not from the amount.
    ([bill('5', period: december, amount: 0)], '₱0.00', '1 unpaid bill', null),
  ]) {
    testWidgets('owed: $total, $count, $late', (tester) async {
      await pumpApp(tester, accounts: accounts, bills: bills);
      expect(inHero(find.text(total)), findsOneWidget);
      expect(
        inHero(find.textContaining('unpaid bill')),
        count == null ? findsNothing : findsOneWidget,
      );
      if (count != null) expect(inHero(find.text(count)), findsOneWidget);
      // Overdue stands out the same way as on the account screen.
      expect(
        inHero(find.byType(StatusPill)),
        late == null ? findsNothing : findsOneWidget,
      );
      if (late != null) {
        expect(inHero(find.widgetWithText(StatusPill, late)), findsOneWidget);
      }
      expect(find.byType(SuccessMark), findsNothing);
    });
  }

  testWidgets('without any bills it says how to add one', (tester) async {
    await pumpApp(tester, accounts: accounts, bills: [deletedAccounts]);
    expect(inHero(find.text('No bills yet')), findsOneWidget);
    expect(
      inHero(find.text('Add your first bill to see what is due.')),
      findsOneWidget,
    );
    expect(inHero(find.textContaining('₱')), findsNothing);
    expect(find.text('All paid up'), findsNothing);
  });

  testWidgets('celebrates when every bill is paid', (tester) async {
    await pumpApp(tester, accounts: accounts, bills: [paid]);
    expect(inHero(find.text('All paid up')), findsOneWidget);
    expect(inHero(find.byType(SuccessMark)), findsOneWidget);
    expect(inHero(find.textContaining('₱')), findsNothing);
  });

  // An overflow would fail these tests.
  for (final (state, bills) in [
    ('the total', [bill('1', period: december, amount: 1234567.89), overdue]),
    ('no bills', <Bill>[]),
    ('all paid', [paid]),
  ]) {
    testWidgets('$state fits a 320 px screen at 2x text', (tester) async {
      useNarrowLargeText(tester);
      await pumpApp(tester, accounts: accounts, bills: bills);
      expect(find.byType(AccountsHero), findsOneWidget);
    });
  }
}
