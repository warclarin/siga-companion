import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../payment/payment_sheet.dart';
import 'bill_form.dart';
import 'bill_row.dart';

class BillsTab extends ConsumerStatefulWidget {
  const BillsTab({super.key, required this.accountId});

  final String accountId;

  @override
  ConsumerState<BillsTab> createState() => _BillsTabState();
}

class _BillsTabState extends ConsumerState<BillsTab> {
  /// Shows messages above the "Add bill" bar, and only on this tab.
  final _messages = GlobalKey<ScaffoldMessengerState>();

  void _openForm([Bill? bill]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => BillForm(accountId: widget.accountId, bill: bill),
    ),
  );

  Future<void> _setPaid(Bill bill, bool paid) async {
    _messages.currentState?.clearSnackBars();
    final saved = await saveOrWarn(
      context,
      () => ref.read(billsProvider.notifier).setPaid(bill.id, paid),
    );
    if (!saved || !paid || !mounted) return;
    _messages.currentState?.showSnackBar(
      SnackBar(
        content: Text('${bill.periodLabel} marked as paid'),
        duration: const Duration(seconds: 6),
        // With a screen reader it takes longer to get to the button.
        persist: MediaQuery.accessibleNavigationOf(context),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _setPaid(bill, false),
        ),
      ),
    );
  }

  Future<void> _delete(Bill bill) async {
    final confirmed = await confirmRemoval(
      context,
      title: 'Delete the ${bill.periodLabel} bill?',
      message: 'This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    _messages.currentState?.clearSnackBars();
    await saveOrWarn(
      context,
      () => ref.read(billsProvider.notifier).remove(bill.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(billsForAccountProvider(widget.accountId));
    final today = ref.watch(todayProvider);
    final accounts = ref.watch(accountsProvider).value ?? <SavedAccount>[];
    final accountNumber =
        [
          for (final account in accounts)
            if (account.id == widget.accountId) account.accountNumber,
        ].firstOrNull ??
        '';
    BillRow row(Bill bill) => BillRow(
      key: ValueKey(bill.id),
      bill: bill,
      overdue: isOverdue(bill, today),
      onEdit: () => _openForm(bill),
      onPay: () => showPaymentSheet(
        context,
        bill: bill,
        overdue: isOverdue(bill, today),
        accountNumber: accountNumber,
        onMarkPaid: () => _setPaid(bill, true),
      ),
      onSetPaid: (paid) => _setPaid(bill, paid),
      onDelete: () => _delete(bill),
    );
    // Nothing can be saved while the bills cannot be read.
    final add = bills.hasValue && !bills.hasError ? _openForm : null;
    const addIcon = Icon(Icons.add);
    const addLabel = Text('Add bill');
    // Paying comes first, so then "Pay bill" is the button that stands out.
    final somethingToPay = bills.value?.any((bill) => !bill.paid) ?? false;
    return ScaffoldMessenger(
      key: _messages,
      child: Scaffold(
        body: AsyncView(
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
        bottomNavigationBar: BottomActionBar(
          child: somethingToPay
              ? FilledButton.tonalIcon(
                  onPressed: add,
                  icon: addIcon,
                  label: addLabel,
                )
              : FilledButton.icon(
                  onPressed: add,
                  icon: addIcon,
                  label: addLabel,
                ),
        ),
      ),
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
