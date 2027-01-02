import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';

/// One bill in the list. Tapping it edits it.
class BillRow extends StatelessWidget {
  const BillRow({
    super.key,
    required this.bill,
    required this.overdue,
    required this.onEdit,
    required this.onPay,
    required this.onSetPaid,
    required this.onDelete,
    this.onShare,
    this.onAddReference,
    this.onViewReceipt,
  });

  final Bill bill;
  final bool overdue;
  final VoidCallback onEdit;
  final VoidCallback onPay;
  final ValueChanged<bool> onSetPaid;
  final VoidCallback onDelete;

  /// Null leaves "Share" out of the menu.
  final VoidCallback? onShare;

  /// Offers to add the payment's reference number. Null leaves the offer out.
  final VoidCallback? onAddReference;

  /// Null for a bill without a photo of its receipt.
  final VoidCallback? onViewReceipt;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: onEdit,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: Gap.md,
                      top: Gap.md,
                      bottom: Gap.md,
                    ),
                    child: _BillSummary(bill: bill, overdue: overdue),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: Gap.xs),
            child: PopupMenuButton<VoidCallback>(
              tooltip: t(
                'Options for ${bill.periodLabel}',
                'Mga opsyon para sa ${bill.periodLabel}',
              ),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                if (bill.paid)
                  PopupMenuItem(
                    value: () => onSetPaid(false),
                    child: Text(
                      t('Mark as unpaid', 'Markahang hindi pa bayad'),
                    ),
                  ),
                if (onShare case final onShare?)
                  PopupMenuItem(
                    value: onShare,
                    child: Text(t('Share', 'Ibahagi')),
                  ),
                PopupMenuItem(
                  value: onDelete,
                  child: Text(t('Delete', 'Burahin')),
                ),
              ],
            ),
          ),
        ],
      ),
      if (onAddReference != null || onViewReceipt != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xs, 0, Gap.md, Gap.sm),
          child: Wrap(
            children: [
              if (onViewReceipt != null)
                TextButton.icon(
                  onPressed: onViewReceipt,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(t('Receipt', 'Resibo')),
                ),
              if (onAddReference != null)
                TextButton.icon(
                  onPressed: onAddReference,
                  icon: const Icon(Icons.add),
                  label: Text(
                    t('Add reference number', 'Magdagdag ng reference number'),
                  ),
                ),
            ],
          ),
        ),
      if (!bill.paid)
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.md),
          child: _UnpaidActions(
            onPay: onPay,
            onMarkPaid: () => onSetPaid(true),
          ),
        ),
    ],
  );
}

/// Side by side, or stacked when large text needs the room.
class _UnpaidActions extends StatelessWidget {
  const _UnpaidActions({required this.onPay, required this.onMarkPaid});

  final VoidCallback onPay;
  final VoidCallback onMarkPaid;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(64, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
    final pay = FilledButton(
      style: style,
      onPressed: onPay,
      child: Text(t('Pay bill', 'Magbayad'), textAlign: TextAlign.center),
    );
    final markPaid = FilledButton(
      style: quietButtonStyle(context).merge(style),
      onPressed: onMarkPaid,
      child: Text(
        t('Mark as paid', 'Markahang bayad na'),
        textAlign: TextAlign.center,
      ),
    );
    return MediaQuery.textScalerOf(context).scale(16) > 20
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gap.sm,
            children: [pay, markPaid],
          )
        : Row(
            spacing: Gap.sm,
            children: [
              Expanded(child: markPaid),
              Expanded(child: pay),
            ],
          );
  }
}

class _BillSummary extends StatelessWidget {
  const _BillSummary({required this.bill, required this.overdue});

  final Bill bill;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final facts = [
      if (bill.paid)
        if (bill.paidDate case final date?)
          t('Paid ${formatDate(date)}', 'Binayaran noong ${formatDate(date)}')
        else
          t('Paid', 'Bayad na'),
      if (bill.paid && bill.reference.isNotEmpty) 'Ref. ${bill.reference}',
      if (!bill.paid)
        if (bill.dueDate case final date?)
          t('Due ${formatDate(date)}', 'Due sa ${formatDate(date)}'),
      if (bill.kwh case final kwh?) formatKwh(kwh),
      if (bill.note.isNotEmpty) bill.note,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpreadRow(
          Text(bill.periodLabel, style: text.titleMedium),
          AmountText(formatPeso(bill.amount), style: text.titleMedium),
        ),
        const SizedBox(height: Gap.sm),
        SpreadRow(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final fact in facts) Text(fact, style: text.bodySmall),
            ],
          ),
          // Paid bills are under their own heading, and say when.
          bill.paid ? const SizedBox.shrink() : _statusPill,
        ),
      ],
    );
  }

  StatusPill get _statusPill => overdue
      ? StatusPill(
          label: t('Overdue', 'Overdue'),
          icon: Icons.error_outline,
          tone: Tone.danger,
        )
      : StatusPill(
          label: t('Unpaid', 'Hindi pa bayad'),
          icon: Icons.schedule,
          tone: Tone.due,
        );
}
