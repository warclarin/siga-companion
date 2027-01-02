import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/accounts/home_screen.dart';
import 'package:siga_companion/features/year/year_overview_screen.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';

const _rental = SavedAccount(id: 'rental', nickname: 'Rental');
const _farm = SavedAccount(id: 'farm', nickname: 'Farm');

Future<void> _pump(
  WidgetTester tester,
  List<Bill> bills, {
  List<SavedAccount> accounts = const [home, _rental],
  Brightness brightness = Brightness.light,
}) => pumpApp(
  tester,
  accounts: accounts,
  bills: bills,
  screen: const YearOverviewScreen(),
  brightness: brightness,
);

Bill _bill(String account, int year, int month, double amount) => bill(
  '$account-$year-$month',
  accountId: account,
  period: DateTime(year, month),
  amount: amount,
);

/// Never finishes loading.
class _SlowStore extends BillsStore {
  @override
  Future<List<Bill>> load() => Completer<List<Bill>>().future;
}

void main() {
  group('the button on Home', () {
    final button = find.widgetWithText(TextButton, 'Year overview');

    testWidgets('needs two accounts and a bill', (tester) async {
      await pumpApp(
        tester,
        accounts: const [home],
        bills: [_bill('home', 2026, 12, 1)],
      );
      expect(button, findsNothing);
      await pumpApp(
        tester,
        accounts: const [home, _rental],
        bills: [_bill('deleted', 2026, 12, 1)],
      );
      expect(button, findsNothing);
      await pumpApp(
        tester,
        accounts: const [home, _rental],
        bills: [_bill('home', 2026, 12, 1)],
      );
      expect(button, findsOneWidget);
    });

    testWidgets('opens the overview', (tester) async {
      await pumpApp(
        tester,
        accounts: const [home, _rental],
        bills: [_bill('home', 2026, 12, 1)],
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(YearOverviewScreen), findsOneWidget);
      expect(find.text('Total for 2026'), findsOneWidget);
    });

    for (final brightness in Brightness.values) {
      testWidgets('is readable and fits in ${brightness.name} mode', (
        tester,
      ) async {
        Future<void> show() async {
          await pumpApp(
            tester,
            accounts: const [home, _rental],
            bills: [_bill('home', 2026, 12, 1)],
            screen: const HomeScreen(),
            brightness: brightness,
          );
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
        }

        await show();
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        useNarrowLargeText(tester);
        await show();
        expect(button.hitTestable(), findsOneWidget);
      });
    }
  });

  testWidgets('adds up every account, highest first', (tester) async {
    await _pump(
      tester,
      [
        _bill('home', 2026, 11, 250),
        _bill('rental', 2026, 11, 500),
        _bill('rental', 2026, 12, 250),
        _bill('deleted', 2026, 12, 9000),
        _bill('deleted', 2024, 12, 9000),
      ],
      accounts: const [_farm, home, _rental],
    );

    expect(find.text('Total for 2026'), findsOneWidget);
    expect(find.text('₱1,000.00'), findsOneWidget);
    expect(find.text('3 bills from 2 accounts'), findsOneWidget);
    expect(find.text('₱750.00'), findsOneWidget);
    expect(find.text('2 bills'), findsOneWidget);
    expect(find.text('75% of the total'), findsOneWidget);
    expect(find.text('1 bill'), findsOneWidget);
    expect(find.text('25% of the total'), findsOneWidget);
    // No bill is not a bill for nothing.
    expect(find.text('No bills in 2026'), findsOneWidget);
    expect(find.text('₱0.00'), findsNothing);
    expect(find.textContaining('Compared with'), findsNothing);
    // 2024 only has a deleted account's bill.
    expect(find.byType(IconButton), findsNothing);
    final tops = [
      for (final name in ['Rental', 'Home', 'Farm'])
        tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('compares bills of the same account and month', (tester) async {
    await _pump(tester, [
      _bill('home', 2025, 11, 1000),
      _bill('home', 2026, 11, 1100),
      _bill('rental', 2025, 11, 1000),
      _bill('rental', 2026, 11, 1000),
      _bill('rental', 2025, 12, 5000),
      _bill('home', 2026, 12, 10),
    ]);

    expect(find.text('Compared with 2025'), findsOneWidget);
    expect(find.text('₱100.00 more than in 2025 (+5%)'), findsOneWidget);
    expect(
      find.text('Compares 2 bills with the same accounts and months in 2025.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Earlier year'));
    await tester.pumpAndSettle();
    expect(find.text('Total for 2025'), findsOneWidget);
    expect(find.textContaining('Compared with'), findsNothing);
  });

  testWidgets('works when everything is zero', (tester) async {
    await _pump(tester, [
      _bill('home', 2025, 12, 0),
      _bill('home', 2026, 12, 0),
    ]);

    expect(find.text('1 bill from 1 account'), findsOneWidget);
    expect(find.text('Same as in 2025'), findsOneWidget);
    expect(
      find.text('Compares 1 bill with the same account and month in 2025.'),
      findsOneWidget,
    );
    expect(find.textContaining('of the total'), findsNothing);
    expect(find.textContaining('NaN'), findsNothing);
    expect(find.textContaining('Infinity'), findsNothing);
  });

  testWidgets('a tiny share is not 0%', (tester) async {
    await _pump(tester, [
      _bill('home', 2026, 12, 1),
      _bill('rental', 2026, 12, 999),
    ]);

    expect(find.text('Under 1% of the total'), findsOneWidget);
  });

  testWidgets('says what to do without bills', (tester) async {
    await _pump(tester, [_bill('deleted', 2026, 12, 1)]);

    expect(find.text('No bills yet'), findsOneWidget);
  });

  testWidgets('damaged bills show an error, not an empty year', (tester) async {
    await pumpApp(
      tester,
      accounts: const [home, _rental],
      rawBills: 'damaged',
      screen: const YearOverviewScreen(),
    );

    const error = 'Your saved bills could not be loaded.';
    expect(find.text(error), findsOneWidget);
    expect(find.text('No bills yet'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text(error), findsOneWidget);
  });

  testWidgets('shows a spinner while loading', (tester) async {
    // The spinner never settles, so it starts from a screen without it.
    final show = ValueNotifier(false);
    addTearDown(show.dispose);
    await pumpApp(
      tester,
      screen: ValueListenableBuilder(
        valueListenable: show,
        builder: (_, shown, _) =>
            shown ? const YearOverviewScreen() : const SizedBox(),
      ),
      overrides: [billsStoreProvider.overrideWithValue(_SlowStore())],
    );
    show.value = true;
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('No bills yet'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('readable in ${brightness.name} mode', (tester) async {
      await _pump(tester, [
        _bill('home', 2025, 12, 1000),
        _bill('home', 2026, 12, 900),
        _bill('rental', 2026, 12, 1100),
      ], brightness: brightness);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });

    testWidgets('fits 320 px at 2x text in ${brightness.name} mode', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(
        tester,
        [
          for (var month = 1; month <= 23; month++) ...[
            _bill('long', 2025, month, 123456.78 * month),
            _bill('home', 2025, month, 100),
          ],
        ],
        accounts: const [
          home,
          SavedAccount(id: 'long', nickname: 'A nickname thirty letters long'),
          _farm,
        ],
        brightness: brightness,
      );

      expect(find.text('Compared with 2025'), findsOneWidget);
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
