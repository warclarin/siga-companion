import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  final due = bill(
    '1',
    period: DateTime(2026, 12),
    dueDate: DateTime(2026, 12, 25),
  );

  testWidgets('a bill becomes overdue when the app is reopened days later', (
    tester,
  ) async {
    var now = testNow;
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [due],
      clock: () => now,
    );
    expect(find.text('Due Dec 25, 2026'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Due today'), findsOneWidget);

    void moveTo(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    moveTo(AppLifecycleState.inactive);
    moveTo(AppLifecycleState.hidden);
    moveTo(AppLifecycleState.paused);
    now = DateTime(2026, 12, 27, 8);
    moveTo(AppLifecycleState.hidden);
    moveTo(AppLifecycleState.inactive);
    moveTo(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Due today'), findsNothing);
    expect(find.text('Overdue'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    // On the total and on the card.
    expect(find.text('1 bill overdue'), findsNWidgets(2));
  });

  testWidgets('a bill becomes overdue at midnight while the app is open', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 25, 23, 59);
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [due],
      clock: () => now,
    );
    expect(find.text('1 unpaid bill'), findsOneWidget);
    now = DateTime(2026, 12, 26);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('1 bill overdue'), findsNWidgets(2));
  });
}
