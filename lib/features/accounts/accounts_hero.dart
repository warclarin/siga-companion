import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';

/// Answers "what do I owe altogether?". Only for use once the bills have
/// loaded.
class AccountsHero extends ConsumerWidget {
  const AccountsHero({super.key, required this.accounts});

  final List<SavedAccount> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final bills = [
      for (final account in accounts)
        ...ref.watch(billsForAccountProvider(account.id)).requireValue,
    ];
    final unpaid = bills.where((bill) => !bill.paid).length;
    final overdue = bills.where((bill) => isOverdue(bill, today)).length;

    final Widget content;
    if (bills.isEmpty) {
      content = const _NoBills();
    } else if (unpaid == 0) {
      content = const _AllPaid();
    } else {
      content = _Owed(
        total: ref.watch(totalDueProvider).requireValue,
        detail: _countBills(unpaid, overdue),
      );
    }
    return HeroPanel(child: MergeSemantics(child: content));
  }
}

String _countBills(int unpaid, int overdue) {
  final bills = unpaid == 1 ? 'bill' : 'bills';
  if (overdue == unpaid) return '$overdue overdue $bills';
  final including = overdue == 0 ? '' : ', including $overdue overdue';
  return '$unpaid unpaid $bills$including';
}

class _Owed extends StatelessWidget {
  const _Owed({required this.total, required this.detail});

  final double total;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Total unpaid', style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: Gap.xs),
      AmountText(formatPeso(total)),
      const SizedBox(height: Gap.sm),
      Text(detail),
    ],
  );
}

class _NoBills extends StatelessWidget {
  const _NoBills();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountText('No bills yet'),
      SizedBox(height: Gap.xs),
      Text('Open an account to add its first bill.'),
    ],
  );
}

class _AllPaid extends StatelessWidget {
  const _AllPaid();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(alignment: AlignmentDirectional.centerStart, child: SuccessMark()),
      SizedBox(height: 12),
      AmountText('All paid up'),
      SizedBox(height: Gap.xs),
      Text('Nothing to pay. Enjoy your day!'),
    ],
  );
}
