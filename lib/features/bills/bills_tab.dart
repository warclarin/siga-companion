import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../providers.dart';
import 'bill_form.dart';
import 'bill_row.dart';

class BillsTab extends ConsumerWidget {
  const BillsTab({super.key, required this.accountId});

  final String accountId;

  void _openForm(BuildContext context, [Bill? bill]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => BillForm(accountId: accountId, bill: bill),
    ),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref, Bill bill) async {
    final confirmed = await confirmRemoval(
      context,
      title: 'Delete the ${bill.periodLabel} bill?',
      message: 'This cannot be undone.',
    );
    if (!confirmed || !context.mounted) return;
    await saveOrWarn(
      context,
      () => ref.read(billsProvider.notifier).remove(bill.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(billsForAccountProvider(accountId));
    final today = ref.watch(todayProvider);
    // A row is gone as soon as its bill changes group, so its actions use this
    // widget's context and ref.
    BillRow row(Bill bill) => BillRow(
      key: ValueKey(bill.id),
      bill: bill,
      overdue: isOverdue(bill, today),
      onEdit: () => _openForm(context, bill),
      onSetPaid: (paid) => saveOrWarn(
        context,
        () => ref.read(billsProvider.notifier).setPaid(bill.id, paid),
      ),
      onDelete: () => _delete(context, ref, bill),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: AsyncView(
            value: bills,
            onRetry: () => ref.invalidate(billsProvider),
            errorMessage: 'Could not load the bills.',
            builder: (bills) => bills.isEmpty
                ? const Center(
                    child: SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No bills yet',
                        message:
                            'Add your first bill to keep track of what is due '
                            'and what you have paid.',
                      ),
                    ),
                  )
                : _BillList(bills: bills, today: today, row: row),
          ),
        ),
        BottomActionBar(
          child: FilledButton.icon(
            // Nothing can be saved while the bills cannot be read.
            onPressed: bills.hasValue && !bills.hasError
                ? () => _openForm(context)
                : null,
            icon: const Icon(Icons.add),
            label: const Text('Add bill'),
          ),
        ),
      ],
    );
  }
}

class _BillList extends StatelessWidget {
  const _BillList({
    required this.bills,
    required this.today,
    required this.row,
  });

  /// Not empty.
  final List<Bill> bills;
  final DateTime today;
  final Widget Function(Bill bill) row;

  @override
  Widget build(BuildContext context) {
    final unpaid = [
      for (final bill in bills)
        if (!bill.paid) bill,
    ];
    final paid = [
      for (final bill in bills)
        if (bill.paid) bill,
    ];
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, Gap.lg),
        children: [
          HeroPanel(
            child: unpaid.isEmpty
                ? const _PaidHero()
                : _UnpaidHero(unpaid: unpaid, today: today),
          ),
          for (final (title, group) in [
            ('Unpaid bills', unpaid),
            ('Paid bills', paid),
          ])
            if (group.isNotEmpty) ...[
              const SizedBox(height: Gap.xl),
              SectionHeader(title),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (i, bill) in group.indexed) ...[
                      if (i > 0)
                        const Divider(indent: Gap.md, endIndent: Gap.md),
                      row(bill),
                    ],
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _UnpaidHero extends StatelessWidget {
  const _UnpaidHero({required this.unpaid, required this.today});

  final List<Bill> unpaid;
  final DateTime today;

  /// The earliest due date in words, or null when no bill has one.
  String? get _due {
    final dates = [for (final bill in unpaid) ?bill.dueDate]..sort();
    if (dates.isEmpty) return null;
    final date = dates.first;
    return '${unpaid.length == 1 ? 'Due' : 'Next due'} '
        '${DateUtils.isSameDay(date, today) ? 'today' : formatDate(date)}';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = unpaid.fold(0.0, (sum, bill) => sum + bill.amount);
    final overdue = unpaid.where((bill) => isOverdue(bill, today)).length;
    final due = _due;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Total unpaid', style: text.bodySmall),
        AmountText(formatPeso(total)),
        if (overdue > 0) ...[
          const SizedBox(height: Gap.md),
          StatusPill(
            label: '$overdue ${overdue == 1 ? 'bill' : 'bills'} overdue',
            icon: Icons.error_outline,
            tone: Tone.danger,
          ),
        ] else if (due != null) ...[
          const SizedBox(height: Gap.sm),
          Text(due, style: text.titleMedium),
        ],
      ],
    );
  }
}

class _PaidHero extends StatelessWidget {
  const _PaidHero();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const SuccessMark(),
        const SizedBox(height: Gap.md),
        Text(
          'All paid up',
          style: text.displaySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Gap.xs),
        const Text(
          'You have nothing to pay right now.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
