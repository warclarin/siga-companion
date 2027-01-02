import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/backup.dart';
import 'package:siga_companion/data/backup_status.dart';
import 'package:siga_companion/data/backup_status_store.dart';
import 'package:siga_companion/data/reminders.dart';
import 'package:siga_companion/features/accounts/home_screen.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';
import 'fake_files.dart';

const _none = 'Your bills have no backup';
const _old = 'Your last backup is 3 months old';

final _bills = [
  for (final month in [10, 11, 12])
    bill('$month', period: DateTime(2026, month), paid: true),
];

Future<void> _pump(
  WidgetTester tester, {
  FakeFiles? files,
  int bills = 3,
  BackupStatus status = const BackupStatus(),
  ReminderSettings reminders = const ReminderSettings(answered: true),
  DateTime Function()? clock,
  Brightness brightness = Brightness.light,
}) => pumpApp(
  tester,
  accounts: const [home],
  bills: _bills.sublist(3 - bills),
  screen: const HomeScreen(),
  backup: status,
  reminders: reminders,
  clock: clock,
  brightness: brightness,
  overrides: [backupFilesProvider.overrideWithValue(files ?? FakeFiles())],
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows from 3 bills on', (tester) async {
    await _pump(tester, bills: 2);
    expect(find.text('Save a backup'), findsNothing);
    await _pump(tester);
    expect(find.text(_none), findsOneWidget);
  });

  testWidgets('shows once the last backup is 90 days old', (tester) async {
    // 89 and 90 days before Dec 25.
    await _pump(
      tester,
      status: BackupStatus(lastBackup: DateTime(2026, 9, 27)),
    );
    expect(find.text('Save a backup'), findsNothing);
    await _pump(
      tester,
      status: BackupStatus(lastBackup: DateTime(2026, 9, 26)),
    );
    expect(find.text(_old), findsOneWidget);
  });

  testWidgets('a backup from here has the receipts too', (tester) async {
    final files = FakeFiles();
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [..._bills.take(2), _bills.last.withReceipt('a1.jpg')],
      receipts: FakeReceipts({'a1.jpg': Uint8List(3)}),
      overrides: [backupFilesProvider.overrideWithValue(files)],
    );
    await _tap(tester, 'Save a backup');
    expect(Backup.decode(files.text!).photos, {'a1.jpg': Uint8List(3)});
  });

  testWidgets('saves a backup and goes away', (tester) async {
    final files = FakeFiles();
    await _pump(tester, files: files);
    await _tap(tester, 'Save a backup');
    expect(files.name, 'siga-companion-2026-12-25.json');
    expect(Backup.decode(files.text!).bills, hasLength(3));
    expect(find.text('Backup saved'), findsOneWidget);
    expect(find.text(_none), findsNothing);
    expect((await BackupStatusStore().load()).lastBackup, testNow);
  });

  testWidgets('stays when nothing was saved', (tester) async {
    final files = FakeFiles()..cancelled = true;
    await _pump(tester, files: files);
    await _tap(tester, 'Save a backup');
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text(_none), findsOneWidget);

    files
      ..cancelled = false
      ..fails = true;
    await _tap(tester, 'Save a backup');
    expect(find.textContaining('could not be saved'), findsOneWidget);
    expect(find.text(_none), findsOneWidget);
    expect((await BackupStatusStore().load()).lastBackup, isNull);
  });

  testWidgets('Not now hides it for 30 days', (tester) async {
    await _pump(tester);
    await _tap(tester, 'Not now');
    expect(find.text(_none), findsNothing);
    final status = await BackupStatusStore().load();
    expect(status.hiddenOn, DateTime(2026, 12, 25));
    expect(status.lastBackup, isNull);

    // Late in January, so that no bill is missing yet.
    for (final (hiddenOn, shown) in [
      (DateTime(2026, 12, 23), findsNothing),
      (DateTime(2026, 12, 22), findsOneWidget),
    ]) {
      await _pump(
        tester,
        status: BackupStatus(hiddenOn: hiddenOn),
        clock: () => DateTime(2027, 1, 21, 9),
      );
      expect(find.text(_none), shown);
    }
  });

  testWidgets('comes after the offer and the missing bill', (tester) async {
    await _pump(tester, reminders: const ReminderSettings());
    expect(find.text('Get reminded about your bills'), findsOneWidget);
    expect(find.text(_none), findsNothing);
    await _tap(tester, 'Not now');
    expect(find.text('Get reminded about your bills'), findsNothing);
    expect(find.text(_none), findsOneWidget);

    await _pump(tester, clock: () => DateTime(2027, 1, 25, 9));
    expect(find.text('No Jan bill yet for Home'), findsOneWidget);
    expect(find.text(_none), findsNothing);
    await _tap(tester, 'Hide');
    expect(find.text(_none), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('readable in ${brightness.name} mode', (tester) async {
      await _pump(tester, brightness: brightness);
      expect(find.text(_none), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });

    testWidgets('fits 320 px at 2x text in ${brightness.name} mode', (
      tester,
    ) async {
      useNarrowLargeText(tester);
      await _pump(
        tester,
        brightness: brightness,
        status: BackupStatus(lastBackup: DateTime(2026, 9, 26)),
      );
      expect(find.text(_old), findsOneWidget);
      await _tap(tester, 'Not now');
      expect(find.text(_old), findsNothing);
    });
  }
}
