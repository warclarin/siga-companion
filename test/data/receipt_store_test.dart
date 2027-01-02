import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/receipt_store.dart';
import 'package:siga_companion/providers.dart';

import '../helpers.dart' hide home;
import '../helpers.dart' as helpers show home;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory home;
  late ReceiptStore store;
  final photo = Uint8List.fromList([1, 2, 3]);

  setUp(() {
    home = Directory.systemTemp.createTempSync('receipts_test');
    store = ReceiptStore(home: () async => home);
  });
  tearDown(() => home.deleteSync(recursive: true));

  List<String> files() => [
    for (final file in home.listSync(recursive: true).whereType<File>())
      file.uri.pathSegments.last,
  ]..sort();

  test('a photo is copied under a name of its own', () async {
    final picked = File('${home.path}/IMG 1.png')..writeAsBytesSync(photo);
    final first = await store.add(picked.path);
    final second = await store.add(picked.path);
    picked.deleteSync();
    expect(first, isNot(second));
    expect(isReceiptName(first), isTrue);
    expect(await store.read(first), photo);
    expect(await store.readAll({first, 'gone.jpg'}), {first: photo});
    expect(files(), [first, second]..sort());
  });

  test('a photo that is gone is no error', () async {
    expect(await store.read('gone.jpg'), isNull);
    await store.delete('gone.jpg');
  });

  test('a name never leads out of the folder', () async {
    final secret = File('${home.path}/secret.jpg')..writeAsBytesSync(photo);
    for (final name in ['../secret.jpg', r'..\secret.jpg', secret.path, '']) {
      expect(await store.read(name), isNull, reason: name);
      await store.delete(name);
    }
    expect(secret.existsSync(), isTrue);
  });

  group('in the app', () {
    late String a;
    late String b;
    late String unused;
    late ProviderContainer app;

    Future<void> start({String? rawBills}) async {
      SharedPreferences.setMockInitialValues({'saved_bills': ?rawBills});
      a = await store.write(photo);
      b = await store.write(photo);
      unused = await store.write(photo);
      if (rawBills == null) {
        await AccountsStore().save(const [helpers.home]);
        await BillsStore().save([
          bill('a', period: DateTime(2026, 11), paid: true, receipt: a),
          bill('b', period: DateTime(2026, 12), paid: true, receipt: b),
        ]);
      }
      app = ProviderContainer(
        retry: (_, _) => null,
        overrides: [receiptStoreProvider.overrideWithValue(store)],
      );
      addTearDown(app.dispose);
    }

    test('deleting a bill deletes its photo and no other', () async {
      await start();
      await app.read(billsProvider.notifier).remove('a');
      expect(files(), [b, unused]..sort());
    });

    test('deleting an account deletes its photos', () async {
      await start();
      await app.read(accountsProvider.notifier).remove('home');
      expect(files(), [unused]);
    });

    test('marking as unpaid keeps the photo', () async {
      await start();
      await app.read(billsProvider.notifier).setPaid('a', false);
      expect(files(), contains(a));
      expect(
        (await BillsStore().load()).singleWhere((b) => b.id == 'a').receipt,
        a,
      );
    });

    test('starting the app deletes photos that no bill has', () async {
      await start();
      await deleteUnusedReceipts(app);
      expect(files(), [a, b]..sort());
    });

    test('but none while the bills cannot be read', () async {
      await start(rawBills: 'damaged');
      await deleteUnusedReceipts(app);
      expect(files(), [a, b, unused]..sort());
    });
  });
}
