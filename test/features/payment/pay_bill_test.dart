import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/bills/bills_tab.dart';
import 'package:siga_companion/features/payment/wallet_service.dart';

import '../../helpers.dart';

class _FakeWallets extends WalletService {
  _FakeWallets({this.result = WalletOpenResult.app, this.copyWorks = true});

  final WalletOpenResult result;
  final bool copyWorks;
  final calls = <String>[];

  @override
  Future<bool> copy(String text) async {
    calls.add('copy $text');
    return copyWorks;
  }

  @override
  Future<WalletOpenResult> open(Wallet wallet) async {
    calls.add('open ${wallet.name}');
    return result;
  }
}

final _december = bill(
  'dec',
  period: DateTime(2026, 12),
  amount: 2310.8,
  dueDate: DateTime(2027, 1, 4),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The button in the sheet, not the one in the list behind it.
final _sheetMarkPaid = find.descendant(
  of: find.byType(BottomSheet),
  matching: find.text('Mark as paid'),
);

/// Opens the payment sheet for [unpaid].
Future<_FakeWallets> _open(
  WidgetTester tester, {
  _FakeWallets? wallets,
  SavedAccount account = home,
  Bill? unpaid,
  Brightness brightness = Brightness.light,
}) async {
  final fake = wallets ?? _FakeWallets();
  await pumpApp(
    tester,
    accounts: [account],
    bills: [unpaid ?? _december],
    screen: const Scaffold(body: BillsTab(accountId: 'home')),
    brightness: brightness,
    overrides: [walletServiceProvider.overrideWithValue(fake)],
  );
  await _tap(tester, find.text('Pay bill'));
  return fake;
}

void main() {
  testWidgets('only unpaid bills can be paid', (tester) async {
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [
        _december,
        bill('nov', period: DateTime(2026, 11), paid: true),
      ],
      screen: const Scaffold(body: BillsTab(accountId: 'home')),
    );
    expect(find.text('Pay bill'), findsOneWidget);
  });

  testWidgets('shows what to pay and who makes the payment', (tester) async {
    await _open(tester);
    expect(find.text('Pay the Dec 2026 bill'), findsOneWidget);
    // Dashes are only for reading. Wallets get plain digits.
    expect(find.text('10-00000-001'), findsOneWidget);
    expect(find.text('₱2,310.80'), findsWidgets);
    expect(find.textContaining('You make the payment'), findsOneWidget);
    expect(find.textContaining('penalty'), findsNothing);
  });

  testWidgets('lists the steps, in line with what gets copied', (tester) async {
    await _open(tester);
    expect(
      find.text('Open a wallet below. The account number is copied for you.'),
      findsOneWidget,
    );
    expect(
      find.text('Choose your electric cooperative as the biller.'),
      findsOneWidget,
    );
    expect(
      find.text('Paste the account number, enter the amount, and pay.'),
      findsOneWidget,
    );
  });

  for (final wallet in Wallet.values) {
    testWidgets('copies the account number, then opens ${wallet.label}', (
      tester,
    ) async {
      final wallets = await _open(tester);
      await _tap(tester, find.text('Open ${wallet.label}'));
      expect(wallets.calls, ['copy 1000000001', 'open ${wallet.name}']);
      expect(find.textContaining('Account number copied.'), findsOneWidget);
      expect(find.text('Did you pay in ${wallet.label}?'), findsOneWidget);
    });
  }

  testWidgets('asks about the payment only after a wallet opened', (
    tester,
  ) async {
    await _open(tester);
    expect(find.textContaining('Did you pay'), findsNothing);
    expect(_sheetMarkPaid, findsNothing);
  });

  testWidgets('after paying, the bill can be marked as paid from the sheet', (
    tester,
  ) async {
    await _open(tester);
    await _tap(tester, find.text('Open GCash'));
    await _tap(tester, _sheetMarkPaid);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Dec 2026 marked as paid'), findsOneWidget);
    expect(find.text('All paid up'), findsOneWidget);
  });

  testWidgets('each detail can be copied, without the peso sign', (
    tester,
  ) async {
    final wallets = await _open(tester);
    await _tap(tester, find.byTooltip('Copy amount'));
    expect(find.text('Amount copied.'), findsOneWidget);
    await _tap(tester, find.byTooltip('Copy account number'));
    expect(find.text('Account number copied.'), findsOneWidget);
    expect(wallets.calls, ['copy 2310.80', 'copy 1000000001']);
  });

  testWidgets('a number that was saved with dashes is copied without', (
    tester,
  ) async {
    final wallets = await _open(
      tester,
      account: const SavedAccount(
        id: 'home',
        nickname: 'Home',
        accountNumber: '10-00000-001',
      ),
    );
    await _tap(tester, find.text('Open Maya'));
    expect(wallets.calls, ['copy 1000000001', 'open maya']);
  });

  testWidgets('without an account number it copies the amount', (tester) async {
    final wallets = await _open(
      tester,
      account: const SavedAccount(id: 'home', nickname: 'Home'),
    );
    expect(find.byTooltip('Copy account number'), findsNothing);
    expect(find.textContaining('has no account number'), findsOneWidget);
    expect(find.textContaining('The amount is copied'), findsOneWidget);
    expect(
      find.text('Enter the account number, paste the amount, and pay.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Open GCash'));
    expect(wallets.calls, ['copy 2310.80', 'open gcash']);
  });

  testWidgets('an overdue bill warns about a penalty', (tester) async {
    await _open(
      tester,
      unpaid: bill(
        'nov',
        period: DateTime(2026, 11),
        dueDate: DateTime(2026, 12, 3),
      ),
    );
    expect(find.textContaining('penalty'), findsOneWidget);
  });

  testWidgets('says when the wallet is not installed', (tester) async {
    await _open(tester, wallets: _FakeWallets(result: WalletOpenResult.store));
    await _tap(tester, find.text('Open Maya'));
    expect(find.textContaining('store page'), findsOneWidget);
    expect(_sheetMarkPaid, findsNothing);
  });

  testWidgets('says when copying and opening fail', (tester) async {
    await _open(
      tester,
      wallets: _FakeWallets(result: WalletOpenResult.failed, copyWorks: false),
    );
    await _tap(tester, find.text('Open GCash'));
    expect(
      find.textContaining('account number could not be copied'),
      findsOneWidget,
    );
    expect(find.textContaining('GCash could not be opened'), findsOneWidget);
    expect(_sheetMarkPaid, findsNothing);
  });

  testWidgets('opening a wallet does not mark the bill as paid', (
    tester,
  ) async {
    await _open(tester);
    await _tap(tester, find.text('Open GCash'));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Mark as paid'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('is readable and easy to tap, ${brightness.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, brightness: brightness);
      for (final opened in [false, true]) {
        if (opened) await _tap(tester, find.text('Open GCash'));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }
      semantics.dispose();
    });
  }

  testWidgets('fits a 320 px screen at 2x text', (tester) async {
    useNarrowLargeText(tester);
    await _open(tester);
    await _tap(tester, find.text('Open Maya'));
    // The question scrolls into view by itself.
    expect(tester.getRect(_sheetMarkPaid).bottom, lessThanOrEqualTo(568));
    expect(
      tester.getRect(find.text('Did you pay in Maya?')).top,
      greaterThanOrEqualTo(0),
    );
  });
}
