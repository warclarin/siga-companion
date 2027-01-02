import 'dart:convert';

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
    final text = jsonEncode(json()..['version'] = 2);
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

  test('refuses an amount that is too large to be a number', () {
    final text = backup.encode().replaceFirst('2184.35', '1e999');
    expect(() => Backup.decode(text), throwsFormatException);
  });
}
