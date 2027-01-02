import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/backup.dart';
import 'package:siga_companion/data/models/saved_account.dart';

import '../helpers.dart';

void main() {
  const rental = SavedAccount(id: 'rental', nickname: 'Rental', readingDay: 31);
  final backup = Backup(
    accounts: const [home, rental],
    bills: [
      bill(
        'a',
        period: DateTime(2026, 12),
        amount: 2184.35,
        dueDate: DateTime(2027, 1, 4),
        kwh: 171.5,
        note: 'Ñ “quoted” ₱\nsecond line',
      ),
      bill(
        'b',
        accountId: 'rental',
        period: DateTime(2026, 12),
        paid: true,
        paidDate: DateTime(2026, 12, 20),
      ),
    ],
    savedAt: testNow,
  );

  test('everything comes back as it was', () {
    final back = Backup.decode(backup.encode());
    expect(
      [for (final a in back.accounts) a.toJson()],
      [for (final a in backup.accounts) a.toJson()],
    );
    expect(
      [for (final b in back.bills) b.toJson()],
      [for (final b in backup.bills) b.toJson()],
    );
    expect(back.savedAt, testNow);
  });

  test('bills of a deleted account are not saved', () {
    final text = Backup(
      accounts: const [home],
      bills: backup.bills,
      savedAt: testNow,
    ).encode();
    expect(Backup.decode(text).bills.single.id, 'a');
  });

  test('a mark in front of the text is no problem', () {
    expect(Backup.decode('\uFEFF${backup.encode()}').bills, hasLength(2));
  });

  Map<String, dynamic> json() =>
      jsonDecode(backup.encode()) as Map<String, dynamic>;

  test('a newer version is told apart from damage', () {
    final text = jsonEncode(json()..['version'] = 3);
    expect(() => Backup.decode(text), throwsA(isA<NewerBackupException>()));
  });

  final damage = <String, void Function(Map<String, dynamic>)>{
    'another app': (j) => j['app'] = 'other',
    'no bills': (j) => j.remove('bills'),
    'a bad date': (j) => j['savedAt'] = 'yesterday',
    'an account that is no account': (j) => j['accounts'][0] = 'Home',
    'an account without an id': (j) => j['accounts'][0].remove('id'),
    'an account without a name': (j) => j['accounts'][0]['nickname'] = ' ',
    'the same account twice': (j) => j['accounts'].add(j['accounts'][0]),
    'the same account number twice': (j) =>
        j['accounts'][1]['accountNumber'] = home.accountNumber,
    'a bill without an amount': (j) => j['bills'][0].remove('amount'),
    'a negative amount': (j) => j['bills'][0]['amount'] = -1,
    'text for a kWh': (j) => j['bills'][0]['kwh'] = 'many',
    'a bill without its account': (j) => j['bills'][0]['accountId'] = 'gone',
    'two bills for a month': (j) =>
        j['bills'].add({...j['bills'][0] as Map<String, dynamic>, 'id': 'c'}),
  };
  for (final MapEntry(key: name, value: change) in damage.entries) {
    test('refuses $name', () {
      final changed = json();
      change(changed);
      expect(() => Backup.decode(jsonEncode(changed)), throwsFormatException);
    });
  }

  for (final text in ['', 'hello', '[]', 'null', '{"app": "siga_companion"']) {
    test('refuses "$text"', () {
      expect(() => Backup.decode(text), throwsFormatException);
    });
  }

  group('photos', () {
    final photo = Uint8List.fromList([for (var i = 0; i < 256; i++) i]);
    final withPhotos = Backup(
      accounts: backup.accounts,
      bills: [
        backup.bills.first.withReceipt('a1.jpg'),
        backup.bills.last.withReceipt('b2.jpg'),
      ],
      savedAt: testNow,
      photos: {'a1.jpg': photo, 'b2.jpg': Uint8List(3), 'unused.jpg': photo},
    );
    Map<String, dynamic> photoJson() =>
        jsonDecode(withPhotos.encode()) as Map<String, dynamic>;
    Backup decode(Map<String, dynamic> json) => Backup.decode(jsonEncode(json));
    List<String> receipts(Backup backup) => [
      for (final bill in backup.bills) bill.receipt,
    ];

    test('come back with their bills, and text stays as it was', () {
      final back = Backup.decode(withPhotos.encode());
      expect(back.photos, {'a1.jpg': photo, 'b2.jpg': Uint8List(3)});
      expect(
        [for (final b in back.bills) b.toJson()],
        [for (final b in withPhotos.bills) b.toJson()],
      );
      expect(photoJson()['photos'], hasLength(2));
    });

    test('a large backup has no characters that take double the memory', () {
      expect(withPhotos.encode().codeUnits.every((unit) => unit < 128), isTrue);
    });

    test('a file from version 1 still opens, without any', () {
      final old = json()
        ..['version'] = 1
        ..remove('photos');
      for (final bill in old['bills'] as List) {
        (bill as Map).remove('receipt');
      }
      final back = decode(old);
      expect(back.bills, hasLength(2));
      expect(back.photos, isEmpty);
      // It cannot bring a photo it does not have.
      old['bills'][0]['receipt'] = 'a1.jpg';
      expect(receipts(decode(old)), ['', '']);
    });

    test('a bill loses a photo that is not in the file, and nothing else', () {
      for (final name in ['gone.jpg', '../a1.jpg', '/data/a1.jpg', 'a1.jpg ']) {
        final changed = photoJson();
        changed['bills'][0]['receipt'] = name;
        final back = decode(changed);
        expect(receipts(back), ['', 'b2.jpg'], reason: name);
        expect(back.bills.first.amount, 2184.35);
        expect(back.photos.keys, ['b2.jpg']);
      }
    });

    test('the photo of the paper bill comes back too', () {
      final back = Backup.decode(
        Backup(
          accounts: backup.accounts,
          bills: [
            backup.bills.first.withReceipt('a1.jpg').withPhoto('b2.jpg'),
            backup.bills.last,
          ],
          savedAt: testNow,
          photos: {'a1.jpg': photo, 'b2.jpg': Uint8List(3)},
        ).encode(),
      );
      expect(back.photos.keys, ['a1.jpg', 'b2.jpg']);
      expect(
        (back.bills.first.photo, back.bills.first.receipt),
        ('b2.jpg', 'a1.jpg'),
      );
      // Nor can a bill and its receipt be the same file.
      final changed = photoJson();
      changed['bills'][0]['photo'] = 'a1.jpg';
      expect(receipts(decode(changed)).first, '');
    });

    test('two bills never share a photo', () {
      final changed = photoJson();
      changed['bills'][1]['receipt'] = 'a1.jpg';
      expect(receipts(decode(changed)), ['a1.jpg', '']);
    });

    for (final name in [
      '../a1.jpg', r'..\a1.jpg', '/a1.jpg', 'a/b.jpg', r'C:\a.jpg', '..', //
      '.jpg', '', 'a1', 'a1.jpg/..', 'a1.jpg\n', 'a1.xml', 'a\u0000.jpg',
    ]) {
      test('refuses the name ${jsonEncode(name)}', () {
        final changed = photoJson();
        (changed['photos'] as Map)[name] = 'AAAA';
        expect(() => decode(changed), throwsFormatException);
      });
    }

    test('refuses photos that are damaged', () {
      for (final photos in [
        null,
        'a photo',
        ['AAAA'],
        {'a1.jpg': 'not base64!'},
        {'a1.jpg': 7},
      ]) {
        final changed = photoJson()..['photos'] = photos;
        expect(() => decode(changed), throwsFormatException, reason: '$photos');
      }
    });
  });

  test('refuses an amount that is too large to be a number', () {
    final text = backup.encode().replaceFirst('2184.35', '1e999');
    expect(() => Backup.decode(text), throwsFormatException);
  });
}
