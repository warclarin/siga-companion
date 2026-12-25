import 'models/saved_account.dart';
import 'saved_list.dart';

/// Keeps the user's list of accounts on this device.
class AccountsStore {
  static const _list = SavedList('saved_accounts');

  Future<List<SavedAccount>> load() async {
    final items = await _list.load();
    final accounts = [for (final item in items) SavedAccount.fromJson(item)];
    // Accounts from before ids existed were just given one. Bills will refer
    // to it, so it has to be the same next time.
    if (items.any((item) => item['id'] == null)) await save(accounts);
    return accounts;
  }

  Future<void> save(List<SavedAccount> accounts) =>
      _list.save([for (final account in accounts) account.toJson()]);
}
