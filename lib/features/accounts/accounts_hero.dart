import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../data/next_due.dart';
import '../../providers.dart';
import '../bills/overdue_pill.dart';
import '../bills/spending_trend.dart';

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
      content = WithTrend(bills: bills, child: const AllPaidUp());
    } else {
      content = _Owed(
        total: ref.watch(totalDueProvider).requireValue,
        unpaid: unpaid,
        overdue: overdue,
        bills: bills,
        next: nextDue(accounts, bills, today),
      );
    }
    return HeroPanel(
      child: MergeSemantics(
        // Tells the panel when to fade to something else.
        key: ValueKey(content.runtimeType),
        child: content,
      ),
    );
  }
}

/// "Home is due in 2 days", for the bill to pay next. Null when no unpaid bill
/// has a due date still to come.
String? nextDue(List<SavedAccount> accounts, List<Bill> bills, DateTime today) {
  final next = nextDueDate(accounts, bills, today);
  if (next == null) return null;
  final (:date, :names) = next;
  final who = switch (names) {
    [final name] => t('$name is', name),
    [final name, final other] => t('$name and $other are', '$name at $other'),
    _ => t('${names.length} accounts are', '${names.length} account'),
  };
  // Counted in UTC, where every day has 24 hours.
  final days = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  final when = switch (days) {
    0 => t('today', 'ngayon'),
    1 => t('tomorrow', 'bukas'),
    _ => t('in $days days', 'sa loob ng $days araw'),
  };
  return t('$who due $when', 'Due $when: $who');
}

class _Owed extends StatelessWidget {
  const _Owed({
    required this.total,
    required this.unpaid,
    required this.overdue,
    required this.bills,
    required this.next,
  });

  final double total;
  final int unpaid;
  final int overdue;
  final List<Bill> bills;
  final String? next;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WithTrend(
        bills: bills,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Total unpaid', 'Kabuuang babayaran'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: Gap.xs),
            CountingAmount(total),
          ],
        ),
      ),
      const SizedBox(height: Gap.sm),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: Gap.sm,
        children: [
          if (unpaid > overdue)
            Text(
              t(
                '$unpaid unpaid ${unpaid == 1 ? 'bill' : 'bills'}',
                '$unpaid bill na hindi pa bayad',
              ),
            ),
          if (overdue > 0) OverduePill(overdue),
        ],
      ),
      if (next case final next?) ...[
        const SizedBox(height: Gap.sm),
        Text(next, style: Theme.of(context).textTheme.titleMedium),
      ],
    ],
  );
}

class _NoBills extends StatelessWidget {
  const _NoBills();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmountText(t('No bills yet', 'Wala pang bill')),
      SizedBox(height: Gap.xs),
      Text(
        t(
          'Add your first bill to see what is due.',
          'Idagdag ang una mong bill para makita ang babayaran.',
        ),
      ),
    ],
  );
}
