import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/usage/usage_chart.dart';
import 'package:siga_companion/features/usage/usage_tab.dart';

import '../../helpers.dart';

const _screen = Scaffold(body: UsageTab(accountId: 'home'));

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

/// One bill a month with the given kWh, the last one in Dec 2026.
List<Bill> _monthly(List<double?> kwh) => [
  for (final (i, value) in kwh.indexed)
    bill('$i', period: DateTime(2026, 13 - kwh.length + i), kwh: value),
];

final _fill = find.descendant(
  of: find.byType(UsageBar),
  matching: find.byKey(UsageBar.fillKey),
);

/// The length of each bar as a share of the space it has, top to bottom.
List<double> _shares(WidgetTester tester) => [
  for (var i = 0; i < _fill.evaluate().length; i++)
    tester.getSize(_fill.at(i)).width /
        tester.getSize(find.byType(UsageBar).at(i)).width,
];

/// What a screen reader says for each month, top to bottom.
List<String> _months(WidgetTester tester) {
  final rows = find.bySemanticsLabel(RegExp(r'^\w{3} \d{4}: '));
  final count = rows.evaluate().length;
  final tops = [for (var i = 0; i < count; i++) tester.getTopLeft(rows.at(i))];
  expect(tops, [...tops]..sort((a, b) => a.dy.compareTo(b.dy)));
  return [
    for (var i = 0; i < count; i++) tester.getSemantics(rows.at(i)).label,
  ];
}

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  group('chart', () {
    testWidgets('shows each month with its kWh, amount and cost per kWh', (
      tester,
    ) async {
      await _pump(tester, [
        bill('n', period: DateTime(2026, 11), kwh: 100, amount: 1250),
        bill('d', period: DateTime(2026, 12), kwh: 200, amount: 2300.5),
      ]);

      expect(find.text('Nov 2026'), findsOneWidget);
      expect(find.text('100 kWh'), findsOneWidget);
      expect(find.text('₱1,250.00'), findsOneWidget);
      expect(find.text('₱12.50 per kWh'), findsOneWidget);
      expect(find.text('₱2,300.50'), findsOneWidget);
      expect(find.text('₱11.50 per kWh'), findsOneWidget);
      expect(find.textContaining('rough figure'), findsOneWidget);
      expect(_months(tester), [
        'Dec 2026: 200 kWh. The bill was ₱2,300.50, about ₱11.50 per kWh.',
        'Nov 2026: 100 kWh. The bill was ₱1,250.00, about ₱12.50 per kWh.',
      ]);
    });

    testWidgets('bars start at zero and the highest month fills the width', (
      tester,
    ) async {
      await _pump(tester, _monthly([50, 200, 100]));

      final [third, second, first] = _shares(tester);
      expect(first, moreOrLessEquals(0.25, epsilon: 0.01));
      expect(second, moreOrLessEquals(1, epsilon: 0.01));
      expect(third, moreOrLessEquals(0.5, epsilon: 0.01));
    });

    testWidgets('months run newest to oldest whatever the entry order', (
      tester,
    ) async {
      await _pump(tester, [
        bill('d', period: DateTime(2026, 12), kwh: 30),
        bill('o', period: DateTime(2025, 10), kwh: 10, paid: true),
        bill('j', period: DateTime(2026, 1), kwh: 20),
      ]);

      expect(_months(tester).map((label) => label.substring(0, 8)), [
        'Dec 2026',
        'Jan 2026',
        'Oct 2025',
      ]);
      expect(_shares(tester), [1, closeTo(2 / 3, 0.01), closeTo(1 / 3, 0.01)]);
    });

    testWidgets('a bill without kWh has no bar but is mentioned', (
      tester,
    ) async {
      await _pump(tester, _monthly([100, null, 120]));

      expect(find.byType(UsageBar), findsNWidgets(2));
      expect(find.text('Nov 2026'), findsNothing);
      expect(find.textContaining('1 bill has no kWh'), findsOneWidget);
    });

    testWidgets('counts several bills without kWh', (tester) async {
      await _pump(tester, _monthly([null, 100, null]));

      expect(find.textContaining('2 bills have no kWh'), findsOneWidget);
    });

    testWidgets('says nothing about missing kWh when none is missing', (
      tester,
    ) async {
      await _pump(tester, _monthly([100, 120]));

      expect(find.textContaining('no kWh'), findsNothing);
    });

    testWidgets('a zero month has an empty bar and no cost per kWh', (
      tester,
    ) async {
      await _pump(tester, _monthly([0, 100]));

      expect(find.text('0 kWh'), findsOneWidget);
      expect(_shares(tester).last, 0);
      expect(_months(tester).last, 'Nov 2026: 0 kWh. The bill was ₱100.00.');
    });

    testWidgets('only zero months still show', (tester) async {
      await _pump(tester, _monthly([0, 0]));

      expect(_shares(tester), [0, 0]);
      expect(find.text('Same as Nov 2026'), findsOneWidget);
      expect(find.textContaining('NaN'), findsNothing);
      expect(find.textContaining('Infinity'), findsNothing);
    });

    testWidgets('shows the latest 12 months until asked for all', (
      tester,
    ) async {
      // The highest month is an old one.
      await _pump(tester, _monthly([900, for (var i = 0; i < 13; i++) 100]));

      expect(find.byType(UsageBar), findsNWidgets(12));
      expect(_months(tester).last, startsWith('Jan 2026'));
      expect(_shares(tester), everyElement(1));

      final button = find.widgetWithText(TextButton, 'Show 2 earlier months');
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(UsageBar), findsNWidgets(14));
      expect(_months(tester).last, startsWith('Nov 2025'));
      expect(_shares(tester).first, moreOrLessEquals(1 / 9, epsilon: 0.01));

      final less = find.text('Show only the latest 12');
      await tester.ensureVisible(less);
      await tester.tap(less);
      await tester.pumpAndSettle();
      expect(find.byType(UsageBar), findsNWidgets(12));
    });

    testWidgets('12 months need no button', (tester) async {
      await _pump(tester, _monthly([for (var i = 0; i < 12; i++) 100]));

      expect(find.byType(UsageBar), findsNWidgets(12));
      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets("leaves out other accounts' bills", (tester) async {
      await _pump(tester, [
        bill('d', period: DateTime(2026, 12), kwh: 100),
        bill('x', accountId: 'other', period: DateTime(2026, 11), kwh: 900),
      ]);

      expect(find.byType(UsageBar), findsOneWidget);
    });
  });

  group('trend', () {
    for (final (name, kwh, message, big) in [
      ('up', [140.0, 178.0], '38 kWh more than Nov 2026 (+27%)', false),
      ('down', [200.0, 150.0], '50 kWh less than Nov 2026 (-25%)', false),
      ('a spike', [150.0, 320.0], '170 kWh more than Nov 2026 (+113%)', true),
      (
        'a large percentage of very little',
        [4.0, 8.0],
        '4 kWh more than Nov 2026 (+100%)',
        false,
      ),
      ('equal', [150.0, 150.0], 'Same as Nov 2026', false),
      (
        'nearly equal',
        [150.0, 153.0],
        'About the same as Nov 2026 (3 kWh more)',
        false,
      ),
      (
        'nearly equal, lower',
        [150.0, 147.0],
        'About the same as Nov 2026 (3 kWh less)',
        false,
      ),
      (
        'from zero',
        [0.0, 90.0],
        '90 kWh more than Nov 2026, which had 0 kWh',
        true,
      ),
      ('to zero', [90.0, 0.0], '90 kWh less than Nov 2026 (-100%)', false),
      (
        'past a month without kWh',
        [100.0, null, 120.0],
        '20 kWh more than Oct 2026 (+20%)',
        false,
      ),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(tester, _monthly(kwh));

        expect(find.text(message), findsOneWidget);
        expect(find.text('Big increase'), big ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('one reading has nothing to compare with', (tester) async {
      await _pump(tester, _monthly([150]));

      expect(find.textContaining('Nothing to compare with yet'), findsOne);
      expect(find.byType(UsageBar), findsOneWidget);
    });

    testWidgets('reads the latest month that has kWh', (tester) async {
      await _pump(tester, _monthly([100, 120, null]));

      expect(find.text('20 kWh more than Oct 2026 (+20%)'), findsOneWidget);
      expect(find.text('Dec 2026'), findsNothing);
    });
  });

  group('without usage', () {
    testWidgets('no bills: says how to add usage', (tester) async {
      await _pump(tester, const []);

      expect(find.text('No usage yet'), findsOneWidget);
      expect(find.textContaining('kWh from your bill'), findsOneWidget);
    });

    testWidgets('bills without kWh: says how to add usage', (tester) async {
      await _pump(tester, _monthly([null, null]));

      expect(find.text('No usage yet'), findsOneWidget);
      expect(find.byType(UsageBar), findsNothing);
    });

    testWidgets('damaged bills show an error, not an empty chart', (
      tester,
    ) async {
      await pumpApp(
        tester,
        accounts: const [home],
        rawBills: 'damaged',
        screen: _screen,
      );

      expect(find.text('Could not load your usage.'), findsOneWidget);
      expect(find.text('No usage yet'), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load your usage.'), findsOneWidget);
    });
  });

  for (final brightness in Brightness.values) {
    testWidgets('readable in ${brightness.name} mode', (tester) async {
      await _pump(tester, _monthly([50, 200, 0]), brightness: brightness);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      Color fill(int month) =>
          (tester.widget<DecoratedBox>(_fill.at(month)).decoration
                  as BoxDecoration)
              .color!;
      // The latest month, which the panel above is about, stands out.
      expect(fill(0), isNot(fill(1)));
      expect(fill(1), fill(2));
      final colors = buildTheme(brightness).colorScheme;
      for (final background in [
        colors.surfaceContainerLowest,
        colors.primaryContainer,
      ]) {
        expect(_contrast(fill(0), background), greaterThanOrEqualTo(3));
        expect(_contrast(fill(1), background), greaterThanOrEqualTo(3));
      }
    });

    testWidgets('fits 320 px at 2x text in ${brightness.name} mode', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(tester, [
        bill('x', period: DateTime(2025, 1)),
        for (var month = 1; month <= 14; month++)
          bill(
            '$month',
            period: DateTime(2025, month + 10),
            amount: 123456.78,
            kwh: month * 1234.5,
          ),
      ], brightness: brightness);

      // Text that is cut off does not count as an overflow error.
      final screen = Offset.zero & const Size(320, double.infinity);
      for (final text in find.byType(Text).evaluate()) {
        final rect = tester.getRect(find.byWidget(text.widget));
        expect(rect.left, greaterThanOrEqualTo(screen.left));
        expect(rect.right, lessThanOrEqualTo(screen.right));
      }
      final button = find.text('Show 2 earlier months');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(UsageBar), findsNWidgets(14));
    });

    testWidgets('empty state fits 320 px at 2x text in ${brightness.name}', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(tester, const [], brightness: brightness);

      expect(find.text('No usage yet'), findsOneWidget);
    });
  }
}
