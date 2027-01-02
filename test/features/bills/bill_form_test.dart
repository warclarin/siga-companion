import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/format.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/bills/bill_form.dart';
import 'package:siga_companion/features/bills/bills_tab.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';
import 'saved_bills.dart';

const _screen = Scaffold(body: BillsTab(accountId: 'home'));

final _december = bill(
  'dec',
  period: DateTime(2026, 12),
  amount: 2184.35,
  dueDate: DateTime(2027, 1, 4),
  kwh: 300,
  note: 'Two aircons',
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);

/// The month and dates, which open a dialog.
Finder _picker(String label) => find.widgetWithText(InkWell, label);

Future<void> _openAdd(
  WidgetTester tester, {
  List<Bill> bills = const [],
}) async {
  await pumpApp(tester, bills: bills, screen: _screen);
  await tester.tap(find.text('Add bill'));
  await tester.pumpAndSettle();
}

Future<void> _openEdit(
  WidgetTester tester,
  Bill bill, {
  List<Bill> others = const [],
}) async {
  await pumpApp(tester, bills: [bill, ...others], screen: _screen);
  await tester.tap(find.text(bill.periodLabel));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Save bill'));
  await tester.pumpAndSettle();
}

Future<void> _pickMonth(WidgetTester tester, String month) async {
  await _tap(tester, _picker('Month'));
  await _tap(tester, find.widgetWithText(TextButton, month));
}

Future<void> _pickDay(WidgetTester tester, String label, String day) async {
  await _tap(tester, _picker(label));
  await tester.tap(find.text(day));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Fails, or waits for [gate], when saving.
class _TestStore extends BillsStore {
  _TestStore({this.gate});

  final Completer<void>? gate;
  int saves = 0;

  @override
  Future<List<Bill>> load() async => [];

  @override
  Future<void> save(List<Bill> bills) async {
    saves++;
    if (gate == null) throw StateError('Could not write saved_bills.');
    await gate!.future;
  }
}

Future<void> _pumpWithStore(WidgetTester tester, BillsStore store) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => testNow),
        billsStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(theme: buildTheme(Brightness.light), home: _screen),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add bill'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an amount is enough to add a bill for this month', (
    tester,
  ) async {
    await _openAdd(tester);
    expect(find.text('Dec 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '₱2,310.80');
    await _save(tester);

    expect(find.byType(BillForm), findsNothing);
    final saved = (await savedBills()).single;
    expect(saved.id, isNotEmpty);
    expect(
      saved.toJson(),
      bill(saved.id, period: DateTime(2026, 12), amount: 2310.8).toJson(),
    );
  });

  testWidgets('every detail can be filled in', (tester) async {
    await _openAdd(tester);
    await _pickMonth(tester, 'Nov');
    await tester.enterText(_field('Amount'), '2310.8');
    // The calendar opens on the bill's month.
    await _pickDay(tester, 'Due date', '28');
    await tester.enterText(_field('kWh used'), '1,176.5');
    await _tap(tester, find.byType(Switch));
    expect(find.text('Dec 25, 2026'), findsOneWidget);
    await _pickDay(tester, 'Paid on', '20');
    await tester.enterText(_field('Reference number'), ' 9021AB7 ');
    await tester.ensureVisible(_field('Note'));
    await tester.enterText(_field('Note'), ' Hot month ');
    await _save(tester);

    final saved = (await savedBills()).single;
    expect(
      saved.toJson(),
      bill(
        saved.id,
        period: DateTime(2026, 11),
        amount: 2310.8,
        dueDate: DateTime(2026, 11, 28),
        kwh: 1176.5,
        paid: true,
        paidDate: DateTime(2026, 12, 20),
        reference: '9021AB7',
        note: 'Hot month',
      ).toJson(),
    );
  });

  testWidgets('starts on the latest month without a bill', (tester) async {
    await _openAdd(
      tester,
      bills: [
        bill('a', period: DateTime(2026, 12)),
        bill('b', period: DateTime(2026, 11)),
        bill('c', period: DateTime(2026, 9)),
        bill('d', accountId: 'other', period: DateTime(2026, 10)),
      ],
    );
    expect(find.text('Oct 2026'), findsOneWidget);
  });

  testWidgets('goes back into last year if it has to', (tester) async {
    await _openAdd(
      tester,
      bills: [
        for (var m = 1; m <= 12; m++) bill('$m', period: DateTime(2026, m)),
      ],
    );
    expect(find.text('Dec 2025'), findsOneWidget);
  });

  testWidgets('the months form an even grid, with the current one marked', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _openAdd(tester);
    await _tap(tester, _picker('Month'));
    final cells = [
      for (final month in monthNames)
        tester.getRect(find.widgetWithText(TextButton, month)),
    ];
    for (final (i, cell) in cells.indexed) {
      expect(cell.size, cells.first.size);
      expect(cell.left, moreOrLessEquals(cells[i % 4].left));
      expect(cell.top, moreOrLessEquals(cells[i - i % 4].top));
    }
    expect(
      tester.getSemantics(find.widgetWithText(TextButton, 'Dec')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(find.widgetWithText(TextButton, 'Nov')),
      isSemantics(isSelected: false, isButton: true),
    );
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('the month dialog can change the year, or be cancelled', (
    tester,
  ) async {
    await _openAdd(tester);
    await _tap(tester, _picker('Month'));
    await _tap(tester, find.byTooltip('Previous year'));
    await _tap(tester, find.byTooltip('Previous year'));
    await _tap(tester, find.byTooltip('Next year'));
    await _tap(tester, find.widgetWithText(TextButton, 'Mar'));
    expect(find.text('Mar 2025'), findsOneWidget);

    await _tap(tester, _picker('Month'));
    await _tap(tester, find.text('Cancel'));
    expect(find.text('Mar 2025'), findsOneWidget);
  });

  testWidgets('shows the cost per kWh while typing', (tester) async {
    await _openAdd(tester);
    const invitation = 'Add it to see your cost per kWh.';
    expect(find.text(invitation), findsOneWidget);

    await tester.enterText(_field('kWh used'), '200');
    await tester.pump();
    expect(find.text(invitation), findsOneWidget);

    await tester.enterText(_field('Amount'), '2,500');
    await tester.pump();
    expect(find.text('About ₱12.50 per kWh'), findsOneWidget);
    expect(find.text(invitation), findsNothing);

    await tester.enterText(_field('kWh used'), '20');
    await tester.pump();
    expect(find.text('About ₱125.00 per kWh'), findsOneWidget);

    // Nothing to divide by, or not a number yet.
    for (final input in ['0', '', '1,2']) {
      await tester.enterText(_field('kWh used'), input);
      await tester.pump();
      expect(find.textContaining('About'), findsNothing, reason: input);
      expect(find.text(invitation), findsOneWidget, reason: input);
    }
  });

  testWidgets('editing a bill shows its cost per kWh at once', (tester) async {
    await _openEdit(tester, _december);
    expect(find.text('About ₱7.28 per kWh'), findsOneWidget);
  });

  testWidgets('an amount is needed', (tester) async {
    await _openAdd(tester);
    await _save(tester);
    expect(find.text('Enter the amount.'), findsOneWidget);

    for (final input in ['-5', '1,23', 'abc', '1000000000']) {
      await tester.enterText(_field('Amount'), input);
      await _save(tester);
      expect(
        find.text('Enter an amount like 2,310.80.'),
        findsOneWidget,
        reason: input,
      );
    }
    expect(await savedBills(), isEmpty);

    await tester.enterText(_field('Amount'), '0');
    await _save(tester);
    expect((await savedBills()).single.amount, 0);
  });

  testWidgets('kWh can be blank, but not wrong', (tester) async {
    await _openAdd(tester);
    await tester.enterText(_field('Amount'), '100');
    await tester.enterText(_field('kWh used'), '-3');
    await _save(tester);
    expect(find.text('Enter a number like 245.'), findsOneWidget);
    expect(await savedBills(), isEmpty);

    await tester.enterText(_field('kWh used'), '');
    await _save(tester);
    expect((await savedBills()).single.kwh, isNull);
  });

  testWidgets('a second bill for the month is refused with a reason', (
    tester,
  ) async {
    await _openAdd(tester, bills: [_december]);
    await _pickMonth(tester, 'Dec');
    await tester.enterText(_field('Amount'), '100');
    await _save(tester);
    expect(
      find.textContaining('already have a bill for Dec 2026'),
      findsOneWidget,
    );
    expect(await savedBills(), hasLength(1));

    // Choosing another month clears the message and keeps the amount.
    await _pickMonth(tester, 'Nov');
    expect(find.textContaining('already have a bill'), findsNothing);
    await _save(tester);
    expect(await savedBills(), hasLength(2));
  });

  testWidgets('a bill cannot be moved onto another month\'s bill', (
    tester,
  ) async {
    final november = bill('nov', period: DateTime(2026, 11));
    await _openEdit(tester, _december, others: [november]);
    await _pickMonth(tester, 'Nov');
    await _save(tester);
    expect(
      find.textContaining('already have a bill for Nov 2026'),
      findsOneWidget,
    );
    expect(
      [for (final b in await savedBills()) b.toJson()],
      [_december.toJson(), november.toJson()],
    );
  });

  testWidgets('saving an edit without changes keeps the bill the same', (
    tester,
  ) async {
    await _openEdit(tester, _december);
    expect(find.text('2184.35'), findsOneWidget);
    expect(find.text('300'), findsOneWidget);
    await _save(tester);
    expect(find.byType(BillForm), findsNothing);
    expect((await savedBills()).single.toJson(), _december.toJson());
  });

  testWidgets('an edit replaces the bill, and optional details can go', (
    tester,
  ) async {
    await _openEdit(tester, _december);
    await tester.enterText(_field('Amount'), '2500');
    await _tap(tester, find.byTooltip('Clear due date'));
    await tester.enterText(_field('kWh used'), '');
    await tester.enterText(_field('Note'), '');
    await _save(tester);
    expect(
      (await savedBills()).single.toJson(),
      bill('dec', period: DateTime(2026, 12), amount: 2500).toJson(),
    );
  });

  testWidgets('turning paid off clears the paid date', (tester) async {
    await _openEdit(tester, _december.markPaid(DateTime(2026, 12, 2)));
    expect(find.text('Dec 2, 2026'), findsOneWidget);
    await _tap(tester, find.byType(Switch));
    expect(find.text('Paid on'), findsNothing);
    await _save(tester);
    expect((await savedBills()).single.toJson(), _december.toJson());
  });

  testWidgets('the reference number is only for a paid bill', (tester) async {
    await _openEdit(tester, _december);
    expect(_field('Reference number'), findsNothing);
    await _tap(tester, find.byType(Switch));
    await tester.enterText(_field('Reference number'), 'AB12');
    await _tap(tester, find.byType(Switch));
    expect(_field('Reference number'), findsNothing);
    await _save(tester);
    // Kept out of sight, in case turning it off was a mistake.
    expect((await savedBills()).single.toJson(), {
      ..._december.toJson(),
      'reference': 'AB12',
    });
  });

  testWidgets('turning paid off and on again keeps the reference number', (
    tester,
  ) async {
    await _openEdit(
      tester,
      bill('a', period: DateTime(2026, 12), paid: true, reference: 'AB12'),
    );
    expect(find.text('AB12'), findsOneWidget);
    await tester.enterText(_field('Reference number'), 'CD34');
    await _tap(tester, find.byType(Switch));
    await _tap(tester, find.byType(Switch));
    expect(find.text('CD34'), findsOneWidget);
    await _save(tester);
    expect((await savedBills()).single.reference, 'CD34');
  });

  testWidgets('a reference number stops at 40 characters', (tester) async {
    await _openEdit(tester, bill('a', period: DateTime(2026, 12), paid: true));
    await tester.enterText(_field('Reference number'), 'A1' * 30);
    await _save(tester);
    expect((await savedBills()).single.reference, 'A1' * 20);
  });

  testWidgets('says when the bill could not be saved', (tester) async {
    await pumpApp(
      tester,
      rawBills: 'damaged',
      screen: const BillForm(accountId: 'home'),
    );
    await tester.enterText(_field('Amount'), '100');
    await _save(tester);
    expect(
      find.text('The bill could not be saved. Please try again.'),
      findsOneWidget,
    );
    expect(await rawSavedBills(), 'damaged');
  });

  testWidgets('a failed write is not mistaken for a duplicate month', (
    tester,
  ) async {
    await _pumpWithStore(tester, _TestStore());
    await tester.enterText(_field('Amount'), '100');
    await _save(tester);
    expect(
      find.text('The bill could not be saved. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('tapping save twice saves once', (tester) async {
    final gate = Completer<void>();
    final store = _TestStore(gate: gate);
    await _pumpWithStore(tester, store);
    await tester.enterText(_field('Amount'), '100');
    await tester.tap(find.text('Save bill'));
    await tester.tap(find.text('Save bill'));
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    gate.complete();
    await tester.pumpAndSettle();
    expect(store.saves, 1);
    expect(find.byType(BillForm), findsNothing);
    expect(find.text('₱100.00'), findsWidgets);
  });

  testWidgets('leaving while it saves does not close another screen', (
    tester,
  ) async {
    final gate = Completer<void>();
    await _pumpWithStore(tester, _TestStore(gate: gate));
    await tester.enterText(_field('Amount'), '100');
    await tester.tap(find.text('Save bill'));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(BillsTab), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('is readable and easy to tap, ${brightness.name}', (
      tester,
    ) async {
      // Tall enough for the whole form: text that is half covered by the
      // bottom bar cannot be measured.
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await pumpApp(
        tester,
        screen: BillForm(
          accountId: 'home',
          bill: _december.markPaid(DateTime(2026, 12, 2)),
        ),
        brightness: brightness,
      );
      await check();
      await tester.tap(_picker('Month'));
      await tester.pumpAndSettle();
      await check();
      semantics.dispose();
    });
  }

  testWidgets('fits a narrow screen with large text', (tester) async {
    useNarrowLargeText(tester);
    await _openAdd(tester, bills: [_december]);

    await _pickMonth(tester, 'Dec');
    await _tap(tester, find.byType(Switch));
    await tester.ensureVisible(_field('Reference number'));
    await tester.enterText(_field('Reference number'), 'A1' * 20);
    await tester.pumpAndSettle();
    // Both problems are at the top, out of view from down here.
    await _save(tester);
    expect(find.text('Enter the amount.').hitTestable(), findsOneWidget);

    await tester.enterText(_field('Amount'), '100');
    await tester.pumpAndSettle();
    await _tap(tester, find.byType(Switch));
    await _save(tester);
    final message = find.textContaining('already have a bill for Dec 2026');
    expect(
      tester.getTopLeft(message).dy,
      inInclusiveRange(kToolbarHeight, 120),
    );

    await _tap(tester, _picker('Due date'));
    await _tap(tester, find.text('Cancel'));
  });

  testWidgets('says when a save fails after leaving', (tester) async {
    final gate = Completer<void>();
    await _pumpWithStore(tester, _TestStore(gate: gate));
    await tester.enterText(_field('Amount'), '100');
    await tester.tap(find.text('Save bill'));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    gate.completeError(Exception('disk full'));
    await tester.pumpAndSettle();
    expect(
      find.text('The bill could not be saved. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('turning paid off and on again keeps the paid date', (
    tester,
  ) async {
    await _openEdit(tester, _december.markPaid(DateTime(2026, 12, 2)));
    await _tap(tester, find.byType(Switch));
    await _tap(tester, find.byType(Switch));
    expect(find.text('Dec 2, 2026'), findsOneWidget);
  });
}
