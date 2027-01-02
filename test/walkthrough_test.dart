import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/widgets/surfaces.dart';
import 'package:siga_companion/features/usage/usage_chart.dart';

import 'helpers.dart';

Finder _inHero(String text) =>
    find.descendant(of: find.byType(HeroPanel), matching: find.text(text));

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _addBill(
  WidgetTester tester, {
  required String amount,
  required String kwh,
}) async {
  await _tap(tester, find.widgetWithText(FilledButton, 'Add bill'));
  await tester.enterText(_field('Amount'), amount);
  await tester.enterText(_field('kWh used'), kwh);
  await _tap(tester, find.byType(FilledButton).last);
}

void main() {
  testWidgets('"All paid up" looks the same on Home and in the account', (
    tester,
  ) async {
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [bill('1', period: DateTime(2026, 12), paid: true)],
    );
    (double, double) lefts() => (
      tester.getTopLeft(find.text('All paid up')).dx,
      tester.getTopLeft(find.byType(SuccessMark)).dx,
    );
    final onHome = lefts();
    await _tap(tester, find.text('Home'));
    expect(lefts(), onHome);
    expect(onHome.$1, onHome.$2);
  });

  testWidgets('from an empty app to a paid bill and a usage chart', (
    tester,
  ) async {
    // Tall enough that whole screens are built.
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);

    await _tap(tester, find.text('Add account'));
    await tester.enterText(_field('Nickname'), 'Home');
    await _tap(tester, find.byType(FilledButton).last);

    // The month is filled in: December, then November as December is taken.
    await _tap(tester, find.text('Home'));
    await _addBill(tester, amount: '2,184.35', kwh: '176');
    await _addBill(tester, amount: '1000', kwh: '100');
    expect(find.text('Dec 2026'), findsOneWidget);
    expect(find.text('Nov 2026'), findsOneWidget);
    expect(_inHero('₱3,184.35'), findsOneWidget);

    // The older bill comes first.
    await _tap(tester, find.text('Mark as paid').first);
    expect(_inHero('₱2,184.35'), findsOneWidget);

    await _tap(tester, find.text('Usage'));
    expect(find.byType(UsageChart), findsOneWidget);
    expect(find.textContaining('176 kWh'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Nov 2026: 100 kWh')), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_inHero('₱2,184.35'), findsOneWidget);
  });
}
