import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
      return t(
        'This backup is from a newer version of the app. Update the app '
            'first.',
        'Mula sa mas bagong bersyon ng app ang backup na ito. I-update muna ang app.',
      );
    } on FormatException {
      return t(
        'This file is not a backup, or it is damaged. Nothing was '
            'changed.',
        'Hindi backup ang file na ito, o sira ito. Walang binago.',
      );
    } catch (error) {
      debugPrint('Could not open the backup: $error');
      return t(
        'The file could not be opened. Nothing was changed.',
        'Hindi mabuksan ang file. Walang binago.',
      );
    }
    final loss = await _loss();
    if (!mounted) return null;
    final confirmed = await confirmRemoval(
      context,
      title: t('Restore this backup?', 'I-restore ang backup na ito?'),
      message: t(
        'It was saved on ${formatDate(backup.savedAt)} and has '
            '${_count(backup.accounts.length, backup.bills.length)}.'
            '${loss == null ? '' : ' $loss'}',
        'Na-save ito noong ${formatDate(backup.savedAt)} at may ${_count(backup.accounts.length, backup.bills.length)}.${loss == null ? '' : ' $loss'}',
      ),
      action: t('Restore', 'I-restore'),
    );
    if (!confirmed || !mounted) return null;
    try {
      await restoreBackup(ref, backup);
      return t('Backup restored', 'Na-restore ang backup');
    } catch (error) {
      debugPrint('Could not restore the backup: $error');
      return t(
        'The backup could not be restored.',
        'Hindi na-restore ang backup.',
      );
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
      return t(
        'It replaces everything in the app now: '
            '${_count(accounts.length, bills.length)}. This cannot be undone.',
        'Papalitan nito ang lahat ng nasa app ngayon: ${_count(accounts.length, bills.length)}. Hindi na ito maibabalik.',
      );
    } catch (_) {
      return t(
        'It replaces everything in the app now, including what could not '
            'be read. This cannot be undone.',
        'Papalitan nito ang lahat ng nasa app ngayon, pati ang hindi mabasa. Hindi na ito maibabalik.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(
        t('Backup', 'Backup'),
        subtitle: t(
          'Keep a copy of your accounts, bills and receipts in case you lose '
              'or change your phone. Anyone who has the file can read them.',
          'Magtabi ng kopya ng mga account, bill at resibo mo sakaling mawala o mapalitan ang phone mo. Mababasa ang mga ito ng sinumang may hawak ng file.',
        ),
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: Text(t('Save a backup', 'Mag-save ng backup')),
              subtitle: const _LastBackup(),
              enabled: !_busy,
              onTap: () => _run(() => saveBackup(ref)),
            ),
            ListTile(
              leading: const Icon(Icons.settings_backup_restore),
              title: Text(t('Restore a backup', 'Mag-restore ng backup')),
              subtitle: Text(
                t('Replaces what is in the app', 'Papalitan ang nasa app'),
              ),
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
      Text(
        t(
          'You choose where to keep it',
          'Ikaw ang pipili kung saan ito itatabi',
        ),
      ),
      if (ref.watch(backupStatusProvider).value case final status?)
        Text(switch (status.lastBackup) {
          final date? => t(
            'Last backup: ${formatDate(date)}',
            'Huling backup: ${formatDate(date)}',
          ),
          null => t('No backup saved yet', 'Wala pang naka-save na backup'),
        }),
    ],
  );
}

String _count(int accounts, int bills) => t(
  '$accounts ${accounts == 1 ? 'account' : 'accounts'} and '
      '$bills ${bills == 1 ? 'bill' : 'bills'}',
  '$accounts account at $bills bill',
);
