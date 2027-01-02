import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/year/year_tab.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';

const _screen = Scaffold(body: YearTab(accountId: 'home'));

Future<void> _pump(
  WidgetTester tester,
  List<Bill> bills, {
  Brightness brightness = Brightness.light,
}) => pumpApp(
  tester,
  accounts: const [home],
  bills: bills,
  screen: _screen,
  brightness: brightness,
);

Bill _bill(int year, int month, double amount, {bool paid = false}) => bill(
  '$year-$month',
  period: DateTime(year, month),
  amount: amount,
  paid: paid,
);

IconButton _arrow(WidgetTester tester, IconData icon) =>
    tester.widget(find.widgetWithIcon(IconButton, icon));

/// Never finishes loading.
class _SlowStore extends BillsStore {
  @override
  Future<List<Bill>> load() => Completer<List<Bill>>().future;
}

void main() {
  testWidgets('adds up the latest year and says what is missing', (
    tester,
  ) async {
    await _pump(tester, [
      for (var month = 1; month <= 11; month++)
        _bill(2026, month, month == 8 ? 2000 : 1000, paid: month < 11),
    ]);

    expect(find.text('Total for 2026'), findsOneWidget);
    expect(find.text('₱12,000.00'), findsOneWidget);
    expect(find.text('11 bills, paid and unpaid together'), findsOneWidget);
    expect(find.text('Not a full year: 1 month has no bill.'), findsOneWidget);
    expect(find.text('₱1,090.91'), findsOneWidget);
    expect(find.text('Highest: Aug 2026'), findsOneWidget);
    expect(find.textContaining('Compared with'), findsNothing);
    // One year needs no arrows.
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('a full year has nothing missing', (tester) async {
    await _pump(tester, [
      for (var month = 1; month <= 12; month++) _bill(2026, month, 1000),
    ]);

    expect(find.text('12 bills, paid and unpaid together'), findsOneWidget);
    expect(find.textContaining('Not a full year'), findsNothing);
  });

  testWidgets('compares the months that are in both years', (tester) async {
    await _pump(tester, [
      _bill(2025, 11, 2000),
      _bill(2025, 12, 1000),
      _bill(2026, 10, 700),
      _bill(2026, 11, 2200),
      _bill(2026, 12, 950),
    ]);

    expect(find.text('Compared with 2025'), findsOneWidget);
    expect(find.text('₱150.00 more than in 2025 (+5%)'), findsOneWidget);
    expect(
      find.text('Compares the 2 months that have a bill in both years.'),
      findsOneWidget,
    );
    expect(find.text('₱200.00 more than Nov 2025 (+10%)'), findsOneWidget);
    expect(find.text('₱50.00 less than Dec 2025 (-5%)'), findsOneWidget);
    expect(find.textContaining('Oct 2025'), findsNothing);
    final tops = [
      for (final month in ['Dec 2026', 'Nov 2026', 'Oct 2026'])
        tester.getTopLeft(find.text(month)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  for (final (name, before, now, message) in [
    ('from zero', 0.0, 90.0, '₱90.00 more than Dec 2025'),
    ('to zero', 90.0, 0.0, '₱90.00 less than Dec 2025 (-100%)'),
    ('zero both times', 0.0, 0.0, 'Same as Dec 2025'),
    ('hardly any', 1000.0, 1001.0, '₱1.00 more than Dec 2025 (under 1%)'),
  ]) {
    testWidgets('change $name', (tester) async {
      await _pump(tester, [_bill(2025, 12, before), _bill(2026, 12, now)]);

      expect(find.text(message), findsOneWidget);
      expect(
        find.text('Compares the 1 month that has a bill in both years.'),
        findsOneWidget,
      );
      expect(find.textContaining('NaN'), findsNothing);
      expect(find.textContaining('Infinity'), findsNothing);
    });
  }

  testWidgets('the arrows step through the years that have bills', (
    tester,
  ) async {
    await _pump(tester, [_bill(2023, 12, 300), _bill(2026, 1, 600)]);

    expect(find.text('Total for 2026'), findsOneWidget);
    expect(_arrow(tester, Icons.chevron_right).onPressed, isNull);
    await tester.tap(find.byTooltip('Earlier year'));
    await tester.pumpAndSettle();
    expect(find.text('Total for 2023'), findsOneWidget);
    expect(find.text('1 bill'), findsOneWidget);
    expect(_arrow(tester, Icons.chevron_left).onPressed, isNull);
    await tester.tap(find.byTooltip('Later year'));
    await tester.pumpAndSettle();
    expect(find.text('Total for 2026'), findsOneWidget);
  });

  testWidgets("leaves out other accounts' bills", (tester) async {
    await _pump(tester, [
      _bill(2026, 12, 500),
      bill('x', accountId: 'other', period: DateTime(2026, 11), amount: 900),
      bill('y', accountId: 'other', period: DateTime(2025, 12), amount: 900),
    ]);

    expect(find.text('1 bill'), findsOneWidget);
    expect(find.textContaining('900'), findsNothing);
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('says what to do without bills', (tester) async {
    await _pump(tester, const []);

    expect(find.text('No bills yet'), findsOneWidget);
  });

  testWidgets('damaged bills show an error, not an empty year', (tester) async {
    await pumpApp(
      tester,
      accounts: const [home],
      rawBills: 'damaged',
      screen: _screen,
    );

    expect(find.text('Could not load your year.'), findsOneWidget);
    expect(find.text('No bills yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load your year.'), findsOneWidget);
  });

  testWidgets('shows a spinner while loading', (tester) async {
    // The spinner never settles, so it starts from a screen without it.
    final show = ValueNotifier(false);
    addTearDown(show.dispose);
    await pumpApp(
      tester,
      screen: ValueListenableBuilder(
        valueListenable: show,
        builder: (_, shown, _) => shown ? _screen : const SizedBox(),
      ),
      overrides: [billsStoreProvider.overrideWithValue(_SlowStore())],
    );
    show.value = true;
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('No bills yet'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('readable in ${brightness.name} mode', (tester) async {
      await _pump(tester, [
        _bill(2025, 12, 1000),
        _bill(2026, 11, 900),
        _bill(2026, 12, 1100),
      ], brightness: brightness);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });

    testWidgets('fits 320 px at 2x text in ${brightness.name} mode', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(tester, [
        for (var month = 1; month <= 23; month++)
          _bill(2025, month, 123456.78 * month),
      ], brightness: brightness);

      expect(find.text('Total for 2026'), findsOneWidget);
      for (final text in find.byType(Text).evaluate()) {
        final rect = tester.getRect(find.byWidget(text.widget));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }
    });

    testWidgets('empty state fits 320 px at 2x text in ${brightness.name}', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(tester, const [], brightness: brightness);

      expect(find.text('No bills yet'), findsOneWidget);
    });
  }
}
