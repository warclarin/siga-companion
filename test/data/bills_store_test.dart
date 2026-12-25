import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/data/accounts_store.dart';
import 'package:siga_companion/data/bills_store.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';

Future<Map<String, dynamic>> _stored(String key) async {
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final bill = Bill(
    id: 'b1',
    accountId: 'a1',
    period: DateTime(2026, 12),
    amount: 100,
  );

  test('both lists start empty', () async {
    expect(await BillsStore().load(), isEmpty);
    expect(await AccountsStore().load(), isEmpty);
  });

  test('bills are stored with a version', () async {
    await BillsStore().save([bill]);
    expect((await _stored('saved_bills'))['version'], 1);
    expect((await BillsStore().load()).single.id, 'b1');
  });

  test('accounts are stored with a version', () async {
    await AccountsStore().save([
      const SavedAccount(id: 'a1', nickname: 'Home'),
    ]);
    expect((await _stored('saved_accounts'))['version'], 1);
    expect((await AccountsStore().load()).single.id, 'a1');
  });

  test('accounts from the first version get an id that sticks', () async {
    SharedPreferences.setMockInitialValues({
      'saved_accounts': jsonEncode([
        {'accountNumber': '1000000001', 'nickname': 'Home'},
      ]),
    });
    final first = (await AccountsStore().load()).single;
    expect(first.nickname, 'Home');
    expect(first.accountNumber, '1000000001');
    expect(first.id, isNotEmpty);
    expect((await AccountsStore().load()).single.id, first.id);
  });

  test('data from a newer version of the app is refused and kept', () async {
    const newer = '{"version":2,"items":[]}';
    SharedPreferences.setMockInitialValues({'saved_bills': newer});
    await expectLater(BillsStore().load(), throwsFormatException);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('saved_bills'), newer);
  });
}
