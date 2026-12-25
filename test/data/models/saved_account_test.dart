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
}
