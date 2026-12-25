import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/accounts/add_account_screen.dart';
import 'package:siga_companion/features/bills/bill_form.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';

/// Saves only when [onSave] completes.
class _SlowStore extends AccountsStore {
  Future<void> Function() onSave = () async {};
  int saves = 0;

  @override
  Future<void> save(List<SavedAccount> accounts) {
    saves++;
    return onSave();
  }
}

void main() {
  final saveButton = find.byType(FilledButton);
  final nickname = find.widgetWithText(TextFormField, 'Nickname');
  final number = find.widgetWithText(
    TextFormField,
    'Account number (optional)',
  );

  Future<void> open(
    WidgetTester tester, {
    List<SavedAccount> accounts = const [],
  }) async {
    await pumpApp(tester, accounts: accounts);
    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
  }

  Future<void> openWithStore(WidgetTester tester, AccountsStore store) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [accountsStoreProvider.overrideWithValue(store)],
        child: const SigaCompanionApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
  }

  testWidgets('says what the account number is for', (tester) async {
    await open(tester);
    expect(
      find.text('Printed on your bill. Copied when you pay.'),
      findsOneWidget,
    );
  });

  testWidgets('saves a nickname on its own', (tester) async {
    await open(tester);
    await tester.enterText(nickname, ' Farm ');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountScreen), findsNothing);
    expect(find.text('Farm'), findsOneWidget);
    expect(find.text('Farm added'), findsOneWidget);

    final saved = (await AccountsStore().load()).single;
    expect(saved.nickname, 'Farm');
    expect(saved.accountNumber, isEmpty);
    expect(saved.id, isNotEmpty);
  });

  testWidgets('adds the dashes while typing, and saves only digits', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(nickname, 'Farm');
    await tester.enterText(number, '1234567890');
    await tester.pump();
    expect(find.text('12-34567-890'), findsOneWidget);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Account 12-34567-890'), findsOneWidget);
    expect((await AccountsStore().load()).single.accountNumber, '1234567890');
  });

  testWidgets('the number gets the same keyboard as a bill amount', (
    tester,
  ) async {
    TextInputType keyboard(String label) => tester
        .widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, label),
            matching: find.byType(EditableText),
          ),
        )
        .keyboardType;
    await pumpApp(tester, screen: const BillForm(accountId: 'home'));
    final amount = keyboard('Amount');
    await pumpApp(tester, screen: const AddAccountScreen());
    expect(keyboard('Account number (optional)'), amount);

    // Its decimal key does nothing here.
    await tester.enterText(number, '12.');
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('an incomplete number is not saved', (tester) async {
    await open(tester);
    await tester.enterText(nickname, 'Farm');
    await tester.enterText(number, '123456789');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    const message = 'Enter all 10 digits, or leave it blank.';
    expect(find.text(message), findsOneWidget);
    expect(await AccountsStore().load(), isEmpty);

    await tester.enterText(number, '1234567890');
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(await AccountsStore().load(), hasLength(1));
  });

  testWidgets('several accounts can have no number', (tester) async {
    await open(
      tester,
      accounts: const [SavedAccount(id: 'rental', nickname: 'Rental')],
    );
    await tester.enterText(nickname, 'Farm');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(await AccountsStore().load(), hasLength(2));
  });

  testWidgets('asks for a nickname, and a suggestion fills it in', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(nickname, '  ');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Enter a nickname.'), findsOneWidget);
    expect(await AccountsStore().load(), isEmpty);

    final chip = find.widgetWithText(ChoiceChip, 'Rental');
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Enter a nickname.'), findsNothing);
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);

    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect((await AccountsStore().load()).single.nickname, 'Rental');
  });

  testWidgets('the keyboard goes from nickname to number to saving', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(nickname, 'Farm');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    tester.testTextInput.enterText('1234567890');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final saved = (await AccountsStore().load()).single;
    expect((saved.nickname, saved.accountNumber), ('Farm', '1234567890'));
  });

  testWidgets('says when the number is already saved', (tester) async {
    await open(tester, accounts: const [home]);
    await tester.enterText(nickname, 'Farm');
    await tester.enterText(number, '1000000001');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    const message = 'You have already saved account 10-00000-001.';
    expect(find.text(message), findsOneWidget);
    expect(await AccountsStore().load(), hasLength(1));

    await tester.enterText(number, '1000000002');
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(await AccountsStore().load(), hasLength(2));
  });

  group('editing', () {
    const rental = SavedAccount(
      id: 'rental',
      nickname: 'Rental',
      accountNumber: '1000000002',
    );

    Future<void> openEdit(WidgetTester tester) async {
      await pumpApp(tester, accounts: const [home, rental]);
      await tester.tap(find.byTooltip('Options for Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit account'), findsOneWidget);
    }

    testWidgets('changes the account and keeps its id', (tester) async {
      await openEdit(tester);
      expect(find.widgetWithText(TextFormField, 'Home'), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, '10-00000-001'),
        findsOneWidget,
      );
      await tester.enterText(nickname, 'Farm');
      await tester.enterText(number, '');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.byType(AddAccountScreen), findsNothing);
      expect(find.text('Farm updated'), findsOneWidget);

      final saved = await AccountsStore().load();
      expect([for (final a in saved) a.id], ['home', 'rental']);
      expect(saved.first.nickname, 'Farm');
      expect(saved.first.accountNumber, isEmpty);
    });

    testWidgets('can keep its own number', (tester) async {
      await openEdit(tester);
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.byType(AddAccountScreen), findsNothing);
    });

    testWidgets('cannot take the number of another account', (tester) async {
      await openEdit(tester);
      await tester.enterText(number, '1000000002');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(
        find.text('You have already saved account 10-00000-002.'),
        findsOneWidget,
      );
      expect((await AccountsStore().load()).first.accountNumber, '1000000001');
    });
  });

  testWidgets('a failed save keeps the form and can be tried again', (
    tester,
  ) async {
    // The error a store gives when the device refuses to write.
    final store = _SlowStore()..onSave = () async => throw StateError('full');
    await openWithStore(tester, store);
    await tester.enterText(nickname, 'Farm');
    await tester.enterText(number, '1000000001');
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(
      find.text('The account could not be saved. Please try again.'),
      findsOneWidget,
    );

    store.onSave = () async {};
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountScreen), findsNothing);
    expect(find.text('Farm'), findsOneWidget);
  });

  testWidgets('saves once, however often save is pressed', (tester) async {
    final done = Completer<void>();
    final store = _SlowStore()..onSave = () => done.future;
    await openWithStore(tester, store);
    await tester.enterText(nickname, 'Farm');
    await tester.tap(saveButton);
    await tester.tap(saveButton);
    await tester.pump();
    expect(tester.widget<FilledButton>(saveButton).enabled, isFalse);
    expect(find.text('Saving…'), findsOneWidget);

    done.complete();
    await tester.pumpAndSettle();
    expect(store.saves, 1);
    expect(find.text('Farm'), findsOneWidget);
  });

  for (final (outcome, message) in [
    ('succeeds', 'Farm added'),
    ('fails', 'The account could not be saved. Please try again.'),
  ]) {
    testWidgets('says so when a save $outcome after going back', (
      tester,
    ) async {
      final done = Completer<void>();
      await openWithStore(tester, _SlowStore()..onSave = () => done.future);
      await tester.enterText(nickname, 'Farm');
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();

      outcome == 'fails' ? done.completeError(Exception()) : done.complete();
      await tester.pumpAndSettle();
      expect(find.text('SIGA Companion'), findsOneWidget);
      expect(find.text(message), findsOneWidget);
    });
  }

  testWidgets('the save button stays above the keyboard', (tester) async {
    await open(tester);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 250 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(saveButton).dy, lessThanOrEqualTo(600 - 250));
  });

  group('at 320 px and 2x text', () {
    testWidgets('a missing nickname is scrolled into view', (tester) async {
      useNarrowLargeText(tester);
      await open(tester);
      await tester.ensureVisible(number);
      await tester.pumpAndSettle();
      expect(nickname.hitTestable(), findsNothing);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(find.text('Enter a nickname.').hitTestable(), findsOneWidget);
    });

    testWidgets('editing shows a duplicate number', (tester) async {
      useNarrowLargeText(tester);
      await pumpApp(
        tester,
        accounts: const [
          home,
          SavedAccount(
            id: 'rental',
            nickname: 'Rental',
            accountNumber: '1000000002',
          ),
        ],
        screen: const AddAccountScreen(account: home),
      );
      await tester.enterText(number, '1000000002');
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(
        find.text('You have already saved account 10-00000-002.').hitTestable(),
        findsOneWidget,
      );
    });
  });

  testWidgets('the account number is typed on a number pad', (tester) async {
    await pumpApp(tester, screen: const AddAccountScreen());
    await tester.tap(find.byType(TextFormField).last);
    await tester.pump();
    expect(
      tester.testTextInput.setClientArgs?['inputType'],
      containsPair('name', 'TextInputType.number'),
    );
  });
}
