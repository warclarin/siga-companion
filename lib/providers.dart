import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'data/accounts_store.dart';
import 'data/bills_store.dart';
import 'data/models/bill.dart';
import 'data/models/saved_account.dart';
import 'data/theme_store.dart';

/// Overridden in tests to fix the current time.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today, without the time. Moves on at midnight, and when the app is reopened,
/// as timers can stand still in the background.
final todayProvider = Provider<DateTime>((ref) {
  final now = ref.watch(clockProvider)();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  ref.onDispose(listener.dispose);
  return DateTime(now.year, now.month, now.day);
});

final accountsStoreProvider = Provider<AccountsStore>((ref) => AccountsStore());

final billsStoreProvider = Provider<BillsStore>((ref) => BillsStore());

final accountsProvider =
    AsyncNotifierProvider<AccountsNotifier, List<SavedAccount>>(
      AccountsNotifier.new,
    );

final billsProvider = AsyncNotifierProvider<BillsNotifier, List<Bill>>(
  BillsNotifier.new,
);

final themeModeProvider = AsyncNotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  final _store = ThemeStore();

  @override
  Future<ThemeMode> build() => _store.load();

  Future<void> choose(ThemeMode mode) async {
    await _store.save(mode);
    state = AsyncData(mode);
  }
}

/// A list that is saved on every change. Changes run one at a time, so two
/// made together cannot overwrite each other. Nothing is written when the
/// saved list could not be read.
abstract class _SavedListNotifier<T> extends AsyncNotifier<List<T>> {
  Future<void> _lastChange = Future.value();

  Future<void> _write(List<T> items);

  Future<void> _change(List<T> Function(List<T> current) change) {
    final result = _lastChange.then((_) async {
      final items = change(await future);
      await _write(items);
      state = AsyncData(items);
    });
    _lastChange = result.then((_) {}, onError: (_) {});
    return result;
  }
}

class AccountsNotifier extends _SavedListNotifier<SavedAccount> {
  @override
  Future<List<SavedAccount>> build() => ref.watch(accountsStoreProvider).load();

  @override
  Future<void> _write(List<SavedAccount> items) =>
      ref.read(accountsStoreProvider).save(items);

  /// Throws [StateError] if the account number is already saved.
  Future<void> add(SavedAccount account) => _change((current) {
    _checkNumber(current, account);
    return [...current, account];
  });

  /// Replaces the account with the same id. Throws [StateError] if another
  /// account has the number.
  Future<void> edit(SavedAccount account) => _change((current) {
    _checkNumber(current, account);
    return [for (final a in current) a.id == account.id ? account : a];
  });

  /// Also removes the account's bills. If those cannot be read, nothing is
  /// removed.
  Future<void> remove(String id) async {
    await ref.read(billsProvider.future);
    await _change(
      (current) => [
        for (final a in current)
          if (a.id != id) a,
      ],
    );
    await ref.read(billsProvider.notifier).removeForAccount(id);
  }

  void _checkNumber(List<SavedAccount> current, SavedAccount account) {
    if (account.accountNumber.isNotEmpty &&
        current.any(
          (a) => a.id != account.id && a.accountNumber == account.accountNumber,
        )) {
      throw StateError('Account ${account.accountNumber} is already saved.');
    }
  }
}

class BillsNotifier extends _SavedListNotifier<Bill> {
  @override
  Future<List<Bill>> build() => ref.watch(billsStoreProvider).load();

  @override
  Future<void> _write(List<Bill> items) =>
      ref.read(billsStoreProvider).save(items);

  /// Adds [bill], or replaces the one with the same id. Throws [StateError]
  /// if the account has another bill for that month.
  Future<void> upsert(Bill bill) => _change((current) {
    final others = [
      for (final b in current)
        if (b.id != bill.id) b,
    ];
    if (others.any(
      (b) => b.accountId == bill.accountId && b.period == bill.period,
    )) {
      throw StateError('There is already a bill for ${bill.periodLabel}.');
    }
    return [...others, bill];
  });

  Future<void> remove(String id) => _change(
    (current) => [
      for (final b in current)
        if (b.id != id) b,
    ],
  );

  Future<void> removeForAccount(String accountId) => _change(
    (current) => [
      for (final b in current)
        if (b.accountId != accountId) b,
    ],
  );

  /// Marking as paid records today as the date. Undoing it clears the date.
  Future<void> setPaid(String id, bool paid) {
    final now = ref.read(clockProvider)();
    return _change(
      (current) => [
        for (final b in current)
          if (b.id != id) b else if (paid) b.markPaid(now) else b.markUnpaid(),
      ],
    );
  }
}

// The providers below pass on loading and errors, so a screen never shows
// "₱0.00 due" for bills it could not read.

/// One account's bills: unpaid by due date, so overdue ones lead, then paid,
/// newest first.
final billsForAccountProvider = Provider.family<AsyncValue<List<Bill>>, String>(
  (ref, accountId) => ref
      .watch(billsProvider)
      .whenData(
        (bills) => [
          for (final paid in [false, true])
            ...bills
                .where((b) => b.accountId == accountId && b.paid == paid)
                .toList()
              ..sort(
                paid ? (a, b) => b.period.compareTo(a.period) : _byDueDate,
              ),
        ],
      ),
);

final unpaidTotalForAccountProvider =
    Provider.family<AsyncValue<double>, String>(
      (ref, accountId) =>
          ref.watch(billsForAccountProvider(accountId)).whenData(_unpaidTotal),
    );

/// What is owed on every saved account together.
final totalDueProvider = Provider<AsyncValue<double>>((ref) {
  final accounts = ref.watch(accountsProvider);
  final bills = ref.watch(billsProvider);
  return switch ((accounts, bills)) {
    (AsyncError(:final error, :final stackTrace), _) ||
    (
      _,
      AsyncError(:final error, :final stackTrace),
    ) => AsyncError(error, stackTrace),
    (AsyncData(value: final accounts), AsyncData(value: final bills)) =>
      AsyncData(
        _unpaidTotal(
          bills.where((b) => accounts.any((a) => a.id == b.accountId)),
        ),
      ),
    _ => const AsyncLoading(),
  };
});

/// One account's bills, oldest first, for showing usage over time. Bills
/// without a kWh figure are included.
final usageSeriesForAccountProvider =
    Provider.family<AsyncValue<List<Bill>>, String>(
      (ref, accountId) => ref
          .watch(billsForAccountProvider(accountId))
          .whenData(
            (bills) => [...bills]..sort((a, b) => a.period.compareTo(b.period)),
          ),
    );

/// Earliest first. Bills without a due date go last, oldest first.
int _byDueDate(Bill a, Bill b) => switch ((a.dueDate, b.dueDate)) {
  (final x?, final y?) when x != y => x.compareTo(y),
  (_?, null) => -1,
  (null, _?) => 1,
  _ => a.period.compareTo(b.period),
};

double _unpaidTotal(Iterable<Bill> bills) =>
    bills.where((b) => !b.paid).fold(0, (sum, b) => sum + b.amount);
