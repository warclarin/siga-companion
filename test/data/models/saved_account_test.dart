import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/data/models/saved_account.dart';

void main() {
  test('survives storage', () {
    const account = SavedAccount(
      id: 'a1',
      nickname: 'Home',
      accountNumber: '1',
    );
    final loaded = SavedAccount.fromJson(account.toJson());
    expect(loaded.id, 'a1');
    expect(loaded.nickname, 'Home');
    expect(loaded.accountNumber, '1');
  });

  test('new accounts get different ids and need no number', () {
    final ids = {
      for (var i = 0; i < 100; i++) SavedAccount.create(nickname: 'Home').id,
    };
    expect(ids, hasLength(100));
    expect(SavedAccount.create(nickname: 'Home').accountNumber, '');
  });

  test('keeps the reading day', () {
    const account = SavedAccount(id: 'a1', nickname: 'Home', readingDay: 29);
    expect(SavedAccount.fromJson(account.toJson()).readingDay, 29);
  });

  test('an account from before reading days has none', () {
    final account = SavedAccount.fromJson({'id': 'a1', 'nickname': 'Home'});
    expect(account.readingDay, isNull);
  });

  test('a damaged reading day counts as not set', () {
    for (final day in [0, 32, -1, '23', 2.5]) {
      final account = SavedAccount.fromJson({'id': 'a1', 'readingDay': day});
      expect(account.readingDay, isNull, reason: '$day');
    }
  });
}
