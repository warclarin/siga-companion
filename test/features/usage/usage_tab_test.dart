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

/// The height of each column as a share of the space it has, oldest first.
List<double> _shares(WidgetTester tester) => [
  for (var i = 0; i < _fill.evaluate().length; i++)
    tester.getSize(_fill.at(i)).height / 160,
];

/// What a screen reader says for each month, left to right.
List<String> _months(WidgetTester tester) {
  final rows = find.bySemanticsLabel(RegExp(r'^\w{3} \d{4}: '));
  final count = rows.evaluate().length;
  final lefts = [
    for (var i = 0; i < count; i++) tester.getTopLeft(rows.at(i)).dx,
  ];
  expect(lefts, [...lefts]..sort());
  return [
    for (var i = 0; i < count; i++) tester.getSemantics(rows.at(i)).label,
  ];
}

/// Taps the column [index] from the left.
Future<void> _tap(WidgetTester tester, int index) async {
  final column = find.byType(UsageBar).at(index);
  await tester.ensureVisible(column);
  await tester.pumpAndSettle();
  await tester.tapAt(tester.getBottomLeft(column) + const Offset(4, -4));
  await tester.pumpAndSettle();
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

      // The latest month first, then any month that is tapped.
      expect(find.text('Dec 2026'), findsOneWidget);
      expect(find.text('₱2,300.50'), findsOneWidget);
      expect(find.text('₱11.50 per kWh'), findsOneWidget);
      await _tap(tester, 0);
      expect(find.text('Dec 2026'), findsNothing);
      expect(find.text('Nov 2026'), findsOneWidget);
      expect(find.text('100 kWh'), findsOneWidget);
      expect(find.text('₱1,250.00'), findsOneWidget);
      expect(find.text('₱12.50 per kWh'), findsOneWidget);
      expect(find.text('Average 150 kWh'), findsOneWidget);
      expect(find.text('Jul 2026 – Dec 2026'), findsOneWidget);
      expect(find.textContaining('rough figure'), findsOneWidget);
      expect(_months(tester), [
        'Nov 2026: 100 kWh. The bill was ₱1,250.00, about ₱12.50 per kWh.',
        'Dec 2026: 200 kWh. The bill was ₱2,300.50, about ₱11.50 per kWh.',
      ]);
    });

    testWidgets(
      'columns start at zero and the highest month fills the height',
      (tester) async {
        await _pump(tester, _monthly([50, 200, 100]));

        final [first, second, third] = _shares(tester);
        expect(first, moreOrLessEquals(0.25, epsilon: 0.01));
        expect(second, moreOrLessEquals(1, epsilon: 0.01));
        expect(third, moreOrLessEquals(0.5, epsilon: 0.01));
      },
    );

    testWidgets('months run oldest to newest whatever the entry order', (
      tester,
    ) async {
      await _pump(tester, [
        bill('d', period: DateTime(2026, 12), kwh: 30),
        bill('o', period: DateTime(2026, 1), kwh: 10, paid: true),
        bill('j', period: DateTime(2026, 6), kwh: 20),
      ]);

      expect(_months(tester).map((label) => label.substring(0, 8)), [
        'Jan 2026',
        'Jun 2026',
        'Dec 2026',
      ]);
      expect(_shares(tester), [closeTo(1 / 3, 0.01), closeTo(2 / 3, 0.01), 1]);
      // As far apart as they are in time: 5 months, then 6.
      double left(int i) => tester.getTopLeft(find.byType(UsageBar).at(i)).dx;
      expect((left(1) - left(0)) / (left(2) - left(1)), closeTo(5 / 6, 0.01));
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

      expect(_shares(tester).first, 0);
      expect(_months(tester).first, 'Nov 2026: 0 kWh. The bill was ₱100.00.');
      await _tap(tester, 0);
      expect(find.text('0 kWh'), findsOneWidget);
      expect(find.textContaining('₱100.00'), findsOneWidget);
      expect(find.textContaining('per kWh'), findsOneWidget); // The heading.
    });

    testWidgets('only zero months still show', (tester) async {
      await _pump(tester, _monthly([0, 0]));

      expect(_shares(tester), [0, 0]);
      expect(find.text('Same as Nov 2026'), findsOneWidget);
      expect(find.textContaining('NaN'), findsNothing);
      expect(find.textContaining('Infinity'), findsNothing);
    });

    testWidgets('shows 12 months at a time', (tester) async {
      // The highest month is an old one.
      await _pump(tester, _monthly([900, for (var i = 0; i < 13; i++) 100]));

      expect(find.byType(UsageBar), findsNWidgets(12));
      expect(_months(tester).first, startsWith('Jan 2026'));
      expect(_shares(tester), everyElement(1));
      expect(find.text('Jan 2026 – Dec 2026'), findsOneWidget);

      final earlier = find.byTooltip('Earlier months');
      final later = find.byTooltip('Later months');
      await tester.ensureVisible(earlier);
      await tester.tap(later);
      await tester.pumpAndSettle();
      expect(find.text('Jan 2026 – Dec 2026'), findsOneWidget);

      await tester.tap(earlier);
      await tester.pumpAndSettle();
      expect(find.text('Jan 2025 – Dec 2025'), findsOneWidget);
      expect(find.byType(UsageBar), findsNWidgets(2));
      expect(_months(tester).last, startsWith('Dec 2025'));
      expect(_shares(tester), [1, closeTo(1 / 9, 0.01)]);
      // The latest of these is chosen.
      expect(find.text('Dec 2025'), findsOneWidget);

      await tester.tap(later);
      await tester.pumpAndSettle();
      expect(find.byType(UsageBar), findsNWidgets(12));
    });

    testWidgets('a year without usage can be passed', (tester) async {
      await _pump(tester, [
        bill('old', period: DateTime(2024, 6), kwh: 50),
        bill('new', period: DateTime(2026, 12), kwh: 100),
      ]);
      final earlier = find.byTooltip('Earlier months');
      await tester.ensureVisible(earlier);
      await tester.tap(earlier);
      await tester.pumpAndSettle();
      expect(find.text('No kWh was added for these months.'), findsOneWidget);
      await tester.tap(earlier);
      await tester.pumpAndSettle();
      expect(find.text('Jun 2024'), findsOneWidget);
    });

    testWidgets('12 months need no buttons', (tester) async {
      await _pump(tester, _monthly([for (var i = 0; i < 12; i++) 100]));

      expect(find.byType(UsageBar), findsNWidgets(12));
      expect(find.byType(IconButton), findsNothing);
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
      expect(find.text('Nov 2026'), findsOneWidget);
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
      // The chosen month stands out.
      expect(fill(2), isNot(fill(1)));
      expect(fill(0), fill(1));
      final colors = buildTheme(brightness).colorScheme;
      for (final month in [1, 2]) {
        expect(
          _contrast(fill(month), colors.surfaceContainerLowest),
          greaterThanOrEqualTo(3),
        );
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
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
      final earlier = find.byTooltip('Earlier months');
      await tester.ensureVisible(earlier);
      await tester.tap(earlier);
      await tester.pumpAndSettle();
      expect(find.byType(UsageBar), findsNWidgets(2));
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
