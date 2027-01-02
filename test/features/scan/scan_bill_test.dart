import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/features/bills/bill_form.dart';
import 'package:siga_companion/features/scan/bill_parser.dart';
import 'package:siga_companion/features/scan/bill_reader.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';
import '../bills/saved_bills.dart';
import 'layout.dart';

/// Reads whatever the test wrote on the bill. Waits for [gate], if there is one.
class _FakeReader implements BillReader {
  String bill = '';
  bool fails = false;
  Completer<void>? gate;

  @override
  Future<List<ScannedLine>> read(String path) async {
    await gate?.future;
    if (fails) throw Exception('No reader here.');
    return layout(bill);
  }
}

// Both bills are invented.
const _whole = '''
BILL MONTH          November 2026
KWH USED            171
DUE DATE            01/04/2027
TOTAL AMOUNT DUE    2,310.80''';
const _other = '''
DUE DATE            01/05/2027
TOTAL AMOUNT DUE    99.50''';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  late FakePhotos photos;
  late _FakeReader reader;
  setUp(() {
    photos = FakePhotos('/cache/bill.jpg');
    reader = _FakeReader()..bill = _whole;
  });

  Future<void> pump(
    WidgetTester tester, {
    Bill? edit,
    Brightness brightness = Brightness.light,
  }) => pumpApp(
    tester,
    screen: BillForm(accountId: 'home', bill: edit),
    brightness: brightness,
    overrides: [
      photoPickerProvider.overrideWithValue(photos),
      billReaderProvider.overrideWithValue(reader),
    ],
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> scan(WidgetTester tester) async {
    await tap(tester, find.text('Scan bill'));
    await tap(tester, find.text('Take a photo'));
  }

  String text(WidgetTester tester, String label) =>
      tester.widget<TextFormField>(_field(label)).controller!.text;

  testWidgets('fills in what was read, and saves it only when asked', (
    tester,
  ) async {
    await pump(tester);
    await scan(tester);
    expect(
      find.text(
        'Check these against your bill: month, amount, due date, kWh used.',
      ),
      findsOneWidget,
    );
    expect(text(tester, 'Amount'), '2310.80');
    expect(text(tester, 'kWh used'), '171');
    expect(find.text('Nov 2026'), findsOneWidget);
    expect(find.text('Jan 4, 2027'), findsOneWidget);
    expect(photos.discarded, ['/cache/bill.jpg']);
    expect(await savedBills(), isEmpty);

    await tester.tap(find.text('Save bill'));
    await tester.pumpAndSettle();
    final saved = (await savedBills()).single;
    expect(
      saved.toJson(),
      bill(
        saved.id,
        period: DateTime(2026, 11),
        amount: 2310.8,
        dueDate: DateTime(2027, 1, 4),
        kwh: 171,
      ).toJson(),
    );
  });

  testWidgets('names only what it filled in', (tester) async {
    reader.bill = _other;
    await pump(tester);
    await scan(tester);
    expect(
      find.text('Check these against your bill: amount, due date.'),
      findsOneWidget,
    );
    expect(text(tester, 'kWh used'), '');
    expect(find.text('Dec 2026'), findsOneWidget);
  });

  testWidgets('never replaces what the user typed or picked', (tester) async {
    await pump(tester);
    await tester.enterText(_field('Amount'), '2000');
    await tap(tester, find.widgetWithText(InkWell, 'Month'));
    await tap(tester, find.widgetWithText(TextButton, 'Dec'));
    await scan(tester);
    expect(
      find.text('Check these against your bill: due date, kWh used.'),
      findsOneWidget,
    );
    expect(text(tester, 'Amount'), '2000');
    expect(find.text('Dec 2026'), findsOneWidget);

    await tester.enterText(_field('kWh used'), '180');
    reader.bill = 'KWH USED   171';
    await scan(tester);
    expect(find.textContaining('already filled in'), findsOneWidget);
    expect(text(tester, 'kWh used'), '180');
  });

  testWidgets('what is typed while the photo is read stays too', (
    tester,
  ) async {
    final gate = reader.gate = Completer();
    await pump(tester);
    await scan(tester);
    expect(find.text('Reading the bill…'), findsOneWidget);
    // Not before it is clear what the bill will be.
    final save = find.widgetWithText(FilledButton, 'Save bill');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(_field('Amount'), '5');
    gate.complete();
    await tester.pumpAndSettle();
    expect(text(tester, 'Amount'), '5');
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });

  testWidgets('a second photo replaces what the first one filled in', (
    tester,
  ) async {
    await pump(tester);
    await scan(tester);
    reader.bill = _other;
    await scan(tester);
    expect(text(tester, 'Amount'), '99.50');
    expect(find.text('Jan 5, 2027'), findsOneWidget);
    // Still from the first photo, so still to be checked.
    expect(
      find.text(
        'Check these against your bill: month, amount, due date, kWh used.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('says so when nothing could be read', (tester) async {
    reader.bill = 'A photo of a cat';
    await pump(tester);
    await scan(tester);
    expect(find.textContaining('Nothing could be read'), findsOneWidget);
    expect(text(tester, 'Amount'), '');
    expect(photos.discarded, hasLength(1));

    reader.fails = true;
    await scan(tester);
    expect(find.textContaining('The photo could not be read.'), findsOneWidget);
    expect(photos.discarded, hasLength(2));
  });

  testWidgets('changing your mind leaves the form as it was', (tester) async {
    photos.next = null;
    await pump(tester);
    await scan(tester);
    expect(find.text('Scan bill'), findsOneWidget);
    expect(find.textContaining('Check these'), findsNothing);
    expect(photos.discarded, isEmpty);
  });

  testWidgets('leaving while the photo is read deletes it all the same', (
    tester,
  ) async {
    final gate = reader.gate = Completer();
    await pump(tester);
    await scan(tester);
    await tester.pumpWidget(const SizedBox());
    gate.complete();
    await tester.pumpAndSettle();
    expect(photos.discarded, ['/cache/bill.jpg']);
  });

  testWidgets('only a new bill can be scanned', (tester) async {
    await pump(tester, edit: bill('a', period: DateTime(2026, 12)));
    expect(find.text('Scan bill'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the note is readable in ${brightness.name} mode', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, brightness: brightness);
      await scan(tester);
      // Something half out of view counts as too small.
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 500),
      );
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });
  }

  testWidgets('fits a narrow screen with large text', (tester) async {
    useNarrowLargeText(tester);
    await pump(tester);
    await scan(tester);
    expect(find.textContaining('Check these'), findsOneWidget);
  });
}
