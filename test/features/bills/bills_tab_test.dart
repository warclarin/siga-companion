import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/core/widgets/surfaces.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/bills/bill_form.dart';
import 'package:siga_companion/features/bills/bill_row.dart';
import 'package:siga_companion/features/bills/bills_tab.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';
import 'saved_bills.dart';

class _ReadOnlyStore extends BillsStore {
  @override
  Future<void> save(List<Bill> bills) async => throw StateError('full');
}

const _screen = Scaffold(body: BillsTab(accountId: 'home'));

final _december = bill(
  'dec',
  period: DateTime(2026, 12),
  amount: 2310.8,
  dueDate: DateTime(2027, 1, 4),
  kwh: 176.5,
  note: 'Two aircons',
);
final _november = bill(
  'nov',
  period: DateTime(2026, 11),
  amount: 2184.35,
  dueDate: DateTime(2026, 12, 4),
  paid: true,
  paidDate: DateTime(2026, 12, 2),
);

Finder _row(String month) =>
    find.ancestor(of: find.text(month), matching: find.byType(BillRow));

Finder _inRow(String month, String text) =>
    find.descendant(of: _row(month), matching: find.text(text));

Finder _inHero(String text) =>
    find.descendant(of: find.byType(HeroPanel), matching: find.text(text));

Future<void> _choose(WidgetTester tester, String month, String action) async {
  await tester.tap(find.byTooltip('Options for $month'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('unpaid bills come before paid ones, with their details', (
    tester,
  ) async {
    await pumpApp(tester, bills: [_november, _december], screen: _screen);

    expect(_inHero('₱2,310.80'), findsOneWidget);
    expect(_inHero('Due Jan 4, 2027'), findsOneWidget);

    for (final text in [
      '₱2,310.80',
      'Due Jan 4, 2027',
      '176.5 kWh',
      'Two aircons',
      'Unpaid',
      'Mark as paid',
    ]) {
      expect(_inRow('Dec 2026', text), findsOneWidget, reason: text);
    }
    for (final text in ['₱2,184.35', 'Paid Dec 2, 2026']) {
      expect(_inRow('Nov 2026', text), findsOneWidget, reason: text);
    }
    // The heading and the date already say so.
    expect(
      find.descendant(of: _row('Nov 2026'), matching: find.byType(StatusPill)),
      findsNothing,
    );
    expect(_inRow('Nov 2026', 'Mark as paid'), findsNothing);

    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(top(find.text('Unpaid bills')), lessThan(top(_row('Dec 2026'))));
    expect(top(_row('Dec 2026')), lessThan(top(find.text('Paid bills'))));
    expect(top(find.text('Paid bills')), lessThan(top(_row('Nov 2026'))));
  });

  testWidgets('a paid bill shows its reference after the paid date', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    final reference = 'A1' * 20;
    await pumpApp(
      tester,
      bills: [
        bill(
          'nov',
          period: DateTime(2026, 11),
          paid: true,
          paidDate: DateTime(2026, 12, 2),
          reference: reference,
        ),
        bill('oct', period: DateTime(2026, 10), paid: true),
      ],
      screen: _screen,
    );
    await tester.scrollUntilVisible(find.text('Oct 2026'), 200);
    expect(
      tester.getTopLeft(_inRow('Nov 2026', 'Ref. $reference')).dy,
      greaterThan(tester.getTopLeft(_inRow('Nov 2026', 'Paid Dec 2, 2026')).dy),
    );
    // Nothing is shown for a bill without one.
    expect(find.textContaining('Ref.'), findsOneWidget);
  });

  testWidgets('unpaid bills run by due date, so overdue ones come first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      bills: [
        bill('sep', period: DateTime(2026, 9)),
        _december,
        bill('aug', period: DateTime(2026, 8)),
        bill('nov', period: DateTime(2026, 11), dueDate: DateTime(2026, 12, 4)),
      ],
      screen: _screen,
    );
    final tops = [
      for (final month in ['Nov 2026', 'Dec 2026', 'Aug 2026', 'Sep 2026'])
        tester.getTopLeft(_row(month)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('Add bill stands back while there is something to pay', (
    tester,
  ) async {
    Color? fill() => tester
        .widget<Material>(
          find.descendant(
            of: find.widgetWithText(FilledButton, 'Add bill'),
            matching: find.byType(Material),
          ),
        )
        .color;
    final colors = buildTheme(Brightness.light).colorScheme;
    await pumpApp(tester, bills: [_december], screen: _screen);
    expect(fill(), colors.secondaryContainer);

    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    expect(fill(), buildTheme(Brightness.light).extension<AppColors>()!.button);
  });

  testWidgets('a paid bill without a date still says it is paid', (
    tester,
  ) async {
    await pumpApp(
      tester,
      bills: [bill('a', period: DateTime(2026, 11), paid: true)],
      screen: _screen,
    );
    expect(_inRow('Nov 2026', 'Paid'), findsOneWidget);
  });

  testWidgets('paid bills are grouped by year, newest first', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      bills: [
        for (final period in [
          DateTime(2025, 12),
          DateTime(2026, 1),
          DateTime(2026, 2),
        ])
          bill('$period', period: period, paid: true),
      ],
      screen: _screen,
    );
    final tops = [
      for (final text in ['2026', 'Feb 2026', 'Jan 2026', '2025', 'Dec 2025'])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('bills of one year have no year heading', (tester) async {
    await pumpApp(tester, bills: [_november], screen: _screen);
    expect(find.text('2026'), findsNothing);
  });

  testWidgets('marking as paid counts the total down, with a light tap', (
    tester,
  ) async {
    final taps = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') taps.add(call.arguments);
        return null;
      },
    );
    await pumpApp(
      tester,
      bills: [
        _december,
        bill('o', period: DateTime(2026, 10), amount: 1000),
      ],
      screen: _screen,
    );
    expect(_inHero('₱3,310.80'), findsOneWidget);
    await tester.tap(find.text('Mark as paid').first);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_inHero('₱3,310.80'), findsNothing);
    expect(_inHero('₱1,000.00'), findsNothing);
    await tester.pumpAndSettle();
    expect(_inHero('₱1,000.00'), findsOneWidget);
    expect(taps, ['HapticFeedbackType.lightImpact']);
  });

  testWidgets('without animations everything changes at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.tap(find.text('Mark as paid'));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(find.text('All paid up'), findsOneWidget);
    expect(_inHero('Total unpaid'), findsNothing);
    expect(find.text('Unpaid bills'), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('only this account is counted', (tester) async {
    await pumpApp(
      tester,
      bills: [
        _december,
        bill('x', accountId: 'other', period: DateTime(2026, 10), amount: 999),
      ],
      screen: _screen,
    );
    expect(_inHero('₱2,310.80'), findsOneWidget);
    expect(find.text('Oct 2026'), findsNothing);
  });

  testWidgets('a bill is not overdue on its due day', (tester) async {
    await pumpApp(
      tester,
      bills: [
        bill('a', period: DateTime(2026, 12), dueDate: DateTime(2026, 12, 25)),
      ],
      screen: _screen,
    );
    expect(_inHero('Due today'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('Overdue'), findsNothing);
  });

  testWidgets('a bill is overdue from the day after', (tester) async {
    await pumpApp(
      tester,
      bills: [
        _december,
        bill('a', period: DateTime(2026, 11), dueDate: DateTime(2026, 12, 24)),
      ],
      screen: _screen,
    );
    expect(_inHero('1 bill overdue'), findsOneWidget);
    expect(_inRow('Nov 2026', 'Overdue'), findsOneWidget);
    expect(_inRow('Dec 2026', 'Unpaid'), findsOneWidget);
  });

  testWidgets('with several unpaid bills the earliest due date is next', (
    tester,
  ) async {
    await pumpApp(
      tester,
      bills: [
        bill('c', period: DateTime(2026, 10)),
        bill('a', period: DateTime(2026, 12), dueDate: DateTime(2027, 1, 20)),
        bill('b', period: DateTime(2026, 11), dueDate: DateTime(2027, 1, 4)),
      ],
      screen: _screen,
    );
    expect(_inHero('₱300.00'), findsOneWidget);
    expect(_inHero('Next due Jan 4, 2027'), findsOneWidget);
  });

  testWidgets('a bill without a due date is only unpaid', (tester) async {
    await pumpApp(
      tester,
      bills: [bill('a', period: DateTime(2020))],
      screen: _screen,
    );
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.textContaining('Due'), findsNothing);
    expect(find.textContaining('due'), findsNothing);
  });

  testWidgets('says so when everything is paid', (tester) async {
    await pumpApp(tester, bills: [_november], screen: _screen);
    expect(_inHero('All paid up'), findsOneWidget);
    expect(find.byType(SuccessMark), findsOneWidget);
    expect(find.text('Unpaid bills'), findsNothing);
  });

  testWidgets('without bills it invites adding one', (tester) async {
    await pumpApp(tester, screen: _screen);
    expect(find.text('No bills yet'), findsOneWidget);
    expect(find.text('All paid up'), findsNothing);
    expect(find.textContaining('₱'), findsNothing);

    await tester.tap(find.text('Add bill'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '1500');
    await tester.tap(find.text('Save bill'));
    await tester.pumpAndSettle();

    expect(find.byType(BillForm), findsNothing);
    expect(_inRow('Dec 2026', '₱1,500.00'), findsOneWidget);
  });

  testWidgets('damaged bills are reported and left alone', (tester) async {
    await pumpApp(tester, rawBills: 'damaged', screen: _screen);
    expect(find.text('Could not load the bills.'), findsOneWidget);
    expect(find.textContaining('₱'), findsNothing);
    expect(find.text('All paid up'), findsNothing);
    expect(find.text('No bills yet'), findsNothing);

    // Nothing can be saved, so the form does not open.
    await tester.tap(find.text('Add bill'));
    await tester.pumpAndSettle();
    expect(find.byType(BillForm), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load the bills.'), findsOneWidget);
    expect(await rawSavedBills(), 'damaged');
  });

  testWidgets('marking as paid records today, and can be undone', (
    tester,
  ) async {
    await pumpApp(tester, bills: [_december], screen: _screen);

    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    expect(find.text('All paid up'), findsOneWidget);
    expect(_inRow('Dec 2026', 'Paid Dec 25, 2026'), findsOneWidget);
    var saved = (await savedBills()).single;
    expect(saved.paid, isTrue);
    expect(saved.paidDate, DateTime(2026, 12, 25));

    await _choose(tester, 'Dec 2026', 'Mark as unpaid');
    expect(_inHero('₱2,310.80'), findsOneWidget);
    expect(_inRow('Dec 2026', 'Unpaid'), findsOneWidget);
    saved = (await savedBills()).single;
    expect(saved.toJson(), _december.toJson());
  });

  testWidgets('marking as paid is confirmed, with an undo', (tester) async {
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();

    expect(find.text('Dec 2026 marked as paid'), findsOneWidget);
    // It must not cover the main button.
    expect(
      tester.getRect(find.byType(SnackBar)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(BottomActionBar)).top),
    );

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(_inRow('Dec 2026', 'Unpaid'), findsOneWidget);
    expect((await savedBills()).single.toJson(), _december.toJson());
  });

  testWidgets('the paid message goes away by itself', (tester) async {
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('with a screen reader the undo waits', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('undo is only offered for the last change', (tester) async {
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    await _choose(tester, 'Dec 2026', 'Mark as unpaid');
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('right after paying it offers to add the reference number', (
    tester,
  ) async {
    await pumpApp(tester, bills: [_december, _november], screen: _screen);
    final offer = find.text('Add reference number');
    expect(offer, findsNothing);

    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    // Only for the bill that was just paid.
    expect(offer, findsOneWidget);
    await tester.tap(offer);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(offer, findsOneWidget);

    await tester.tap(offer);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' 9021 AB7 ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(offer, findsNothing);
    expect(_inRow('Dec 2026', 'Ref. 9021 AB7'), findsOneWidget);

    // Unpaid by mistake: hidden, and back when it is paid again.
    await _choose(tester, 'Dec 2026', 'Mark as unpaid');
    expect(find.textContaining('9021 AB7'), findsNothing);
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    expect(_inRow('Dec 2026', 'Ref. 9021 AB7'), findsOneWidget);
  });

  testWidgets('the reference question fits a narrow screen with large text', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.scrollUntilVisible(find.text('Mark as paid'), 100);
    await tester.ensureVisible(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    // On so small a screen the message covers the list for a moment.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    final offer = find.text('Add reference number');
    await tester.scrollUntilVisible(offer, 100);
    await tester.ensureVisible(offer);
    await tester.pumpAndSettle();
    await tester.tap(offer);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('a failed save is not reported as paid', (tester) async {
    await pumpApp(
      tester,
      bills: [_december],
      screen: _screen,
      overrides: [billsStoreProvider.overrideWithValue(_ReadOnlyStore())],
    );
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    expect(find.text('The change could not be saved.'), findsOneWidget);
    expect(find.textContaining('marked as paid'), findsNothing);
    expect(_inRow('Dec 2026', 'Unpaid'), findsOneWidget);
  });

  testWidgets('a bill is deleted only after confirming', (tester) async {
    await pumpApp(tester, bills: [_december, _november], screen: _screen);

    await _choose(tester, 'Dec 2026', 'Delete');
    expect(find.text('Delete the Dec 2026 bill?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Dec 2026'), findsOneWidget);
    expect(await savedBills(), hasLength(2));

    await _choose(tester, 'Dec 2026', 'Delete');
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Dec 2026'), findsNothing);
    expect([for (final Bill b in await savedBills()) b.id], ['nov']);
  });

  testWidgets('tapping a bill opens it for editing', (tester) async {
    await pumpApp(tester, bills: [_december], screen: _screen);
    await tester.tap(find.text('Dec 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Edit bill'), findsOneWidget);
    expect(find.text('2310.8'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('is readable and easy to tap, ${brightness.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(
        tester,
        bills: [
          _december,
          _november,
          bill('o', period: DateTime(2026, 10), dueDate: DateTime(2026, 11, 4)),
        ],
        screen: _screen,
        brightness: brightness,
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }

  testWidgets('fits a narrow screen with large text', (tester) async {
    useNarrowLargeText(tester);
    await pumpApp(
      tester,
      bills: [
        bill(
          'dec',
          period: DateTime(2026, 12),
          amount: 999999999,
          dueDate: DateTime(2026, 12, 20),
          kwh: 123456.7,
          note: 'A long note about what happened to the meter this month',
        ),
        _november,
      ],
      screen: _screen,
    );
    await tester.scrollUntilVisible(find.text('Mark as paid'), 100);
    await tester.scrollUntilVisible(find.text('Paid Dec 2, 2026'), 100);
    expect(find.text('Add bill'), findsOneWidget);
  });

  testWidgets('the empty state fits a narrow screen with large text', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    await pumpApp(tester, screen: _screen);
    expect(find.text('No bills yet'), findsOneWidget);
    expect(find.text('Add bill'), findsOneWidget);
  });
}
