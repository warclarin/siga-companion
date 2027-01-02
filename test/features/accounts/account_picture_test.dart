import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/backup.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/accounts/account_picture.dart';
import 'package:siga_companion/features/accounts/add_account_screen.dart';
import 'package:siga_companion/features/accounts/nickname.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';

/// One see-through pixel.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9'
  'awAAAABJRU5ErkJggg==',
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The icon that the card on the home screen shows.
Finder _onCard(IconData icon) => find.descendant(
  of: find.byType(AccountPicture),
  matching: find.byIcon(icon),
);

Future<void> _edit(WidgetTester tester) async {
  await _tap(tester, find.byTooltip('Options for Home'));
  await _tap(tester, find.text('Edit'));
}

void main() {
  test('the icon follows the nickname until one is picked', () {
    expect(AccountKind.of('My store'), AccountKind.store);
    expect(AccountKind.of('My store', icon: 'farm'), AccountKind.farm);
    // From a later version, or damaged.
    expect(AccountKind.of('My store', icon: 'castle'), AccountKind.store);
  });

  testWidgets('a picked icon is saved and stays after a new name', (
    tester,
  ) async {
    await pumpApp(tester, accounts: const [home]);
    expect(_onCard(Icons.home_outlined), findsOneWidget);
    await _edit(tester);
    await _tap(tester, find.byIcon(Icons.agriculture_outlined));
    await tester.enterText(find.byType(TextFormField).first, 'Store');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Save changes'));
    expect(_onCard(Icons.agriculture_outlined), findsOneWidget);
    expect((await AccountsStore().load()).single.icon, 'farm');
  });

  testWidgets('a photo replaces the icon, and an icon the photo', (
    tester,
  ) async {
    final receipts = FakeReceipts();
    final photos = FakePhotos('house.jpg');
    await pumpApp(
      tester,
      accounts: const [home],
      receipts: receipts,
      overrides: [photoPickerProvider.overrideWithValue(photos)],
    );
    await _edit(tester);
    await _tap(tester, find.text('Use a photo'));
    await _tap(tester, find.text('Choose from gallery'));
    await _tap(tester, find.text('Save changes'));
    final name = (await AccountsStore().load()).single.photo;
    expect(receipts.photos.keys, [name]);
    expect(photos.discarded, ['house.jpg']);

    await _edit(tester);
    await _tap(tester, find.text('Use an icon'));
    // Not gone yet, in case the user goes back.
    expect(receipts.photos.keys, [name]);
    await _tap(tester, find.text('Save changes'));
    expect(receipts.photos, isEmpty);
    expect(_onCard(Icons.home_outlined), findsOneWidget);
  });

  testWidgets('going back without saving keeps no photo', (tester) async {
    final receipts = FakeReceipts();
    await pumpApp(
      tester,
      accounts: const [home],
      receipts: receipts,
      overrides: [
        photoPickerProvider.overrideWithValue(FakePhotos('house.jpg')),
      ],
    );
    await _edit(tester);
    await _tap(tester, find.text('Use a photo'));
    await _tap(tester, find.text('Take a photo'));
    expect(receipts.photos, hasLength(1));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(receipts.photos, isEmpty);
    expect((await AccountsStore().load()).single.photo, '');
  });

  testWidgets('deleting an account deletes its photo', (tester) async {
    final receipts = FakeReceipts({'a.jpg': _pixel, 'other.jpg': _pixel});
    await pumpApp(
      tester,
      accounts: [home.withPhoto('a.jpg')],
      receipts: receipts,
    );
    await _tap(tester, find.byTooltip('Options for Home'));
    await _tap(tester, find.text('Delete'));
    await _tap(tester, find.text('Delete'));
    expect(receipts.photos.keys, ['other.jpg']);
  });

  testWidgets('a missing photo shows the icon', (tester) async {
    await pumpApp(tester, accounts: [home.withPhoto('gone.jpg')]);
    expect(_onCard(Icons.home_outlined), findsOneWidget);
  });

  test('a backup keeps the icon and the photo', () {
    final account = SavedAccount(
      id: 'home',
      nickname: 'Home',
      icon: 'farm',
      photo: 'a.jpg',
    );
    Backup copy(Map<String, dynamic> photos) => Backup.decode(
      Backup(
        accounts: [account],
        bills: const [],
        savedAt: testNow,
        photos: {for (final name in photos.keys) name: _pixel},
      ).encode(),
    );
    final whole = copy({'a.jpg': 1, 'unused.jpg': 1});
    expect(whole.photos.keys, ['a.jpg']);
    expect(whole.photos['a.jpg'], _pixel);
    expect(whole.accounts.single.icon, 'farm');
    expect(whole.accounts.single.photo, 'a.jpg');
    // The account matters more than a photo that is not there.
    expect(copy({}).accounts.single.photo, '');
  });

  for (final photo in ['', 'a.jpg']) {
    testWidgets('the choice fits and is easy to use, photo "$photo"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useNarrowLargeText(tester);
      tester.view.physicalSize = const Size(320, 3000);
      await pumpApp(
        tester,
        receipts: FakeReceipts({'a.jpg': _pixel}),
        screen: AddAccountScreen(account: home.withPhoto(photo)),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }
}
