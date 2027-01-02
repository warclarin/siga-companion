import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/actions.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../payment/payment_sheet.dart';
import '../receipts/receipt_screen.dart';
import '../share/share_sheet.dart';
import 'bill_form.dart';
import 'bill_row.dart';
import 'overdue_pill.dart';
import 'reference_dialog.dart';
import 'spending_trend.dart';

class BillsTab extends ConsumerStatefulWidget {
  const BillsTab({super.key, required this.accountId});

  final String accountId;

  @override
  ConsumerState<BillsTab> createState() => _BillsTabState();
}

class _BillsTabState extends ConsumerState<BillsTab> {
  /// Shows messages above the "Add bill" bar, and only on this tab.
  final _messages = GlobalKey<ScaffoldMessengerState>();

  /// The bill that was last marked as paid or unpaid. It fades in at its new
  /// place.
  String? _moved;

  void _openForm([Bill? bill]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => BillForm(accountId: widget.accountId, bill: bill),
    ),
  );

  Future<void> _setPaid(Bill bill, bool paid) async {
    _moved = bill.id;
    _messages.currentState?.clearSnackBars();
    final saved = await saveOrWarn(
      context,
      () => ref.read(billsProvider.notifier).setPaid(bill.id, paid),
    );
    if (!saved || !paid || !mounted) return;
    HapticFeedback.lightImpact();
    _messages.currentState?.showSnackBar(
      SnackBar(
        content: Text(
          t(
            '${bill.periodLabel} marked as paid',
            'Minarkahang bayad ang ${bill.periodLabel}',
          ),
        ),
        duration: const Duration(seconds: 6),
        // With a screen reader it takes longer to get to the button.
        persist: MediaQuery.accessibleNavigationOf(context),
        action: SnackBarAction(
          label: t('Undo', 'I-undo'),
          onPressed: () => _setPaid(bill, false),
        ),
      ),
    );
  }

  Future<void> _addReference(Bill bill) async {
    final reference = await askReference(context);
    if (reference == null || reference.isEmpty || !mounted) return;
    await saveOrWarn(
      context,
      () => ref.read(billsProvider.notifier).setReference(bill.id, reference),
    );
  }

  Future<void> _delete(Bill bill) async {
    final confirmed = await confirmRemoval(
      context,
      title: t(
        'Delete the ${bill.periodLabel} bill?',
        'Burahin ang bill ng ${bill.periodLabel}?',
      ),
      message: t('This cannot be undone.', 'Hindi na ito maibabalik.'),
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
    final account = [
      for (final account in accounts)
        if (account.id == widget.accountId) account,
    ].firstOrNull;
    BillRow billRow(Bill bill) => BillRow(
      bill: bill,
      overdue: isOverdue(bill, today),
      onEdit: () => _openForm(bill),
      onPay: () => showPaymentSheet(
        context,
        bill: bill,
        overdue: isOverdue(bill, today),
        accountNumber: account?.accountNumber ?? '',
        onMarkPaid: () => _setPaid(bill, true),
      ),
      onSetPaid: (paid) => _setPaid(bill, paid),
      onDelete: () => _delete(bill),
      onShare: account == null
          ? null
          : () => showShareSheet(context, bill: bill, account: account),
      // Asked right after paying, while the receipt is at hand.
      onAddReference: bill.paid && bill.id == _moved && bill.reference.isEmpty
          ? () => _addReference(bill)
          : null,
      onViewReceipt: bill.paid && bill.receipt.isNotEmpty
          ? () => openReceipt(context, bill.receipt)
          : null,
    );
    Widget row(Bill bill) => KeyedSubtree(
      key: ValueKey(bill.id),
      child: bill.id == _moved
          ? _Arriving(child: billRow(bill))
          : billRow(bill),
    );
    // Nothing can be saved while the bills cannot be read.
    final add = bills.hasValue && !bills.hasError ? _openForm : null;
    // Paying comes first, so then "Pay bill" is the button that stands out.
    final somethingToPay = bills.value?.any((bill) => !bill.paid) ?? false;
    return ScaffoldMessenger(
      key: _messages,
      child: Scaffold(
        body: AsyncView(
          value: bills,
          onRetry: () => ref.invalidate(billsProvider),
          errorMessage: t(
            'Could not load the bills.',
            'Hindi ma-load ang mga bill.',
          ),
          builder: (bills) => bills.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: t('No bills yet', 'Wala pang bill'),
                      message: t(
                        'Add your first bill to keep track of what is due '
                            'and what you have paid.',
                        'Idagdag ang una mong bill para masubaybayan ang babayaran at ang nabayaran mo na.',
                      ),
                    ),
                  ),
                )
              : _BillList(bills: bills, today: today, row: row),
        ),
        bottomNavigationBar: BottomActionBar(
          child: FilledButton.icon(
            style: somethingToPay ? quietButtonStyle(context) : null,
            onPressed: add,
            icon: const Icon(Icons.add),
            label: Text(t('Add bill', 'Magdagdag ng bill')),
          ),
        ),
      ),
    );
  }
}

/// Fades its [child] in from just above.
class _Arriving extends StatelessWidget {
  const _Arriving({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: motion(context, 450),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, -16 * (1 - t)),
        child: child,
      ),
    ),
    child: child,
  );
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
    // Newest first, like the bills.
    final years = {for (final bill in paid) bill.period.year};
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, Gap.lg),
        children: [
          HeroPanel(
            child: unpaid.isEmpty
                ? WithTrend(bills: bills, child: const AllPaidUp())
                : _UnpaidHero(bills: bills, unpaid: unpaid, today: today),
          ),
          _section(t('Unpaid bills', 'Mga hindi pa bayad'), [
            if (unpaid.isNotEmpty) (null, unpaid),
          ]),
          _section(t('Paid bills', 'Mga bayad na'), [
            for (final year in years)
              (
                // One year needs no heading: each bill names its own.
                years.length > 1 ? '$year' : null,
                [
                  for (final bill in paid)
                    if (bill.period.year == year) bill,
                ],
              ),
          ]),
        ],
      ),
    );
  }

  /// One card for each group, under its year if it has one.
  Widget _section(String title, List<(String?, List<Bill>)> groups) =>
      SmoothSize(
        child: groups.isEmpty
            ? const SizedBox(width: double.infinity)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Gap.xl),
                  SectionHeader(title),
                  for (final (i, (year, bills)) in groups.indexed) ...[
                    if (i > 0) const SizedBox(height: Gap.md),
                    if (year != null) _YearLabel(year),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final (i, bill) in bills.indexed) ...[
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

class _YearLabel extends StatelessWidget {
  const _YearLabel(this.year);

  final String year;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.sm),
    child: Semantics(
      header: true,
      child: Text(
        year,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _UnpaidHero extends StatelessWidget {
  const _UnpaidHero({
    required this.bills,
    required this.unpaid,
    required this.today,
  });

  final List<Bill> bills;

  final List<Bill> unpaid;
  final DateTime today;

  /// The earliest due date in words, or null when no bill has one.
  String? get _due {
    final dates = [for (final bill in unpaid) ?bill.dueDate]..sort();
    if (dates.isEmpty) return null;
    final date = dates.first;
    final isToday = DateUtils.isSameDay(date, today);
    final when = isToday ? t('today', 'ngayon') : formatDate(date);
    final what = unpaid.length == 1
        ? t('Due', 'Due')
        : t('Next due', 'Susunod na due');
    return t('$what $when', isToday ? '$what $when' : '$what sa $when');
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
        WithTrend(
          bills: bills,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Total unpaid', 'Kabuuang babayaran'),
                style: text.bodySmall,
              ),
              CountingAmount(total),
            ],
          ),
        ),
        if (overdue > 0) ...[
          const SizedBox(height: Gap.md),
          OverduePill(overdue),
        ] else if (due != null) ...[
          const SizedBox(height: Gap.sm),
          Text(due, style: text.titleMedium),
        ],
      ],
    );
  }
}
