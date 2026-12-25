import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';
import 'package:siga_companion/core/widgets/app_logo.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/account_detail/account_detail_screen.dart';
import 'package:siga_companion/features/accounts/account_card.dart';
import 'package:siga_companion/features/accounts/add_account_screen.dart';
import 'package:siga_companion/features/bills/bill_form.dart';

import '../../helpers.dart';

const _rental = SavedAccount(id: 'rental', nickname: 'Rental');

Finder inCard(String nickname, Finder finder) => find.descendant(
  of: find.widgetWithText(AccountCard, nickname),
  matching: finder,
);

void main() {
  final december = DateTime(2026, 12);
  final november = DateTime(2026, 11);
  final october = DateTime(2026, 10);

  void useTallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpDamagedAccounts(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'saved_accounts': 'damaged'});
    await tester.pumpWidget(
      ProviderScope(retry: (_, _) => null, child: const SigaCompanionApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String action) async {
    await tester.scrollUntilVisible(find.byTooltip('Options for Home'), 50);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  testWidgets('empty state invites adding the first account', (tester) async {
    await pumpApp(tester);
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('SIGA Companion'), findsOneWidget);
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(find.textContaining('₱'), findsNothing);
    expect(
      find.text('Unofficial app. Works without internet.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountScreen), findsOneWidget);
  });

  group('Add bill', () {
    final addBill = find.widgetWithText(FilledButton, 'Add bill');

    Future<void> save(WidgetTester tester) async {
      await tester.enterText(find.byType(TextFormField).first, '1500');
      await tester.tap(find.text('Save bill'));
      await tester.pumpAndSettle();
    }

    testWidgets('goes straight to the form with one account', (tester) async {
      await pumpApp(tester, accounts: const [home]);
      await tester.tap(addBill);
      await tester.pumpAndSettle();
      expect(find.byType(BillForm), findsOneWidget);
      await save(tester);

      expect(find.text('Dec 2026 bill added to Home'), findsOneWidget);
      expect(inCard('Home', find.text('₱1,500.00')), findsOneWidget);
      expect((await BillsStore().load()).single.accountId, 'home');
    });

    testWidgets('asks which account with several', (tester) async {
      await pumpApp(tester, accounts: const [home, _rental]);
      await tester.tap(addBill);
      await tester.pumpAndSettle();
      expect(find.byType(BillForm), findsNothing);
      expect(find.text('Which account is the bill for?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Rental'),
        ),
      );
      await tester.pumpAndSettle();
      await save(tester);
      expect(find.text('Dec 2026 bill added to Rental'), findsOneWidget);
      expect((await BillsStore().load()).single.accountId, 'rental');
    });

    testWidgets('leaves everything alone when the user backs out', (
      tester,
    ) async {
      await pumpApp(tester, accounts: const [home, _rental]);
      await tester.tap(addBill);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(BillForm), findsNothing);

      await tester.tap(addBill);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rental').last);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(await BillsStore().load(), isEmpty);
    });

    testWidgets('is not offered without an account', (tester) async {
      await pumpApp(tester);
      expect(addBill, findsNothing);
    });

    testWidgets('is off when the bills cannot be read', (tester) async {
      await pumpApp(tester, accounts: const [home], rawBills: 'damaged');
      expect(tester.widget<FilledButton>(addBill).onPressed, isNull);
    });

    testWidgets('is off when the accounts cannot be read', (tester) async {
      await pumpDamagedAccounts(tester);
      expect(tester.widget<FilledButton>(addBill).onPressed, isNull);
    });

    testWidgets('choosing an account fits 320 px at 2x text', (tester) async {
      useNarrowLargeText(tester);
      await pumpApp(
        tester,
        accounts: const [
          SavedAccount(
            id: 'a',
            nickname: 'A nickname thirty letters long',
            accountNumber: '1000000001',
          ),
          _rental,
          SavedAccount(id: 'c', nickname: 'Store'),
          SavedAccount(id: 'd', nickname: 'Farm'),
        ],
      );
      await tester.tap(addBill);
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      final farm = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Farm'),
      );
      await tester.ensureVisible(farm);
      await tester.pumpAndSettle();
      await tester.tap(farm);
      await tester.pumpAndSettle();
      expect(find.byType(BillForm), findsOneWidget);
    });
  });

  testWidgets('with accounts, the bar is only for Add bill', (tester) async {
    await pumpApp(tester, accounts: const [home]);
    expect(find.textContaining('Unofficial'), findsNothing);
  });

  testWidgets('each card shows its unpaid total and status', (tester) async {
    useTallScreen(tester);
    await pumpApp(
      tester,
      accounts: const [
        home,
        _rental,
        SavedAccount(id: 'store', nickname: 'Store'),
        SavedAccount(id: 'farm', nickname: 'Farm'),
        SavedAccount(id: 'shop', nickname: 'Shop'),
      ],
      bills: [
        bill('1', period: december, dueDate: DateTime(2027, 1, 4)),
        bill('2', period: november, dueDate: DateTime(2026, 12, 24)),
        bill('3', period: october, dueDate: DateTime(2026, 11, 24)),
        // Due today is not overdue yet.
        bill(
          '4',
          accountId: 'rental',
          period: november,
          dueDate: DateTime(2026, 12, 25),
        ),
        bill(
          '5',
          accountId: 'rental',
          period: december,
          dueDate: DateTime(2027, 1, 20),
        ),
        bill('6', accountId: 'store', period: december, paid: true),
        bill('7', accountId: 'shop', period: december, amount: 0),
      ],
    );

    expect(inCard('Home', find.text('Account 10-00000-001')), findsOneWidget);
    expect(inCard('Home', find.text('₱300.00')), findsOneWidget);
    expect(inCard('Home', find.text('2 of 3 bills overdue')), findsOneWidget);

    expect(inCard('Rental', find.textContaining('Account')), findsNothing);
    expect(inCard('Rental', find.text('₱200.00')), findsOneWidget);
    expect(inCard('Rental', find.text('Due Dec 25, 2026')), findsOneWidget);

    // Nothing to pay needs no amount.
    expect(inCard('Store', find.textContaining('₱')), findsNothing);
    expect(inCard('Store', find.text('Paid up')), findsOneWidget);

    expect(inCard('Farm', find.text('No bills yet')), findsOneWidget);
    expect(inCard('Farm', find.textContaining('₱')), findsNothing);

    // A bill for nothing still counts, and it has no due date.
    expect(inCard('Shop', find.text('₱0.00')), findsOneWidget);
    expect(inCard('Shop', find.text('Unpaid')), findsOneWidget);
    expect(inCard('Shop', find.text('Paid up')), findsNothing);
  });

  testWidgets('damaged bills show an error, not a total', (tester) async {
    await pumpApp(tester, accounts: const [home], rawBills: 'damaged');
    void expectError() {
      expect(
        find.text('Your saved bills could not be loaded.'),
        findsOneWidget,
      );
      expect(find.textContaining('₱'), findsNothing);
      expect(find.textContaining('aid up'), findsNothing);
      expect(find.text('No bills yet'), findsNothing);
    }

    expectError();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expectError();
  });

  testWidgets('damaged accounts show an error, not the empty state', (
    tester,
  ) async {
    await pumpDamagedAccounts(tester);
    expect(
      find.text('Your saved accounts could not be loaded.'),
      findsOneWidget,
    );
    expect(find.text('No accounts yet'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('tapping a card opens the account', (tester) async {
    await pumpApp(tester, accounts: const [home]);
    await tester.tap(find.text('Account 10-00000-001'));
    await tester.pumpAndSettle();
    final screen = tester.widget<AccountDetailScreen>(
      find.byType(AccountDetailScreen),
    );
    expect(screen.account.id, 'home');
  });

  testWidgets('edit opens the account and shows the new details', (
    tester,
  ) async {
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [bill('1', period: december)],
    );
    await choose(tester, 'Edit');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nickname'),
      'Farm',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(inCard('Farm', find.text('₱100.00')), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('delete asks first, then removes the account and its bills', (
    tester,
  ) async {
    useTallScreen(tester);
    await pumpApp(
      tester,
      accounts: const [home, _rental],
      bills: [
        bill('1', period: december),
        bill('2', period: november, paid: true),
        bill('3', accountId: 'rental', period: december, amount: 40),
      ],
    );

    await choose(tester, 'Delete');
    expect(find.text('Delete Home?'), findsOneWidget);
    expect(find.textContaining('also deletes its 2 bills'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(await BillsStore().load(), hasLength(3));

    await choose(tester, 'Delete');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsNothing);
    // On the hero and on the remaining card.
    expect(find.text('₱40.00'), findsNWidgets(2));
    expect((await AccountsStore().load()).single.id, 'rental');
    expect((await BillsStore().load()).single.id, '3');
  });

  testWidgets('deleting the last account returns to the empty state', (
    tester,
  ) async {
    await pumpApp(tester, accounts: const [home]);
    await choose(tester, 'Delete');
    expect(find.textContaining('has no bills'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No accounts yet'), findsOneWidget);
    expect(await AccountsStore().load(), isEmpty);
  });

  testWidgets('everything is large enough to tap', (tester) async {
    await pumpApp(tester, accounts: const [home]);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  group('fits a 320 px screen at 2x text:', () {
    testWidgets('no accounts', (tester) async {
      useNarrowLargeText(tester);
      await pumpApp(tester);
      expect(find.text('Add account').hitTestable(), findsOneWidget);
    });

    testWidgets('damaged bills', (tester) async {
      useNarrowLargeText(tester);
      await pumpApp(tester, accounts: const [home], rawBills: 'damaged');
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Try again').hitTestable(), findsOneWidget);
    });

    testWidgets('damaged accounts', (tester) async {
      useNarrowLargeText(tester);
      await pumpDamagedAccounts(tester);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Try again').hitTestable(), findsOneWidget);
    });

    for (final (status, bills) in [
      (
        '1 bill overdue',
        [
          bill(
            '1',
            period: december,
            amount: 1234567.89,
            dueDate: DateTime(2026, 12, 1),
          ),
        ],
      ),
      (
        'Due Dec 28, 2026',
        [bill('1', period: december, dueDate: DateTime(2026, 12, 28))],
      ),
      ('Paid up', [bill('1', period: december, paid: true)]),
      ('No bills yet', [bill('1', accountId: 'gone', period: december)]),
    ]) {
      testWidgets('a card with "$status"', (tester) async {
        useNarrowLargeText(tester);
        const nickname = 'A nickname thirty letters long';
        await pumpApp(
          tester,
          accounts: const [
            SavedAccount(
              id: 'home',
              nickname: nickname,
              accountNumber: '1000000001',
            ),
          ],
          bills: bills,
        );
        final pill = inCard(nickname, find.text(status));
        await tester.scrollUntilVisible(pill, 50);
        expect(pill, findsOneWidget);
        expect(find.text('Add bill').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('the delete question', (tester) async {
      useNarrowLargeText(tester);
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [bill('1', period: december)],
      );
      await choose(tester, 'Delete');
      expect(find.textContaining('also deletes its 1 bill '), findsOneWidget);
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  testWidgets('a second account can be saved straight after the first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    for (final nickname in ['Home', 'Farm']) {
      await tester.tap(find.text('Add account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(find.byType(TextFormField).first, nickname);
      expect(find.text('Save account').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Save account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.pumpAndSettle();
    expect(find.text('Farm'), findsOneWidget);
  });
}
