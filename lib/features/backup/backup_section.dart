import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/backup.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import 'backup_files.dart';

/// Saves every account and bill to a file, and brings them back from one.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  /// Runs [action], one at a time, and shows the message it returns.
  Future<void> _run(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    setState(() => _busy = true);
    final message = await action();
    if (mounted) setState(() => _busy = false);
    if (message == null) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _save() async {
    final List<SavedAccount> accounts;
    final List<Bill> bills;
    try {
      accounts = await ref.read(accountsProvider.future);
      bills = await ref.read(billsProvider.future);
    } catch (_) {
      return 'Your bills could not be read, so no backup was saved.';
    }
    if (accounts.isEmpty) return 'There is nothing to back up yet.';
    final now = ref.read(clockProvider)();
    final day = now.toIso8601String().substring(0, 10);
    try {
      final saved = await ref
          .read(backupFilesProvider)
          .save(
            'siga-companion-$day.json',
            Backup(
              accounts: accounts,
              bills: bills,
              savedAt: now,
              photos: await ref
                  .read(receiptStoreProvider)
                  .readAll(receiptsOf(bills)),
            ).encode(),
          );
      return saved ? 'Backup saved' : null;
    } on BackupTooLargeException {
      return 'There are too many receipt photos for one backup. Remove some '
          'and try again.';
    } catch (error) {
      debugPrint('Could not save the backup: $error');
      return 'The backup could not be saved. Try another place.';
    }
  }

  Future<String?> _restore() async {
    final Backup backup;
    try {
      final text = await ref.read(backupFilesProvider).open();
      if (text == null) return null;
      backup = Backup.decode(text);
    } on NewerBackupException {
      return 'This backup is from a newer version of the app. Update the app '
          'first.';
    } on FormatException {
      return 'This file is not a backup, or it is damaged. Nothing was '
          'changed.';
    } catch (error) {
      debugPrint('Could not open the backup: $error');
      return 'The file could not be opened. Nothing was changed.';
    }
    final loss = await _loss();
    if (!mounted) return null;
    final confirmed = await confirmRemoval(
      context,
      title: 'Restore this backup?',
      message:
          'It was saved on ${formatDate(backup.savedAt)} and has '
          '${_count(backup.accounts.length, backup.bills.length)}.'
          '${loss == null ? '' : ' $loss'}',
      action: 'Restore',
    );
    if (!confirmed || !mounted) return null;
    try {
      await restoreBackup(ref, backup);
      return 'Backup restored';
    } catch (error) {
      debugPrint('Could not restore the backup: $error');
      return 'The backup could not be restored.';
    }
  }

  /// What restoring takes away, or null when the app is empty.
  Future<String?> _loss() async {
    try {
      final accounts = await ref.read(accountsProvider.future);
      final ids = {for (final account in accounts) account.id};
      final bills = [
        for (final bill in await ref.read(billsProvider.future))
          if (ids.contains(bill.accountId)) bill,
      ];
      if (accounts.isEmpty) return null;
      return 'It replaces everything in the app now: '
          '${_count(accounts.length, bills.length)}. This cannot be undone.';
    } catch (_) {
      return 'It replaces everything in the app now, including what could not '
          'be read. This cannot be undone.';
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(
        'Backup',
        subtitle:
            'Keep a copy of your accounts and bills in case you lose or change '
            'your phone. Anyone who has the file can read them.',
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('Save a backup'),
              subtitle: const Text('You choose where to keep it'),
              enabled: !_busy,
              onTap: () => _run(_save),
            ),
            ListTile(
              leading: const Icon(Icons.settings_backup_restore),
              title: const Text('Restore a backup'),
              subtitle: const Text('Replaces what is in the app'),
              enabled: !_busy,
              onTap: () => _run(_restore),
            ),
          ],
        ),
      ),
    ],
  );
}

String _count(int accounts, int bills) =>
    '$accounts ${accounts == 1 ? 'account' : 'accounts'} and '
    '$bills ${bills == 1 ? 'bill' : 'bills'}';
