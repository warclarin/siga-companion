import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/widgets/picker_field.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/accounts/add_account_screen.dart';

import '../../helpers.dart';

const _field = 'Reading day (optional)';
final _picker = find.widgetWithText(PickerField, _field);
const _rental = SavedAccount(id: 'r', nickname: 'Rental', readingDay: 29);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<SavedAccount> _saved() async => (await AccountsStore().load()).single;

void main() {
  testWidgets('a new account can have a reading day', (tester) async {
    await pumpApp(tester, screen: const AddAccountScreen());
    await tester.enterText(find.byType(TextField).first, 'Rental');
    // The form scrolls to what is typed.
    await tester.pumpAndSettle();
    await _tap(tester, _picker);
    await _tap(tester, find.widgetWithText(TextButton, '23'));
    expect(find.text('Every 23rd'), findsOneWidget);
    await _tap(tester, find.text('Save account'));
    expect((await _saved()).readingDay, 23);
  });

  testWidgets('cancelling the day grid changes nothing', (tester) async {
    await pumpApp(tester, screen: const AddAccountScreen(account: _rental));
    await _tap(tester, _picker);
    await _tap(tester, find.text('Cancel'));
    expect(find.text('Every 29th'), findsOneWidget);
  });

  testWidgets('changing only the name keeps the reading day', (tester) async {
    await pumpApp(
      tester,
      accounts: const [_rental],
      screen: const AddAccountScreen(account: _rental),
    );
    await tester.enterText(find.byType(TextField).first, 'Farm');
    await _tap(tester, find.text('Save changes'));
    final saved = await _saved();
    expect((saved.nickname, saved.readingDay), ('Farm', 29));
  });

  testWidgets('the reading day can be cleared', (tester) async {
    await pumpApp(
      tester,
      accounts: const [_rental],
      screen: const AddAccountScreen(account: _rental),
    );
    await _tap(tester, find.byTooltip('Clear reading day'));
    expect(find.text('Every 29th'), findsNothing);
    await _tap(tester, find.text('Save changes'));
    expect((await _saved()).readingDay, isNull);
  });

  testWidgets('says what a late day means in a short month', (tester) async {
    await pumpApp(tester, screen: const AddAccountScreen(account: _rental));
    await _tap(tester, _picker);
    expect(
      find.text('If a month is shorter, its last day is used.'),
      findsOneWidget,
    );
  });

  testWidgets('the day grid fits a small phone with large text', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    await pumpApp(tester, screen: const AddAccountScreen(account: _rental));
    await _tap(tester, _picker);
    expect(find.widgetWithText(TextButton, '31'), findsOneWidget);
  });
}
