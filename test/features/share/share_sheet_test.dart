import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/core/widgets/surfaces.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/bills/bills_tab.dart';
import 'package:siga_companion/features/share/bill_picture.dart';
import 'package:siga_companion/features/share/share_service.dart';

import '../../helpers.dart';

/// A phone that keeps the picture it was asked to share.
class _FakeShare implements ShareService {
  Uint8List? png;
  bool fails = false;

  @override
  Future<void> shareImage(Uint8List png) async {
    if (fails) throw PlatformException(code: 'failed');
    this.png = png;
  }
}

const _screen = Scaffold(body: BillsTab(accountId: 'home'));

final _unpaid = bill(
  'dec',
  period: DateTime(2026, 12),
  amount: 2310.8,
  dueDate: DateTime(2027, 1, 4),
  kwh: 176.5,
  reference: 'REF123',
  note: 'Two aircons',
);
final _paid = bill(
  'dec',
  period: DateTime(2026, 12),
  amount: 2310.8,
  dueDate: DateTime(2027, 1, 4),
  paid: true,
  paidDate: DateTime(2026, 12, 2),
  reference: 'REF123',
  note: 'Two aircons',
);

Finder _inPicture(Finder matching) =>
    find.descendant(of: find.byType(BillPicture), matching: matching);

/// Everything the picture says, from top to bottom.
List<String> _words(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(_inPicture(find.byType(Text))))
    text.data!,
];

/// Opens the preview of [bill] from its menu.
Future<_FakeShare> _open(
  WidgetTester tester,
  Bill bill, {
  SavedAccount account = home,
  Brightness brightness = Brightness.light,
}) async {
  final share = _FakeShare();
  await pumpApp(
    tester,
    accounts: [account],
    bills: [bill],
    screen: _screen,
    brightness: brightness,
    overrides: [shareServiceProvider.overrideWithValue(share)],
  );
  final menu = find.byTooltip('Options for Dec 2026');
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Share'));
  await tester.pumpAndSettle();
  return share;
}

/// Taps "Share" and waits for the picture, which is made outside the test's
/// own clock.
Future<void> _share(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Share');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(button);
    await tester.pump();
    for (var i = 0; i < 200; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
      if (tester.widget<FilledButton>(button).onPressed != null) return;
    }
    fail('The picture was never made.');
  });
  await tester.pumpAndSettle();
}

Future<ui.Image> _decode(WidgetTester tester, Uint8List png) async =>
    (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(png);
      return (await codec.getNextFrame()).image;
    }))!;

void main() {
  testWidgets('an unpaid bill, without what is private', (tester) async {
    await _open(tester, _unpaid);
    expect(_words(tester), [
      'Home',
      'Electric bill for Dec 2026',
      'Amount',
      '₱2,310.80',
      'Due Jan 4, 2027',
      'Electricity used',
      '176.5 kWh',
      'Cost per kWh',
      '₱13.09',
      'Made with SIGA Companion. Not an official bill.',
    ]);
  });

  testWidgets('a paid bill without kWh, without what is private', (
    tester,
  ) async {
    await _open(tester, _paid);
    expect(_words(tester), [
      'Home',
      'Electric bill for Dec 2026',
      'Amount',
      '₱2,310.80',
      'Paid Dec 2, 2026',
      'Made with SIGA Companion. Not an official bill.',
    ]);
  });

  testWidgets('a bill without dates', (tester) async {
    await _open(tester, bill('dec', period: DateTime(2026, 12)));
    expect(_words(tester), contains('Not paid yet'));
    await _open(tester, bill('dec', period: DateTime(2026, 12), paid: true));
    expect(_words(tester), contains('Paid'));
  });

  testWidgets('the account number is only there when asked for', (
    tester,
  ) async {
    await _open(tester, _unpaid);
    final number = _inPicture(find.text('10-00000-001'));
    expect(number, findsNothing);
    final toggle = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(number, findsOneWidget);
    for (final secret in ['REF123', 'Two aircons']) {
      expect(_inPicture(find.textContaining(secret)), findsNothing);
    }
  });

  testWidgets('there is no switch without an account number', (tester) async {
    await _open(
      tester,
      _unpaid,
      account: const SavedAccount(id: 'home', nickname: 'Home'),
    );
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('the picture is light in a dark app', (tester) async {
    final share = await _open(tester, _unpaid, brightness: Brightness.dark);
    final inside = tester.element(_inPicture(find.byType(HeroPanel)));
    expect(Theme.of(inside).brightness, Brightness.light);

    await _share(tester);
    final image = await _decode(tester, share.png!);
    final pixels = (await tester.runAsync(image.toByteData))!;
    // The very corner: solid, and the light page colour.
    final page = buildTheme(Brightness.light).colorScheme.surface;
    expect(pixels.getUint32(0), (page.toARGB32() << 8 & 0xFFFFFFFF) | 0xFF);
  });

  testWidgets('sends a sharp PNG, whatever the phone', (tester) async {
    final share = await _open(tester, _unpaid);
    await _share(tester);
    expect(share.png!.take(4), [0x89, 0x50, 0x4E, 0x47]);
    final usual = await _decode(tester, share.png!);
    expect(usual.width, 1080);
    expect(find.text('The picture could not be shared.'), findsNothing);

    useNarrowLargeText(tester);
    final narrow = await _open(tester, _unpaid);
    await _share(tester);
    final small = await _decode(tester, narrow.png!);
    expect((small.width, small.height), (usual.width, usual.height));
  });

  testWidgets('the longest values fit', (tester) async {
    useNarrowLargeText(tester);
    final share = await _open(
      tester,
      bill(
        'dec',
        period: DateTime(2026, 12),
        amount: 999999999.99,
        dueDate: DateTime(2026, 12, 30),
        kwh: 999999999.9,
      ),
      account: SavedAccount(
        id: 'home',
        nickname: 'W' * 30,
        accountNumber: '1234567890',
      ),
    );
    final toggle = find.byType(SwitchListTile);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    final picture = tester.getRect(find.byType(BillPicture));
    for (final text in ['W' * 30, '₱999,999,999.99', '12-34567-890']) {
      final rect = tester.getRect(_inPicture(find.text(text)));
      expect(picture.left, lessThan(rect.left), reason: text);
      expect(picture.right, greaterThan(rect.right), reason: text);
    }
    await _share(tester);
    expect(share.png, isNotNull);
  });

  testWidgets('says so when sharing fails, and can try again', (tester) async {
    final share = await _open(tester, _unpaid);
    share.fails = true;
    await _share(tester);
    expect(find.text('The picture could not be shared.'), findsOneWidget);

    share.fails = false;
    await _share(tester);
    expect(find.text('The picture could not be shared.'), findsNothing);
    expect(share.png, isNotNull);
  });
}
