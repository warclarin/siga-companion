import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show AppLifecycleListener, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'core/language.dart';
import 'data/accounts_store.dart';
import 'data/backup.dart';
import 'data/backup_status.dart';
import 'data/backup_status_store.dart';
import 'data/bills_store.dart';
import 'data/language_store.dart';
import 'data/models/bill.dart';
import 'data/models/saved_account.dart';
import 'data/receipt_store.dart';
import 'data/reminder_store.dart';
import 'data/reminders.dart';
import 'data/theme_store.dart';
import 'data/widget_pages.dart';
import 'features/backup/backup_files.dart';
import 'features/receipts/photo_picker.dart';
import 'features/home_widget/home_widget.dart';
import 'features/reminders/notification_service.dart';
import 'features/scan/bill_reader.dart';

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

final receiptStoreProvider = Provider<ReceiptStore>(
  (ref) => const ReceiptStore(),
);

final billReaderProvider = Provider<BillReader>((ref) => const BillReader());

final photoPickerProvider = Provider<PhotoPicker>((ref) => PhotoPicker());

/// The photo with this name, or null if it is gone.
final receiptPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>(
      (ref, name) => ref.watch(receiptStoreProvider).read(name),
    );

final accountsProvider =
    AsyncNotifierProvider<AccountsNotifier, List<SavedAccount>>(
      AccountsNotifier.new,
    );

final billsProvider = AsyncNotifierProvider<BillsNotifier, List<Bill>>(
  BillsNotifier.new,
);

/// Main loads the saved choice before the app opens.
final languageProvider = NotifierProvider<LanguageNotifier, Language>(
  LanguageNotifier.new,
);

class LanguageNotifier extends Notifier<Language> {
  final _store = LanguageStore();

  @override
  Language build() => appLanguage;

  Future<void> load() async => _use(await _store.load());

  Future<void> choose(Language language) async {
    await _store.save(language);
    _use(language);
  }

  /// The texts come from [appLanguage], so that is set before anyone hears of
  /// the change.
  void _use(Language language) => state = appLanguage = language;
}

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

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );

class ReminderSettingsNotifier extends AsyncNotifier<ReminderSettings> {
  final _store = ReminderStore();

  @override
  Future<ReminderSettings> build() => _store.load();

  Future<void> change(
    ReminderSettings Function(ReminderSettings current) change,
  ) async {
    final settings = change(await future);
    await _store.save(settings);
    state = AsyncData(settings);
  }

  /// Asks the user to allow notifications, if the phone still needs that.
  Future<bool> askPhone() async {
    try {
      return await ref.read(notificationServiceProvider).requestPermission();
    } catch (error) {
      debugPrint('Could not ask for notifications: $error');
      return false;
    } finally {
      ref.invalidate(notificationsAllowedProvider);
    }
  }
}

/// Whether the phone lets the app show notifications. Checked again when the
/// user comes back, as they can change it in the phone's settings.
final notificationsAllowedProvider = FutureProvider<bool>((ref) {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
  return ref.watch(notificationServiceProvider).isAllowed();
});

/// Hands the phone a new schedule whenever something it depends on changes, and
/// when the app starts. The app keeps this running.
final reminderScheduleProvider = Provider<void>((ref) {
  final accounts = ref.watch(accountsProvider);
  final bills = ref.watch(billsProvider);
  final settings = ref.watch(reminderSettingsProvider);
  ref.watch(todayProvider);
  ref.watch(languageProvider);
  // The last schedule stays while something is loading or cannot be read.
  if (accounts case AsyncData(value: final accounts)) {
    if (bills case AsyncData(value: final bills)) {
      if (settings case AsyncData(value: final settings)) {
        ref
            .watch(_schedulerProvider)
            .replaceAll(
              remindersFor(
                accounts: accounts,
                bills: bills,
                settings: settings,
                now: ref.read(clockProvider)(),
              ),
            );
      }
    }
  }
});

final _schedulerProvider = Provider(
  (ref) => _Scheduler(ref.watch(notificationServiceProvider)),
);

/// Replaces the schedule one at a time, always ending with the latest.
class _Scheduler {
  _Scheduler(this._phone);

  final NotificationService _phone;
  List<Reminder>? _next;
  bool _busy = false;

  Future<void> replaceAll(List<Reminder> reminders) async {
    _next = reminders;
    if (_busy) return;
    _busy = true;
    while (_next != null) {
      final latest = _next!;
      _next = null;
      try {
        await _phone.replaceAll(latest);
      } catch (error) {
        // Bills matter more than reminders. The next change tries again.
        debugPrint('Reminders could not be scheduled: $error');
      }
    }
    _busy = false;
  }
}

/// Hands the home screen widget new texts whenever accounts or bills change, and
/// when the app starts. The app keeps this running.
final homeWidgetUpdateProvider = Provider<void>((ref) {
  final accounts = ref.watch(accountsProvider);
  final bills = ref.watch(billsProvider);
  ref.watch(languageProvider);
  final pages = switch ((accounts, bills)) {
    (AsyncError(), _) || (_, AsyncError()) => unreadablePages,
    (AsyncData(value: final accounts), AsyncData(value: final bills)) =>
      widgetPages(accounts, bills),
    // The widget keeps what it has while something is loading.
    _ => null,
  };
  if (pages != null) _showOnWidget(ref.watch(homeWidgetProvider), pages);
});

Future<void> _showOnWidget(HomeWidget widget, List<WidgetPage> pages) async {
  try {
    await widget.show(pages);
  } catch (error) {
    // Bills matter more than the widget. The next change tries again.
    debugPrint('The widget could not be updated: $error');
  }
}

/// A list that is saved on every change. Changes run one at a time, so two
/// made together cannot overwrite each other. Nothing is written when the
/// saved list could not be read.
abstract class _SavedListNotifier<T> extends AsyncNotifier<List<T>> {
  Future<void> _lastChange = Future.value();

  Future<void> _write(List<T> items);

  Future<void> _change(List<T> Function(List<T> current) change) =>
      _next(() async => change(await future));

  /// Saves [items] in place of everything, even a list that cannot be read.
  /// Only for restoring a backup, which the user has confirmed.
  Future<void> replaceAll(List<T> items) => _next(() async {
    try {
      // Loading must not finish later and bring the old list back.
      await future;
    } catch (_) {}
    return items;
  });

  Future<void> _next(Future<List<T>> Function() change) {
    final result = _lastChange.then((_) async {
      final items = await change();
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

  /// Also deletes the photos that no account has any more, once that is saved.
  @override
  Future<void> _change(
    List<SavedAccount> Function(List<SavedAccount> current) change,
  ) async {
    var unused = <String>{};
    await super._change((current) {
      final changed = change(current);
      unused = accountPhotosOf(current).difference(accountPhotosOf(changed));
      return changed;
    });
    for (final name in unused) {
      await ref.read(receiptStoreProvider).delete(name);
    }
  }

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

  /// Also deletes the photos that no bill has any more, once that is saved.
  @override
  Future<void> _change(List<Bill> Function(List<Bill> current) change) async {
    var unused = <String>{};
    await super._change((current) {
      final changed = change(current);
      unused = receiptsOf(current).difference(receiptsOf(changed));
      return changed;
    });
    for (final name in unused) {
      await ref.read(receiptStoreProvider).delete(name);
    }
  }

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

final backupFilesProvider = Provider<BackupFiles>((ref) => const BackupFiles());

/// The names of the photos that [bills] have.
Set<String> receiptsOf(Iterable<Bill> bills) => {
  for (final bill in bills)
    if (bill.receipt.isNotEmpty) bill.receipt,
};

/// The names of the photos that [accounts] have.
Set<String> accountPhotosOf(Iterable<SavedAccount> accounts) => {
  for (final account in accounts)
    if (account.photo.isNotEmpty) account.photo,
};

/// Deletes photos that no bill or account has, such as when the phone closed the app
/// before it was saved. Only for when the app starts.
Future<void> deleteUnusedReceipts(ProviderContainer container) async {
  try {
    final bills = await container.read(billsProvider.future);
    final accounts = await container.read(accountsProvider.future);
    await container.read(receiptStoreProvider).keepOnly({
      ...receiptsOf(bills),
      ...accountPhotosOf(accounts),
    });
  } catch (error) {
    // Without both there is no telling which photos they have.
    debugPrint('Could not look for unused receipts: $error');
  }
}

final backupStatusProvider =
    AsyncNotifierProvider<BackupStatusNotifier, BackupStatus>(
      BackupStatusNotifier.new,
    );

class BackupStatusNotifier extends AsyncNotifier<BackupStatus> {
  final _store = BackupStatusStore();

  @override
  Future<BackupStatus> build() => _store.load();

  /// Call only once the file is there.
  Future<void> saved(DateTime at) =>
      _remember((status) => status.copyWith(lastBackup: at));

  /// The user has that file, but may have saved a later one.
  Future<void> restored(DateTime savedAt) => _remember(
    (status) => status.lastBackup?.isAfter(savedAt) ?? false
        ? status
        : status.copyWith(lastBackup: savedAt),
  );

  /// Hides the suggestion on the home screen for a while.
  Future<void> hide() {
    final today = ref.read(todayProvider);
    return _change((status) => status.copyWith(hiddenOn: today));
  }

  /// The backup itself went well, so a failure here is not worth a warning.
  Future<void> _remember(
    BackupStatus Function(BackupStatus current) change,
  ) async {
    try {
      await _change(change);
    } catch (error) {
      debugPrint('Could not remember the backup: $error');
    }
  }

  Future<void> _change(
    BackupStatus Function(BackupStatus current) change,
  ) async {
    final status = change(await future);
    await _store.save(status);
    state = AsyncData(status);
  }
}

/// Puts [backup] in place of every account, bill and photo. If that fails
/// halfway, the bills from before are put back. Their photos are only deleted
/// at the end.
Future<void> restoreBackup(WidgetRef ref, Backup backup) async {
  final accounts = ref.read(accountsProvider.notifier);
  final bills = ref.read(billsProvider.notifier);
  final receipts = ref.read(receiptStoreProvider);
  final status = ref.read(backupStatusProvider.notifier);
  List<Bill>? before;
  try {
    before = await ref.read(billsProvider.future);
  } catch (_) {
    // Damaged bills are what a backup is for.
  }
  final written = <String>{};
  Future<void> deleteWritten() async {
    for (final name in written) {
      await receipts.delete(name);
    }
  }

  /// A new name, as the phone may still have a photo with this one. Empty
  /// without a photo.
  Future<String> write(String name) async {
    final photo = backup.photos[name];
    if (photo == null) return '';
    final copy = await receipts.write(photo);
    written.add(copy);
    return copy;
  }

  final List<SavedAccount> restoredAccounts;
  try {
    restoredAccounts = [
      for (final account in backup.accounts)
        account.withPhoto(await write(account.photo)),
    ];
    final restored = <Bill>[];
    for (final bill in backup.bills) {
      restored.add(bill.withReceipt(await write(bill.receipt)));
    }
    await bills.replaceAll(restored);
  } catch (_) {
    await deleteWritten();
    rethrow;
  }
  try {
    await accounts.replaceAll(restoredAccounts);
  } catch (_) {
    if (before != null) {
      await bills.replaceAll(before);
      await deleteWritten();
    }
    rethrow;
  }
  try {
    await receipts.keepOnly(written);
  } catch (error) {
    debugPrint('Could not delete the old receipts: $error');
  }
  await status.restored(backup.savedAt);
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
