import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/backup.dart';
import '../../providers.dart';
import 'save_backup.dart';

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
            'Keep a copy of your accounts, bills and receipts in case you lose '
            'or change your phone. Anyone who has the file can read them.',
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('Save a backup'),
              subtitle: const _LastBackup(),
              enabled: !_busy,
              onTap: () => _run(() => saveBackup(ref)),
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

class _LastBackup extends ConsumerWidget {
  const _LastBackup();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('You choose where to keep it'),
      if (ref.watch(backupStatusProvider).value case final status?)
        Text(switch (status.lastBackup) {
          final date? => 'Last backup: ${formatDate(date)}',
          null => 'No backup saved yet',
        }),
    ],
  );
}

String _count(int accounts, int bills) =>
    '$accounts ${accounts == 1 ? 'account' : 'accounts'} and '
    '$bills ${bills == 1 ? 'bill' : 'bills'}';
