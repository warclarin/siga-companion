import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/backup_status.dart';
import '../../data/models/saved_account.dart';
import '../../data/reminders.dart';
import '../../providers.dart';
import '../backup/save_backup.dart';

/// At most one card for the home screen: a month without a bill, or else the
/// offer to turn on reminders, or else a missing or old backup. Only for use
/// once the bills have loaded.
class ReminderCards extends ConsumerWidget {
  const ReminderCards({
    super.key,
    required this.accounts,
    required this.onAddBill,
  });

  final List<SavedAccount> accounts;

  /// Called with the accounts that have no bill for the month.
  final void Function(List<SavedAccount> accounts, DateTime month) onAddBill;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(reminderSettingsProvider).value;
    if (settings == null) return const SizedBox.shrink();
    final bills = ref.watch(billsProvider).requireValue;
    final missing = missingBillsOn(
      ref.watch(todayProvider),
      accounts: accounts,
      bills: bills,
      hiddenMonth: settings.hiddenMonth,
    );
    final notifier = ref.read(reminderSettingsProvider.notifier);
    if (missing case (:final month, accounts: final without)) {
      final name = monthNames[month.month - 1];
      return _ActionCard(
        icon: Icons.receipt_long_outlined,
        title: 'No $name bill yet for ${accountNames(without)}',
        dismiss: 'Hide',
        onDismiss: () => saveOrWarn(
          context,
          () => notifier.change((s) => s.copyWith(hiddenMonth: month)),
        ),
        action: 'Add $name bill',
        onAction: () => onAddBill(without, month),
      );
    }
    final canRemind =
        bills.isNotEmpty || accounts.any((a) => a.readingDay != null);
    if (settings.answered || !canRemind) return _BackupCard(accounts);
    return _ActionCard(
      icon: Icons.notifications_outlined,
      title: 'Get reminded about your bills',
      message:
          'Before a bill is due, on reading day, and when a month has no bill '
          'yet.',
      dismiss: 'Not now',
      onDismiss: () => saveOrWarn(
        context,
        () => notifier.change((s) => s.copyWith(answered: true)),
      ),
      action: 'Turn on',
      onAction: () => _turnOn(context, notifier),
    );
  }

  Future<void> _turnOn(
    BuildContext context,
    ReminderSettingsNotifier notifier,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final allowed = await notifier.askPhone();
    if (!context.mounted) return;
    final saved = await saveOrWarn(
      context,
      () => notifier.change(
        (s) => s.copyWith(
          answered: true,
          dueDates: allowed,
          readingDay: allowed,
          missingBill: allowed,
        ),
      ),
    );
    if (!saved) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          allowed
              ? 'Reminders are on. You can change them in Settings.'
              : 'Reminders are off. You can turn them on in Settings.',
        ),
      ),
    );
  }
}

/// Suggests saving a backup, when there is none or it is old.
class _BackupCard extends ConsumerStatefulWidget {
  const _BackupCard(this.accounts);

  final List<SavedAccount> accounts;

  @override
  ConsumerState<_BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends ConsumerState<_BackupCard> {
  bool _busy = false;

  Future<void> _save() async {
    // A second tap would open a second file picker.
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    final message = await saveBackup(ref);
    _busy = false;
    if (message == null) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final status = ref.watch(backupStatusProvider).value;
    if (status == null ||
        !needsBackup(
          today,
          accounts: widget.accounts,
          bills: ref.watch(billsProvider).requireValue,
          status: status,
        )) {
      return const SizedBox.shrink();
    }
    return _ActionCard(
      icon: Icons.save_alt,
      title: switch (status.lastBackup) {
        final date? =>
          'Your last backup is ${backupMonths(date, today)} months old',
        null => 'Your bills have no backup',
      },
      message: 'Keep a copy in case you lose or change your phone.',
      dismiss: 'Not now',
      onDismiss: () =>
          saveOrWarn(context, ref.read(backupStatusProvider.notifier).hide),
      action: 'Save a backup',
      onAction: _save,
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    this.message,
    required this.dismiss,
    required this.onDismiss,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String dismiss;
  final VoidCallback onDismiss;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: AppCard(
        // The buttons bring their own space.
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.sm, Gap.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (message case final message?)
                        Text(message, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            // Wraps to two lines when the text is large.
            Wrap(
              alignment: WrapAlignment.end,
              spacing: Gap.sm,
              children: [
                TextButton(onPressed: onDismiss, child: Text(dismiss)),
                TextButton(onPressed: onAction, child: Text(action)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
