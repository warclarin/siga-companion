import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/language.dart';
import '../../data/backup.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import 'backup_files.dart';

/// Lets the user save every account, bill and receipt to a file. Returns what to tell
/// them, or null if they changed their mind.
Future<String?> saveBackup(WidgetRef ref) async {
  // Read first, as the screen may be gone once the user has picked a place.
  final files = ref.read(backupFilesProvider);
  final status = ref.read(backupStatusProvider.notifier);
  final receipts = ref.read(receiptStoreProvider);
  final now = ref.read(clockProvider)();
  final List<SavedAccount> accounts;
  final List<Bill> bills;
  try {
    (accounts, bills) = await (
      ref.read(accountsProvider.future),
      ref.read(billsProvider.future),
    ).wait;
  } catch (_) {
    return t(
      'Your bills could not be read, so no backup was saved.',
      'Hindi mabasa ang mga bill mo, kaya walang na-save na backup.',
    );
  }
  if (accounts.isEmpty) {
    return t('There is nothing to back up yet.', 'Wala pang maba-backup.');
  }
  final day = now.toIso8601String().substring(0, 10);
  try {
    final saved = await files.save(
      'siga-companion-$day.json',
      Backup(
        accounts: accounts,
        bills: bills,
        savedAt: now,
        photos: await receipts.readAll({
          ...receiptsOf(bills),
          ...accountPhotosOf(accounts),
        }),
      ).encode(),
    );
    if (!saved) return null;
  } on BackupTooLargeException {
    return t(
      'There are too many photos for one backup. Remove some '
          'and try again.',
      'Masyadong marami ang litrato para sa isang backup. Magbawas at subukan ulit.',
    );
  } catch (error) {
    debugPrint('Could not save the backup: $error');
    return t(
      'The backup could not be saved. Try another place.',
      'Hindi na-save ang backup. Subukan sa ibang lugar.',
    );
  }
  await status.saved(now);
  return t('Backup saved', 'Na-save ang backup');
}
