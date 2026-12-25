import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../account_detail/account_detail_screen.dart';
import 'add_account_screen.dart';
import 'nickname.dart';

enum _Action { edit, delete }

/// One account and what is owed on it. Only for use once the bills have
/// loaded.
class AccountCard extends ConsumerWidget {
  const AccountCard({super.key, required this.account});

  final SavedAccount account;

  void _open(BuildContext context, Widget screen) {
    // A message such as "Home added" would cover the next screen's button.
    ScaffoldMessenger.of(context).clearSnackBars();
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, int bills) async {
    final confirmed = await confirmRemoval(
      context,
      title: 'Delete ${account.nickname}?',
      message:
          '${switch (bills) {
            0 => 'This account has no bills.',
            1 => 'This also deletes its 1 bill from this device.',
            _ => 'This also deletes its $bills bills from this device.',
          }} Deleting cannot be undone.',
    );
    if (!confirmed || !context.mounted) return;
    await saveOrWarn(
      context,
      () => ref.read(accountsProvider.notifier).remove(account.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final bills = ref.watch(billsForAccountProvider(account.id)).requireValue;
    final total = ref
        .watch(unpaidTotalForAccountProvider(account.id))
        .requireValue;
    // At large text sizes the words need the room more than the picture does.
    final showIcon = MediaQuery.textScalerOf(context).scale(16) <= 24;
    return AppCard(
      onTap: () => _open(context, AccountDetailScreen(account: account)),
      // The menu button brings its own space on the right.
      padding: const EdgeInsets.fromLTRB(Gap.md, 12, Gap.xs, Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showIcon) ...[
                IconTile(iconForNickname(account.nickname)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.nickname, style: text.titleMedium),
                    if (account.accountNumber.isNotEmpty)
                      Text(
                        'Account ${account.accountNumber}',
                        style: text.bodySmall,
                      ),
                  ],
                ),
              ),
              PopupMenuButton<_Action>(
                tooltip: 'Options for ${account.nickname}',
                onSelected: (action) => switch (action) {
                  _Action.edit => _open(
                    context,
                    AddAccountScreen(account: account),
                  ),
                  _Action.delete => _delete(context, ref, bills.length),
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: _Action.edit, child: Text('Edit')),
                  PopupMenuItem(value: _Action.delete, child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: Gap.md,
                runSpacing: Gap.sm,
                children: [
                  if (bills.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Unpaid', style: text.bodySmall),
                        AmountText(formatPeso(total), style: text.titleLarge),
                      ],
                    ),
                  _statusPill(bills, ref.watch(todayProvider)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

StatusPill _statusPill(List<Bill> bills, DateTime today) {
  if (bills.isEmpty) {
    return const StatusPill(
      label: 'No bills yet',
      icon: Icons.receipt_long_outlined,
    );
  }
  final overdue = bills.where((bill) => isOverdue(bill, today)).length;
  if (overdue > 0) {
    return StatusPill(
      label: '$overdue ${overdue == 1 ? 'bill' : 'bills'} overdue',
      icon: Icons.error_outline,
      tone: Tone.danger,
    );
  }
  final unpaid = bills.where((bill) => !bill.paid);
  if (unpaid.isNotEmpty) {
    final dueDates = [for (final bill in unpaid) ?bill.dueDate]..sort();
    return StatusPill(
      label: dueDates.isEmpty
          ? 'Unpaid'
          : 'Unpaid, due ${formatDate(dueDates.first)}',
      icon: Icons.schedule,
      tone: Tone.accent,
    );
  }
  return const StatusPill(
    label: 'Paid up',
    icon: Icons.check_circle_outline,
    tone: Tone.success,
  );
}
