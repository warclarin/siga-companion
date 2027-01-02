import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/account_detail/account_detail_screen.dart';
import 'package:siga_companion/features/bills/bills_tab.dart';
import 'package:siga_companion/features/usage/usage_tab.dart';
import 'package:siga_companion/features/year/year_tab.dart';

import '../../helpers.dart';

void main() {
  testWidgets('shows the account, and opens on its bills', (tester) async {
    await pumpApp(
      tester,
      bills: [bill('a', period: DateTime(2026, 12), amount: 2310.8)],
      screen: const AccountDetailScreen(account: home),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Account 10-00000-001'), findsOneWidget);
    expect(find.text('Dec 2026'), findsOneWidget);

    await tester.tap(find.text('Usage'));
    await tester.pumpAndSettle();
    expect(find.byType(UsageTab), findsOneWidget);
    expect(find.byType(BillsTab), findsNothing);

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.byType(YearTab), findsOneWidget);
    expect(find.text('Total for 2026'), findsOneWidget);
  });

  testWidgets('leaves out a blank account number', (tester) async {
    await pumpApp(
      tester,
      screen: const AccountDetailScreen(
        account: SavedAccount(id: 'home', nickname: 'Home'),
      ),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.textContaining('Account'), findsNothing);
  });

  testWidgets('fits a narrow screen with large text', (tester) async {
    useNarrowLargeText(tester);
    final semantics = tester.ensureSemantics();
    await pumpApp(
      tester,
      bills: [bill('a', period: DateTime(2026, 12), amount: 2310.8)],
      screen: const AccountDetailScreen(
        account: SavedAccount(
          id: 'home',
          nickname: 'The old house in the province',
          accountNumber: '1000000001-0000000002',
        ),
      ),
    );
    for (final tab in ['Bills', 'Usage', 'Year']) {
      expect(find.text(tab).hitTestable(), findsOneWidget);
    }
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });
}
