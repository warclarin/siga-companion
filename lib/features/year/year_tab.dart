import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/year_summary.dart';
import '../../providers.dart';
import 'year_view.dart';

/// What one account's bills came to in a year.
class YearTab extends ConsumerWidget {
  const YearTab({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
    value: ref.watch(usageSeriesForAccountProvider(accountId)),
    onRetry: () => ref.invalidate(billsProvider),
    errorMessage: 'Could not load your year.',
    builder: (bills) => YearView(
      bills: bills,
      builder: (year) => _sections(YearSummary.of(bills, year)),
    ),
  );

  List<Widget> _sections(YearSummary summary) => [
    HeroPanel(child: _Total(summary)),
    const SizedBox(height: Gap.md),
    AppCard(child: _Facts(summary)),
    if (summary.comparison case (:final months, :final change)) ...[
      const SizedBox(height: Gap.xl),
      YearComparison(
        lastYear: summary.year - 1,
        change: change,
        note: months == 1
            ? 'Compares the 1 month that has a bill in both years.'
            : 'Compares the $months months that have a bill in both years.',
      ),
    ],
    const SizedBox(height: Gap.xl),
    SectionHeader('Bills in ${summary.year}'),
    AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, month) in summary.months.indexed) ...[
            if (i > 0) const Divider(indent: Gap.md, endIndent: Gap.md),
            _Month(bill: month.bill, change: month.change),
          ],
        ],
      ),
    ),
  ];
}

class _Total extends StatelessWidget {
  const _Total(this.summary);

  final YearSummary summary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = summary.months.length;
    final missing = summary.missingMonths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Total for ${summary.year}', style: text.titleMedium),
        const SizedBox(height: Gap.sm),
        AmountText(formatPeso(summary.total)),
        const SizedBox(height: Gap.sm),
        Text(
          count == 1 ? '1 bill' : '$count bills, paid and unpaid together',
          style: text.titleMedium,
        ),
        if (missing > 0)
          Text(
            'Not a full year: $missing '
            '${missing == 1 ? 'month has' : 'months have'} no bill.',
          ),
      ],
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.summary);

  final YearSummary summary;

  @override
  Widget build(BuildContext context) {
    final strong = Theme.of(context).textTheme.titleMedium;
    final highest = summary.highest;
    return Column(
      spacing: Gap.md,
      children: [
        for (final (label, amount) in [
          ('Average per bill', summary.average),
          ('Highest: ${highest.periodLabel}', highest.amount),
        ])
          MergeSemantics(
            child: SpreadRow(
              Text(label),
              AmountText(formatPeso(amount), style: strong),
            ),
          ),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.bill, required this.change});

  final Bill bill;

  /// From the same month last year, if that has a bill.
  final AmountChange? change;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final lastYear = DateTime(bill.period.year - 1, bill.period.month);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.xs,
          children: [
            SpreadRow(
              Text(bill.periodLabel, style: text.titleMedium),
              AmountText(formatPeso(bill.amount), style: text.titleMedium),
            ),
            if (change case final change?)
              Text(
                describeChange(change, formatMonth(lastYear)),
                style: text.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
