import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/backup.dart';
import 'package:siga_companion/data/backup_status.dart';
import 'package:siga_companion/data/backup_status_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/features/backup/backup_files.dart';
import 'package:siga_companion/features/settings/settings_screen.dart';
import 'package:siga_companion/providers.dart';

import '../../helpers.dart';
import '../bills/saved_bills.dart';
import 'fake_files.dart';

class _FullAccountsStore extends AccountsStore {
  @override
  Future<void> save(List<SavedAccount> accounts) async =>
      throw StateError('full');
}

const _rental = SavedAccount(id: 'rental', nickname: 'Rental');
final _old = bill('old', period: DateTime(2026, 11), amount: 50);
final _backup = Backup(
  accounts: const [_rental],
  bills: [
    for (final month in [11, 12])
      bill('$month', accountId: 'rental', period: DateTime(2026, month)),
  ],
  savedAt: DateTime(2026, 12, 20),
).encode();

Future<void> _pump(
  WidgetTester tester,
  FakeFiles files, {
  List<SavedAccount> accounts = const [home],
  List<Bill>? bills,
  String? rawBills,
  bool full = false,
  BackupStatus status = const BackupStatus(),
}) => pumpApp(
  tester,
  accounts: accounts,
  bills: bills ?? [_old],
  rawBills: rawBills,
  screen: const SettingsScreen(),
  backup: status,
  overrides: [
    backupFilesProvider.overrideWithValue(files),
    if (full) accountsStoreProvider.overrideWithValue(_FullAccountsStore()),
  ],
);

Future<void> _tap(WidgetTester tester, String text) async {
  if (find.byType(AlertDialog).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.text(text),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<List<String>> _savedIds() async => [
  for (final a in await AccountsStore().load()) a.id,
  for (final b in await savedBills()) b.id,
];

void main() {
  testWidgets('saves every account and bill under the date', (tester) async {
    final files = FakeFiles();
    await _pump(tester, files);
    await _tap(tester, 'Save a backup');
    expect(files.name, 'siga-companion-2026-12-25.json');
    final saved = Backup.decode(files.text!);
    expect(saved.accounts.single.id, 'home');
    expect(saved.bills.single.toJson(), _old.toJson());
    expect(find.text('Backup saved'), findsOneWidget);
  });

  testWidgets('says nothing was saved unless it was', (tester) async {
    final files = FakeFiles()..cancelled = true;
    await _pump(tester, files);
    await _tap(tester, 'Save a backup');
    expect(find.byType(SnackBar), findsNothing);

    files
      ..cancelled = false
      ..fails = true;
    await _tap(tester, 'Save a backup');
    expect(find.textContaining('could not be saved'), findsOneWidget);
    expect(find.text('Backup saved'), findsNothing);
  });

  testWidgets('does not save an empty or unreadable list', (tester) async {
    final files = FakeFiles();
    await _pump(tester, files, accounts: const [], bills: const []);
    await _tap(tester, 'Save a backup');
    expect(find.text('There is nothing to back up yet.'), findsOneWidget);

    await _pump(tester, files, rawBills: 'damaged');
    await _tap(tester, 'Save a backup');
    expect(find.textContaining('no backup was saved'), findsOneWidget);
    expect(files.text, isNull);
  });

  group('the last backup', () {
    const none = 'No backup saved yet';

    testWidgets('is the day one was saved', (tester) async {
      final files = FakeFiles()..cancelled = true;
      await _pump(tester, files);
      await _tap(tester, 'Save a backup');
      expect(find.text(none), findsOneWidget);

      files
        ..cancelled = false
        ..fails = true;
      await _tap(tester, 'Save a backup');
      expect(find.text(none), findsOneWidget);
      expect((await BackupStatusStore().load()).lastBackup, isNull);

      files.fails = false;
      await _tap(tester, 'Save a backup');
      expect(find.text('Last backup: Dec 25, 2026'), findsOneWidget);
      expect(find.text(none), findsNothing);
      expect((await BackupStatusStore().load()).lastBackup, testNow);
    });

    testWidgets('can be the one that was restored', (tester) async {
      await _pump(tester, FakeFiles(_backup));
      await _tap(tester, 'Restore a backup');
      await _tap(tester, 'Cancel');
      expect(find.text(none), findsOneWidget);

      await _tap(tester, 'Restore a backup');
      await _tap(tester, 'Restore');
      expect(find.text('Last backup: Dec 20, 2026'), findsOneWidget);
    });

    testWidgets('stays the later one when an older one is restored', (
      tester,
    ) async {
      await _pump(
        tester,
        FakeFiles(_backup),
        status: BackupStatus(lastBackup: DateTime(2026, 12, 22)),
      );
      await _tap(tester, 'Restore a backup');
      await _tap(tester, 'Restore');
      expect(find.text('Last backup: Dec 22, 2026'), findsOneWidget);
    });

    testWidgets('does not count a restore that failed', (tester) async {
      await _pump(tester, FakeFiles(_backup), full: true);
      await _tap(tester, 'Restore a backup');
      await _tap(tester, 'Restore');
      expect(find.text(none), findsOneWidget);
    });
  });

  testWidgets('restoring says what it replaces, and can be cancelled', (
    tester,
  ) async {
    await _pump(tester, FakeFiles(_backup));
    await _tap(tester, 'Restore a backup');
    expect(
      find.text(
        'It was saved on Dec 20, 2026 and has 1 account and 2 bills. It '
        'replaces everything in the app now: 1 account and 1 bill. This '
        'cannot be undone.',
      ),
      findsOneWidget,
    );
    await _tap(tester, 'Cancel');
    expect(await _savedIds(), ['home', 'old']);

    await _tap(tester, 'Restore a backup');
    await _tap(tester, 'Restore');
    expect(find.text('Backup restored'), findsOneWidget);
    expect(await _savedIds(), ['rental', '11', '12']);
  });

  testWidgets('a restored backup shows at once on Home', (tester) async {
    await pumpApp(
      tester,
      accounts: const [home],
      bills: [_old],
      overrides: [backupFilesProvider.overrideWithValue(FakeFiles(_backup))],
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Restore a backup');
    await _tap(tester, 'Restore');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Rental'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('₱200.00'), findsWidgets);
  });

  testWidgets('an empty app has nothing to lose', (tester) async {
    await _pump(
      tester,
      FakeFiles(_backup),
      accounts: const [],
      bills: const [],
    );
    await _tap(tester, 'Restore a backup');
    expect(find.textContaining('replaces'), findsNothing);
    await _tap(tester, 'Restore');
    expect(await _savedIds(), ['rental', '11', '12']);
  });

  testWidgets('a backup can replace damaged bills', (tester) async {
    await _pump(tester, FakeFiles(_backup), rawBills: 'damaged');
    await _tap(tester, 'Restore a backup');
    expect(find.textContaining('could not be read'), findsOneWidget);
    await _tap(tester, 'Restore');
    expect(find.text('Backup restored'), findsOneWidget);
    expect(await _savedIds(), ['rental', '11', '12']);
  });

  testWidgets('a wrong, newer or unreadable file changes nothing', (
    tester,
  ) async {
    final files = FakeFiles('a photo');
    await _pump(tester, files);
    await _tap(tester, 'Restore a backup');
    expect(find.textContaining('not a backup'), findsOneWidget);

    files.text = _backup.replaceFirst('"version": 1', '"version": 9');
    await _tap(tester, 'Restore a backup');
    expect(find.textContaining('newer version'), findsOneWidget);

    files.fails = true;
    await _tap(tester, 'Restore a backup');
    expect(find.textContaining('could not be opened'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(await _savedIds(), ['home', 'old']);
  });

  testWidgets('when it fails halfway, the old bills are put back', (
    tester,
  ) async {
    await _pump(tester, FakeFiles(_backup), full: true);
    await _tap(tester, 'Restore a backup');
    await _tap(tester, 'Restore');
    expect(find.text('The backup could not be restored.'), findsOneWidget);
    expect(await _savedIds(), ['home', 'old']);
  });

  testWidgets('the phone is asked in the way MainActivity.kt expects', (
    tester,
  ) async {
    const channel = MethodChannel('com.warren.sigacompanion/files');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return null; // The user went back.
    });
    expect(await const BackupFiles().save('a.json', '{}'), isFalse);
    expect(await const BackupFiles().open(), isNull);
    expect([for (final c in calls) c.method], ['save', 'open']);
    expect(calls.first.arguments, {'name': 'a.json', 'text': '{}'});
  });
}
