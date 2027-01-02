import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/core/format.dart';
import 'package:siga_companion/core/language.dart';
import 'package:siga_companion/core/widgets/picker_field.dart';
import 'package:siga_companion/data/language_store.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/reminders.dart';
import 'package:siga_companion/data/widget_pages.dart';
import 'package:siga_companion/features/accounts/add_account_screen.dart';
import 'package:siga_companion/features/bills/bill_form.dart';
import 'package:siga_companion/features/settings/settings_screen.dart';
import 'package:siga_companion/features/year/year_overview_screen.dart';

import '../../helpers.dart';

const _rental = SavedAccount(
  id: 'rental',
  nickname: 'Rental',
  accountNumber: '1000000002',
);

final _bills = [
  bill(
    '1',
    period: DateTime(2026, 12),
    amount: 2310.8,
    dueDate: DateTime(2026, 12, 27),
    kwh: 171,
  ),
  bill(
    '2',
    accountId: 'rental',
    period: DateTime(2026, 11),
    dueDate: DateTime(2026, 12, 1),
  ),
  for (var month = 8; month < 12; month++)
    bill('p$month', period: DateTime(2026, month), kwh: 150, paid: true),
];

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => appLanguage = Language.english);

  testWidgets('a chosen language applies to every open screen at once', (
    tester,
  ) async {
    final notifications = FakeNotifications();
    final widget = FakeHomeWidget();
    await pumpApp(
      tester,
      accounts: const [home, _rental],
      bills: _bills,
      notifications: notifications,
      homeWidget: widget,
      reminders: const ReminderSettings(dueDates: true, answered: true),
    );
    await _tap(tester, find.byTooltip('Settings'));
    await _tap(tester, find.text('Filipino'));

    expect(find.text('Mga setting'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(widget.pages.first.label, 'Kabuuang babayaran');
    expect(notifications.scheduled.first.title, contains('Bill ng Home'));
    expect(await LanguageStore().load(), Language.filipino);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Mga account mo'), findsOneWidget);
    expect(find.text('Due sa loob ng 2 araw: Home'), findsOneWidget);
    expect(find.text('Your accounts'), findsNothing);
  });

  testWidgets('dates are picked in Filipino too', (tester) async {
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [_bills.first],
      language: Language.filipino,
    );
    await _tap(tester, find.text('Magdagdag ng bill'));
    await _tap(tester, find.widgetWithText(PickerField, 'Due date'));
    expect(find.text('Kanselahin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('an unknown saved language is English', () async {
    SharedPreferences.setMockInitialValues({'language': 'klingon'});
    expect(await LanguageStore().load(), Language.english);
  });

  test('dates, names and the widget in Filipino', () {
    appLanguage = Language.filipino;
    expect(formatDate(DateTime(2027, 1, 4)), 'Ene 4, 2027');
    expect(ordinal(23), 'ika-23');
    expect(accountNames(const [home, _rental]), 'Home at Rental');
    final pages = widgetPages(const [home, _rental], _bills);
    expect(pages.first.detail, 'Due sa Dis 1: Rental');
    expect(pages[1].overdue, '1 bill na overdue');
    appLanguage = Language.english;
    expect(formatDate(DateTime(2027, 1, 4)), 'Jan 4, 2027');
  });

  group('fits a small phone with large text in Filipino', () {
    for (final (name, screen) in [
      ('settings', const SettingsScreen()),
      ('year overview', const YearOverviewScreen()),
      ('add account', const AddAccountScreen()),
      ('bill form', BillForm(accountId: 'home', bill: _bills.last)),
    ]) {
      testWidgets(name, (tester) async {
        useNarrowLargeText(tester);
        await pumpApp(
          tester,
          accounts: const [home, _rental],
          bills: _bills,
          language: Language.filipino,
          screen: screen,
        );
        // Lists only build what is near.
        for (var i = 0; i < 12; i++) {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -350),
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
        }
      });
    }

    testWidgets('home, an account and the payment sheet', (tester) async {
      useNarrowLargeText(tester);
      // Tall enough that whole screens are built.
      tester.view.physicalSize = const Size(320, 4000);
      await pumpApp(
        tester,
        accounts: const [home, _rental],
        bills: _bills,
        language: Language.filipino,
      );
      await _tap(tester, find.text('Home'));
      await _tap(tester, find.text('Magbayad').first);
      expect(find.text('Bayaran ang bill ng Dis 2026'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Konsumo'));
      expect(find.text('Konsumo bawat buwan'), findsOneWidget);
      await _tap(tester, find.text('Taon'));
      expect(find.text('Kabuuan para sa 2026'), findsOneWidget);
    });
  });
}
