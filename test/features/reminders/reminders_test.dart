import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/reminder_store.dart';
import 'package:siga_companion/data/reminders.dart';
import 'package:siga_companion/features/settings/settings_screen.dart';

import '../../helpers.dart';

const _rental = SavedAccount(id: 'rental', nickname: 'Rental');
const _unanswered = ReminderSettings();
const _offer = 'Get reminded about your bills';

final _november = bill('1', period: DateTime(2026, 11), paid: true);
final _december = bill('2', period: DateTime(2026, 12), paid: true);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<ReminderSettings> _saved() => ReminderStore().load();

void main() {
  group('the offer on Home', () {
    testWidgets('waits for the first bill', (tester) async {
      await pumpApp(tester, accounts: const [home], reminders: _unanswered);
      expect(find.text(_offer), findsNothing);
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [_december],
        reminders: _unanswered,
      );
      expect(find.text(_offer), findsOneWidget);
    });

    testWidgets('asks the phone only after Turn on', (tester) async {
      final phone = FakeNotifications();
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [_december],
        reminders: _unanswered,
        notifications: phone,
      );
      expect(phone.asked, 0);
      await _tap(tester, find.text('Turn on'));
      expect(phone.asked, 1);
      expect(find.text(_offer), findsNothing);
      final saved = await _saved();
      expect(
        (saved.dueDates, saved.readingDay, saved.missingBill, saved.answered),
        (true, true, true, true),
      );
      // January and February have no bill yet.
      expect(phone.scheduled, hasLength(2));
    });

    testWidgets('stays off when the phone says no', (tester) async {
      final phone = FakeNotifications()..answer = false;
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [_december],
        reminders: _unanswered,
        notifications: phone,
      );
      await _tap(tester, find.text('Turn on'));
      expect(
        find.text('Reminders are off. You can turn them on in Settings.'),
        findsOneWidget,
      );
      final saved = await _saved();
      expect((saved.dueDates, saved.answered), (false, true));
    });

    testWidgets('Not now ends it without asking the phone', (tester) async {
      final phone = FakeNotifications();
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [_december],
        reminders: _unanswered,
        notifications: phone,
      );
      await _tap(tester, find.text('Not now'));
      expect(find.text(_offer), findsNothing);
      expect(phone.asked, 0);
      final saved = await _saved();
      expect((saved.dueDates, saved.answered), (false, true));
    });
  });

  group('the note on Home', () {
    testWidgets('comes before the offer', (tester) async {
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [_november],
        reminders: _unanswered,
      );
      expect(find.text('No Dec bill yet for Home'), findsOneWidget);
      expect(find.text(_offer), findsNothing);
    });

    testWidgets('adds the bill to that account and month', (tester) async {
      // January 2: the form alone would start on January.
      await pumpApp(
        tester,
        accounts: const [home, _rental],
        bills: [_november],
        clock: () => DateTime(2027, 1, 2, 9),
      );
      await _tap(tester, find.text('Add Dec bill'));
      expect(find.text('Dec 2026'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '5');
      await _tap(tester, find.text('Save bill'));
      expect(find.text('Dec 2026 bill added to Home'), findsOneWidget);
      expect(find.textContaining('No Dec bill yet'), findsNothing);
      final added = (await BillsStore().load()).last;
      expect((added.accountId, added.period), ('home', DateTime(2026, 12)));
    });

    testWidgets('asks which account when several are missing one', (
      tester,
    ) async {
      const store = SavedAccount(id: 'store', nickname: 'Store');
      await pumpApp(
        tester,
        accounts: const [home, _rental, store],
        bills: [
          _november,
          bill('3', accountId: 'rental', period: DateTime(2026, 11)),
          bill('4', accountId: 'store', period: DateTime(2026, 12)),
        ],
      );
      expect(find.text('No Dec bill yet for Home and Rental'), findsOneWidget);
      await _tap(tester, find.text('Add Dec bill'));
      final sheet = find.byType(BottomSheet);
      Finder option(String name) =>
          find.descendant(of: sheet, matching: find.text(name));
      expect(option('Home'), findsOneWidget);
      expect(option('Rental'), findsOneWidget);
      expect(option('Store'), findsNothing);
    });

    testWidgets('can be hidden for the month', (tester) async {
      await pumpApp(tester, accounts: const [home], bills: [_november]);
      await _tap(tester, find.text('Hide'));
      expect(find.textContaining('No Dec bill yet'), findsNothing);
      expect((await _saved()).hiddenMonth, DateTime(2026, 12));
    });
  });

  group('settings', () {
    Finder tile(String title) => find.widgetWithText(SwitchListTile, title);
    bool isOn(WidgetTester tester, String title) =>
        tester.widget<SwitchListTile>(tile(title)).value;

    testWidgets('each kind has its own switch', (tester) async {
      final phone = FakeNotifications();
      await pumpApp(
        tester,
        screen: const SettingsScreen(),
        notifications: phone,
      );
      expect(isOn(tester, 'Due dates'), isFalse);
      await _tap(tester, tile('Reading day'));
      expect(isOn(tester, 'Due dates'), isFalse);
      expect(isOn(tester, 'Reading day'), isTrue);
      expect(isOn(tester, 'Missing bill'), isFalse);
      expect(phone.asked, 1);

      await _tap(tester, tile('Reading day'));
      expect(isOn(tester, 'Reading day'), isFalse);
      // Nobody has to allow turning something off.
      expect(phone.asked, 1);
    });

    testWidgets('a switch stays off when the phone says no', (tester) async {
      await pumpApp(
        tester,
        screen: const SettingsScreen(),
        notifications: FakeNotifications()
          ..allowed = false
          ..answer = false,
      );
      await _tap(tester, tile('Due dates'));
      expect(isOn(tester, 'Due dates'), isFalse);
      expect(find.textContaining('Allow notifications'), findsOneWidget);
    });

    testWidgets('says when the phone blocks reminders that are on', (
      tester,
    ) async {
      final phone = FakeNotifications()..allowed = false;
      await pumpApp(
        tester,
        screen: const SettingsScreen(),
        reminders: const ReminderSettings(dueDates: true, answered: true),
        notifications: phone,
      );
      expect(find.textContaining('Your phone is blocking'), findsOneWidget);

      // The user allows them in the phone's settings and comes back.
      phone.allowed = true;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Your phone is blocking'), findsNothing);
    });
  });

  testWidgets('everything fits a small phone with large text', (tester) async {
    useNarrowLargeText(tester);
    await pumpApp(
      tester,
      accounts: const [home, _rental],
      bills: [_december],
      reminders: _unanswered,
    );
    expect(find.text(_offer), findsOneWidget);
    await pumpApp(tester, accounts: const [home], bills: [_november]);
    expect(find.text('Add Dec bill'), findsOneWidget);
    await pumpApp(
      tester,
      screen: const SettingsScreen(),
      brightness: Brightness.dark,
      reminders: const ReminderSettings(dueDates: true, answered: true),
      notifications: FakeNotifications()..allowed = false,
    );
    // Settings is longer than this screen, and builds only what is near.
    await tester.scrollUntilVisible(
      find.textContaining('Your phone is blocking'),
      200,
    );
  });
}
