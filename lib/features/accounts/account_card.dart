import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../account_detail/account_detail_screen.dart';
import '../bills/overdue_pill.dart';
import 'add_account_screen.dart';
import 'account_picture.dart';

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
      title: t(
        'Delete ${account.nickname}?',
        'Burahin ang ${account.nickname}?',
      ),
      message:
          '${switch (bills) {
            0 => t('This account has no bills.', 'Walang bill ang account na ito.'),
            1 => t('This also deletes its 1 bill from this device.', 'Mabubura rin sa phone na ito ang 1 bill nito.'),
            _ => t('This also deletes its $bills bills from this device.', 'Mabubura rin sa phone na ito ang $bills bill nito.'),
          }} ${t('Deleting cannot be undone.', 'Hindi na ito maibabalik kapag nabura.')}',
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
    final unpaid = bills.any((bill) => !bill.paid);
    return AppCard(
      onTap: () => _open(context, AccountDetailScreen(account: account)),
      // The menu button brings its own space on the right.
      padding: const EdgeInsets.fromLTRB(Gap.md, 12, Gap.xs, 12),
      child: Row(
        children: [
          if (showIcon) ...[
            AccountPicture(
              nickname: account.nickname,
              icon: account.icon,
              photo: account.photo,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SpreadRow(
                  Text(account.nickname, style: text.titleMedium),
                  unpaid
                      ? AmountText(formatPeso(total), style: text.titleMedium)
                      : const SizedBox.shrink(),
                ),
                if (account.accountNumber.isNotEmpty)
                  Text('Account ${account.numberLabel}', style: text.bodySmall),
                const SizedBox(height: Gap.sm),
                _status(bills, ref.watch(todayProvider)),
              ],
            ),
          ),
          PopupMenuButton<_Action>(
            tooltip: t(
              'Options for ${account.nickname}',
              'Mga opsyon para sa ${account.nickname}',
            ),
            onSelected: (action) => switch (action) {
              _Action.edit => _open(
                context,
                AddAccountScreen(account: account),
              ),
              _Action.delete => _delete(context, ref, bills.length),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _Action.edit,
                child: Text(t('Edit', 'I-edit')),
              ),
              PopupMenuItem(
                value: _Action.delete,
                child: Text(t('Delete', 'Burahin')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _status(List<Bill> bills, DateTime today) {
  if (bills.isEmpty) {
    return StatusPill(
      label: t('No bills yet', 'Wala pang bill'),
      icon: Icons.receipt_long_outlined,
    );
  }
  final unpaid = [
    for (final bill in bills)
      if (!bill.paid) bill,
  ];
  if (unpaid.isEmpty) {
    return StatusPill(
      label: t('Paid up', 'Bayad na lahat'),
      icon: Icons.check_circle_outline,
      tone: Tone.success,
    );
  }
  final overdue = unpaid.where((bill) => isOverdue(bill, today)).length;
  if (overdue > 0) return OverduePill(overdue, of: unpaid.length);
  // Unpaid bills run by due date.
  final due = unpaid.first.dueDate;
  return StatusPill(
    label: due == null
        ? t('Unpaid', 'Hindi pa bayad')
        : t('Due ${formatDate(due)}', 'Due sa ${formatDate(due)}'),
    icon: Icons.schedule,
    tone: Tone.due,
  );
}
