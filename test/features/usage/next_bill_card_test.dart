import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/widgets/surfaces.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/usage/usage_tab.dart';

import '../../helpers.dart';

Future<void> _pump(
  WidgetTester tester,
  List<Bill> bills, {
  Brightness brightness = Brightness.light,
  DateTime? today,
}) => pumpApp(
  tester,
  accounts: const [home],
  bills: bills,
  screen: const Scaffold(body: UsageTab(accountId: 'home')),
  brightness: brightness,
  clock: () => today ?? testNow,
);

/// One bill a month, the last one in Dec 2026. Only that one has kWh.
List<Bill> _monthly(List<double> amounts) => [
  for (final (i, amount) in amounts.indexed)
    bill(
      '$i',
      period: DateTime(2026, 13 - amounts.length + i),
      amount: amount,
      kwh: i == amounts.length - 1 ? 100 : null,
    ),
];

void main() {
  testWidgets('guesses the next bill below the panel', (tester) async {
    await _pump(tester, _monthly([1900, 2155, 2400]));

    expect(find.text('Next bill, Jan 2027'), findsOneWidget);
    expect(find.text('About ₱2,150'), findsOneWidget);
    expect(
      find.text('Your last 3 bills were ₱1,900.00 to ₱2,400.00.'),
      findsOneWidget,
    );
    expect(find.textContaining('not an official'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Next bill, Jan 2027')).dy,
      greaterThan(tester.getBottomLeft(find.byType(HeroPanel)).dy),
    );
  });

  testWidgets('equal bills have no range', (tester) async {
    await _pump(tester, _monthly([0, 0, 0]));

    expect(find.text('About ₱0'), findsOneWidget);
    expect(find.text('Your last 3 bills were ₱0.00 each.'), findsOneWidget);
  });

  testWidgets("does not count another account's bills", (tester) async {
    await _pump(tester, [
      ..._monthly([100, 200]),
      bill('x', accountId: 'other', period: DateTime(2026, 10), amount: 900),
    ]);

    expect(find.textContaining('Next bill'), findsNothing);
  });

  testWidgets('is gone when the bills are old', (tester) async {
    await _pump(
      tester,
      _monthly([100, 200, 300]),
      today: DateTime(2027, 3, 1, 9),
    );

    expect(find.text('Usage by month'), findsOneWidget);
    expect(find.textContaining('Next bill'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('readable in ${brightness.name} mode', (tester) async {
      await _pump(tester, _monthly([1900, 2155, 2400]), brightness: brightness);

      expect(find.textContaining('Next bill'), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });

    testWidgets('fits 320 px at 2x text in ${brightness.name} mode', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(
        tester,
        _monthly([123456.78, 234567.89, 345678.9]),
        brightness: brightness,
      );

      expect(find.text('About ₱234,570'), findsOneWidget);
      for (final text in find.byType(Text).evaluate()) {
        final rect = tester.getRect(find.byWidget(text.widget));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }
    });
  }
}
