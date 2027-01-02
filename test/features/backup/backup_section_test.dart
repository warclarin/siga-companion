import 'dart:io';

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
  FakeReceipts? receipts,
  BackupStatus status = const BackupStatus(),
}) => pumpApp(
  tester,
  accounts: accounts,
  bills: bills ?? [_old],
  rawBills: rawBills,
  receipts: receipts,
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

    files.text = _backup.replaceFirst('"version": 2', '"version": 9');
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

  group('receipts', () {
    final photo = Uint8List.fromList([1, 2, 3]);
    final paid = bill(
      'old',
      period: DateTime(2026, 11),
      paid: true,
      receipt: 'old.jpg',
    );
    final withPhoto = Backup(
      accounts: const [_rental],
      bills: [
        bill(
          '11',
          accountId: 'rental',
          period: DateTime(2026, 11),
          paid: true,
          // The same name as the photo on the phone.
          receipt: 'old.jpg',
        ),
        bill('12', accountId: 'rental', period: DateTime(2026, 12)),
      ],
      savedAt: testNow,
      photos: {'old.jpg': photo},
    ).encode();
    late FakeReceipts receipts;
    setUp(() => receipts = FakeReceipts({'old.jpg': Uint8List(1)}));

    Future<void> restore(WidgetTester tester) async {
      await _tap(tester, 'Restore a backup');
      await _tap(tester, 'Restore');
    }

    testWidgets('are saved with the bills', (tester) async {
      final files = FakeFiles();
      await _pump(tester, files, bills: [paid], receipts: receipts);
      await _tap(tester, 'Save a backup');
      expect(Backup.decode(files.text!).photos, {'old.jpg': Uint8List(1)});
    });

    testWidgets('too many for one file is said plainly', (tester) async {
      final files = FakeFiles()..tooLarge = true;
      await _pump(tester, files, bills: [paid], receipts: receipts);
      await _tap(tester, 'Save a backup');
      expect(find.textContaining('too many photos'), findsOneWidget);
    });

    testWidgets('come back under a new name, and the old ones go', (
      tester,
    ) async {
      await _pump(
        tester,
        FakeFiles(withPhoto),
        bills: [paid],
        receipts: receipts,
      );
      await restore(tester);
      expect(find.text('Backup restored'), findsOneWidget);
      final name = (await savedBills()).first.receipt;
      expect(name, isNot('old.jpg'));
      expect(receipts.photos, {name: photo});
    });

    testWidgets('the photo of a paper bill comes back too', (tester) async {
      final file = Backup(
        accounts: const [_rental],
        bills: [
          bill(
            '12',
            accountId: 'rental',
            period: DateTime(2026, 12),
            photo: 'paper.jpg',
          ),
        ],
        savedAt: testNow,
        photos: {'paper.jpg': photo},
      ).encode();
      await _pump(tester, FakeFiles(file), bills: [paid], receipts: receipts);
      await restore(tester);
      expect(receipts.photos, {(await savedBills()).single.photo: photo});
    });

    testWidgets('a full phone keeps everything as it was', (tester) async {
      await _pump(
        tester,
        FakeFiles(withPhoto),
        bills: [paid],
        receipts: receipts..full = true,
      );
      await restore(tester);
      expect(find.text('The backup could not be restored.'), findsOneWidget);
      expect(await _savedIds(), ['home', 'old']);
      expect(receipts.photos.keys, ['old.jpg']);
    });

    testWidgets('failing halfway brings back the old bills with their photos', (
      tester,
    ) async {
      await _pump(
        tester,
        FakeFiles(withPhoto),
        bills: [paid],
        receipts: receipts,
        full: true,
      );
      await restore(tester);
      expect(await _savedIds(), ['home', 'old']);
      expect((await savedBills()).single.receipt, 'old.jpg');
      expect(receipts.photos, {'old.jpg': Uint8List(1)});
    });
  });

  group('the phone', () {
    const channel = MethodChannel('com.warren.sigacompanion/files');
    late Directory cache;
    late BackupFiles files;
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      cache = Directory.systemTemp.createTempSync('backup_test');
      files = BackupFiles(cache: () async => cache);
    });
    tearDown(() => cache.deleteSync(recursive: true));

    void answer(Object? Function(MethodCall call) answer) =>
        TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async => answer(call));

    test('is asked in the way MainActivity.kt expects', () async {
      final calls = <MethodCall>[];
      String? text;
      answer((call) {
        calls.add(call);
        if (call.method == 'save') {
          text = File((call.arguments as Map)['path'] as String)
              .readAsStringSync();
        }
        return null; // The user went back.
      });
      expect(await files.save('a.json', '{"note": "Ñ ₱"}'), isFalse);
      expect(await files.open(), isNull);
      expect([for (final c in calls) c.method], ['save', 'open']);
      expect((calls.first.arguments as Map).keys, ['name', 'path']);
      expect(text, '{"note": "Ñ ₱"}');
      expect(cache.listSync(), isEmpty);
    });

    test('leaves no copy behind after opening, whatever the file is', () async {
      for (final (bytes, text) in [
        ([0xC3, 0x91], 'Ñ'),
        ([0xFF, 0xD8], '\uFFFD\uFFFD'),
      ]) {
        final copy = File('${cache.path}/opened')..writeAsBytesSync(bytes);
        answer((_) => copy.path);
        expect(await files.open(), text);
        expect(cache.listSync(), isEmpty);
      }
    });

    test('has the same limit in Kotlin as in Dart', () {
      final kotlin = File(
        'android/app/src/main/kotlin/com/warren/sigacompanion/MainActivity.kt',
      ).readAsStringSync();
      expect(maxBackupBytes, 100 * 1024 * 1024);
      expect(kotlin, contains('MAX_BYTES = 100 * 1024 * 1024'));
    });
  });
}
