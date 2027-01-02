import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/backup.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/widget_pages.dart';
import 'package:siga_companion/features/accounts/home_screen.dart';
import 'package:siga_companion/features/home_widget/home_widget.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';

void main() {
  final december = bill(
    '1',
    period: DateTime(2026, 12),
    amount: 500,
    dueDate: DateTime(2027, 1, 4),
  );

  testWidgets('the widget hears of every change', (tester) async {
    final phone = FakeHomeWidget();
    await pumpApp(tester, accounts: const [home], homeWidget: phone);
    expect(phone.pages.single.headline, 'No bills yet');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    final accounts = container.read(accountsProvider.notifier);
    final bills = container.read(billsProvider.notifier);
    Future<void> after(Future<void> change, String headline) async {
      await change;
      await tester.pumpAndSettle();
      expect(phone.pages.first.headline, headline);
    }

    await after(bills.upsert(december), '₱500.00');
    await after(
      accounts.edit(const SavedAccount(id: 'home', nickname: 'Bahay')),
      '₱500.00',
    );
    expect(phone.pages.first.detail, 'Due Jan 4: Bahay');
    await after(bills.setPaid('1', true), 'All paid up');
    await after(bills.setPaid('1', false), '₱500.00');
    await after(bills.remove('1'), 'No bills yet');
    await after(bills.upsert(december), '₱500.00');
    await after(accounts.remove('home'), 'No bills yet');
  });

  testWidgets('a restored backup reaches the widget', (tester) async {
    final phone = FakeHomeWidget();
    late WidgetRef ref;
    await pumpApp(
      tester,
      homeWidget: phone,
      screen: Consumer(
        builder: (_, widgetRef, _) {
          ref = widgetRef;
          ref.listen(homeWidgetUpdateProvider, (_, _) {});
          return const SizedBox();
        },
      ),
    );
    await restoreBackup(
      ref,
      Backup(accounts: const [home], bills: [december], savedAt: testNow),
    );
    await tester.pumpAndSettle();
    expect(phone.pages.first.headline, '₱500.00');
  });

  testWidgets('damaged bills are not shown as nothing to pay', (tester) async {
    final phone = FakeHomeWidget();
    await pumpApp(
      tester,
      accounts: const [home],
      rawBills: 'not json',
      homeWidget: phone,
    );
    expect(phone.pages, unreadablePages);
  });

  testWidgets('the app works on when the widget fails', (tester) async {
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [december],
      homeWidget: FakeHomeWidget()..fails = true,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('₱500.00'), findsWidgets);
  });

  testWidgets('hands the phone days that sort as text', (tester) async {
    final calls = <MethodCall>[];
    const channel = MethodChannel('com.warren.sigacompanion/widget');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await const PhoneWidget().show(widgetPages(const [home], [december]));
    expect(calls.single.method, 'show');
    expect(jsonDecode(calls.single.arguments as String), [
      {
        'from': '',
        'label': 'Total unpaid',
        'headline': '₱500.00',
        'overdue': '',
        'detail': 'Due Jan 4: Home',
      },
      {
        'from': '2027-01-05',
        'label': 'Total unpaid',
        'headline': '₱500.00',
        'overdue': '1 bill overdue',
        'detail': '',
      },
    ]);
  });
}
