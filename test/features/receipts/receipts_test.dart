import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/bills/bill_form.dart';
import 'package:siga_companion/features/bills/bills_tab.dart';
import 'package:siga_companion/features/receipts/receipt_screen.dart';
import 'package:siga_companion/features/share/bill_picture.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';
import '../bills/saved_bills.dart';

const _screen = Scaffold(body: BillsTab(accountId: 'home'));

/// One white pixel.
final _photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/'
  'PchI7wAAAABJRU5ErkJggg==',
);

final _plain = bill('nov', period: DateTime(2026, 11), paid: true);
final _withPhoto = _plain.withReceipt('old.jpg');

class _BrokenStore extends BillsStore {
  @override
  Future<void> save(List<Bill> bills) async => throw StateError('full');
}

void main() {
  late FakeReceipts receipts;
  late FakePhotos photos;
  setUp(() {
    receipts = FakeReceipts({'old.jpg': _photo});
    photos = FakePhotos('/cache/picked.jpg');
  });

  Future<void> pump(
    WidgetTester tester,
    Bill bill, {
    Brightness brightness = Brightness.light,
    bool broken = false,
  }) => pumpApp(
    tester,
    accounts: const [home],
    bills: [bill],
    screen: _screen,
    receipts: receipts,
    brightness: brightness,
    overrides: [
      photoPickerProvider.overrideWithValue(photos),
      if (broken) billsStoreProvider.overrideWithValue(_BrokenStore()),
    ],
  );

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> edit(
    WidgetTester tester,
    Bill bill, {
    bool broken = false,
  }) async {
    await pump(tester, bill);
    await tap(tester, 'Nov 2026');
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Future<String> savedReceipt() async => (await savedBills()).single.receipt;
  Iterable<String> kept() => receipts.photos.keys;

  testWidgets('a photo is added, and kept once the bill is saved', (
    tester,
  ) async {
    await edit(tester, _plain);
    await tap(tester, 'Add receipt photo');
    await tap(tester, 'Take a photo');
    expect(photos.asked, ['camera']);
    expect(photos.discarded, ['/cache/picked.jpg']);
    expect(find.text('View photo'), findsOneWidget);
    expect(await savedReceipt(), '');

    await tap(tester, 'Save bill');
    expect(await savedReceipt(), 'new1.jpg');
    expect(kept(), containsAll(['new1.jpg']));
  });

  testWidgets('only a paid bill asks for a receipt', (tester) async {
    await edit(tester, _plain.markUnpaid());
    expect(find.text('Add receipt photo'), findsNothing);
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Add receipt photo'), findsOneWidget);
  });

  testWidgets('an unpaid bill can have a photo of the paper one', (
    tester,
  ) async {
    await edit(tester, _plain.markUnpaid());
    await tap(tester, 'Add bill photo');
    await tap(tester, 'Take a photo');
    await tap(tester, 'Save bill');
    final saved = (await savedBills()).single;
    expect((saved.photo, saved.receipt), ('new1.jpg', ''));

    await tap(tester, 'Bill photo');
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.text('Bill photo'), findsOneWidget);
  });

  testWidgets('the bill and its receipt each keep their own photo', (
    tester,
  ) async {
    await edit(tester, _withPhoto);
    await tap(tester, 'Add bill photo');
    await tap(tester, 'Choose from gallery');
    await tap(tester, 'Save bill');
    var saved = (await savedBills()).single;
    expect((saved.photo, saved.receipt), ('new1.jpg', 'old.jpg'));
    expect(kept(), ['old.jpg', 'new1.jpg']);

    await tap(tester, 'Nov 2026');
    await tester.ensureVisible(find.text('Remove photo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo').first);
    await tester.pumpAndSettle();
    await tap(tester, 'Save bill');
    saved = (await savedBills()).single;
    expect((saved.photo, saved.receipt), ('', 'old.jpg'));
    expect(kept(), ['old.jpg']);
  });

  testWidgets('both photos fit a narrow screen with large text', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    receipts.photos['bill.jpg'] = _photo;
    await pump(tester, _withPhoto.withPhoto('bill.jpg'));
    await tester.scrollUntilVisible(find.text('Bill photo'), 100);
    await tap(tester, 'Bill photo');
    expect(find.byType(ReceiptScreen), findsOneWidget);
    await leave(tester);
    await tap(tester, 'Nov 2026');
    expect(find.text('View photo', skipOffstage: false), findsNWidgets(2));
  });

  testWidgets('leaving without saving keeps the old photo and no other', (
    tester,
  ) async {
    await edit(tester, _withPhoto);
    await tap(tester, 'Replace photo');
    await tap(tester, 'Choose from gallery');
    expect(photos.asked, ['gallery']);
    expect(kept(), ['old.jpg', 'new1.jpg']);
    await leave(tester);
    expect(kept(), ['old.jpg']);
    expect(await savedReceipt(), 'old.jpg');
  });

  testWidgets('a replaced photo is deleted once that is saved', (tester) async {
    await edit(tester, _withPhoto);
    for (var i = 0; i < 2; i++) {
      await tap(tester, 'Replace photo');
      await tap(tester, 'Take a photo');
    }
    // The first of the two was never saved.
    expect(kept(), ['old.jpg', 'new2.jpg']);
    await tap(tester, 'Save bill');
    expect(kept(), ['new2.jpg']);
    expect(await savedReceipt(), 'new2.jpg');
  });

  testWidgets('a removed photo is deleted once that is saved', (tester) async {
    await edit(tester, _withPhoto);
    await tap(tester, 'Remove photo');
    expect(find.text('Add receipt photo'), findsOneWidget);
    expect(kept(), ['old.jpg']);
    await leave(tester);
    expect(await savedReceipt(), 'old.jpg');

    await tap(tester, 'Nov 2026');
    await tap(tester, 'Remove photo');
    await tap(tester, 'Save bill');
    expect(await savedReceipt(), '');
    expect(kept(), isEmpty);
  });

  testWidgets('turning paid off keeps the photo, out of sight', (tester) async {
    await edit(tester, _withPhoto);
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('View photo'), findsNothing);
    await tap(tester, 'Save bill');
    expect(find.text('Receipt'), findsNothing);
    expect(await savedReceipt(), 'old.jpg');
    expect(kept(), ['old.jpg']);
  });

  testWidgets('when saving fails, the new photo waits for another try', (
    tester,
  ) async {
    await pump(tester, _withPhoto, broken: true);
    await tap(tester, 'Nov 2026');
    await tap(tester, 'Replace photo');
    await tap(tester, 'Take a photo');
    await tap(tester, 'Save bill');
    expect(find.textContaining('could not be saved'), findsOneWidget);
    expect(kept(), ['old.jpg', 'new1.jpg']);
    await leave(tester);
    expect(kept(), ['old.jpg']);
  });

  testWidgets('changing your mind, or no camera, changes nothing', (
    tester,
  ) async {
    await edit(tester, _plain);
    photos.next = null;
    await tap(tester, 'Add receipt photo');
    await tap(tester, 'Take a photo');
    expect(find.text('Add receipt photo'), findsOneWidget);

    photos.fails = true;
    await tap(tester, 'Add receipt photo');
    await tap(tester, 'Take a photo');
    expect(find.textContaining('photo could not be added'), findsOneWidget);

    photos
      ..fails = false
      ..next = '/cache/picked.jpg';
    receipts.full = true;
    await tap(tester, 'Add receipt photo');
    await tap(tester, 'Take a photo');
    expect(find.textContaining('photo could not be added'), findsOneWidget);
    expect(photos.discarded, ['/cache/picked.jpg']);
    expect(kept(), ['old.jpg']);
  });

  testWidgets('a photo that Android held on to can still be used', (
    tester,
  ) async {
    photos.lostPhoto = '/cache/lost.jpg';
    await edit(tester, _plain);
    await tap(tester, 'Add receipt photo');
    await tap(tester, 'Use the photo from before');
    expect(photos.asked, isEmpty);
    expect(photos.discarded, ['/cache/lost.jpg']);
    expect(receipts.photos['new1.jpg'], utf8.encode('/cache/lost.jpg'));

    await tap(tester, 'Replace photo');
    expect(find.text('Use the photo from before'), findsNothing);
  });

  testWidgets('the receipt opens from the list, and zooms', (tester) async {
    await pump(tester, _withPhoto);
    await tap(tester, 'Receipt');
    expect(find.byType(ReceiptScreen), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    final viewer = find.byType(InteractiveViewer);
    double scale() => tester
        .widget<InteractiveViewer>(viewer)
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    for (final expected in [2.5, 1.0]) {
      await tester.tap(viewer);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(viewer);
      await tester.pumpAndSettle();
      expect(scale(), expected);
    }
  });

  testWidgets('a bill without a photo has no receipt button', (tester) async {
    await pump(tester, _plain);
    expect(find.text('Receipt'), findsNothing);
  });

  testWidgets('a photo that is gone or damaged is said plainly', (
    tester,
  ) async {
    receipts.photos.clear();
    await pump(tester, _withPhoto);
    await tap(tester, 'Receipt');
    expect(find.textContaining('no longer on your phone'), findsOneWidget);
    await leave(tester);
    await tap(tester, 'Nov 2026');
    expect(
      find.bySemanticsLabel(RegExp('The photo is missing')),
      findsOneWidget,
    );

    receipts.photos['old.jpg'] = Uint8List.fromList([1, 2, 3]);
    await pump(tester, _withPhoto);
    await tester.ensureVisible(find.text('Receipt'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Receipt'));
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('no longer on your phone'), findsOneWidget);
  });

  testWidgets('the picture of a shared bill leaves the receipt out', (
    tester,
  ) async {
    await pump(tester, _withPhoto);
    await tester.tap(find.byTooltip('Options for Nov 2026'));
    await tester.pumpAndSettle();
    await tap(tester, 'Share');
    expect(find.byType(BillPicture), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BillPicture),
        matching: find.byType(ReceiptPhoto),
      ),
      findsNothing,
    );
  });

  testWidgets('deleting the bill deletes its photo', (tester) async {
    await pump(tester, _withPhoto);
    await tester.tap(find.byTooltip('Options for Nov 2026'));
    await tester.pumpAndSettle();
    await tap(tester, 'Delete');
    await tap(tester, 'Delete');
    expect(await savedBills(), isEmpty);
    expect(kept(), isEmpty);
  });

  for (final brightness in Brightness.values) {
    testWidgets('everything is readable in ${brightness.name} mode', (
      tester,
    ) async {
      // Tall enough that no field is cut off at the edge.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      photos.lostPhoto = '/cache/lost.jpg';
      receipts.photos.clear();
      await pump(tester, _withPhoto, brightness: brightness);
      await check();
      await tap(tester, 'Receipt');
      await check();
      await leave(tester);
      await tap(tester, 'Nov 2026');
      await tester.ensureVisible(find.text('Remove photo'));
      await tester.pumpAndSettle();
      await check();
      await tap(tester, 'Replace photo');
      await check();
      semantics.dispose();
    });
  }

  testWidgets('everything fits a narrow screen with large text', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    photos.lostPhoto = '/cache/lost.jpg';
    receipts.photos.clear();
    await pump(tester, _withPhoto);
    await tester.scrollUntilVisible(find.text('Receipt'), 100);
    await tap(tester, 'Receipt');
    expect(find.byType(ReceiptScreen), findsOneWidget);
    await leave(tester);
    await tap(tester, 'Nov 2026');
    expect(find.byType(BillForm), findsOneWidget);
    await tap(tester, 'Remove photo');
    await tap(tester, 'Add receipt photo');
    await tap(tester, 'Choose from gallery');
    await tap(tester, 'View photo');
    expect(find.byType(ReceiptScreen), findsOneWidget);
  });
}
