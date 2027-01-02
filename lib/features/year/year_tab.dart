import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
    errorMessage: t('Could not load your year.', 'Hindi ma-load ang taon mo.'),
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
            ? t(
                'Compares the 1 month that has a bill in both years.',
                'Inihahambing ang 1 buwan na may bill sa parehong taon.',
              )
            : t(
                'Compares the $months months that have a bill in both years.',
                'Inihahambing ang $months buwan na may bill sa parehong taon.',
              ),
      ),
    ],
    const SizedBox(height: Gap.xl),
    SectionHeader(
      t('Bills in ${summary.year}', 'Mga bill noong ${summary.year}'),
    ),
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
        Text(
          t('Total for ${summary.year}', 'Kabuuan para sa ${summary.year}'),
          style: text.titleMedium,
        ),
        const SizedBox(height: Gap.sm),
        AmountText(formatPeso(summary.total)),
        const SizedBox(height: Gap.sm),
        Text(
          count == 1
              ? '1 bill'
              : t(
                  '$count bills, paid and unpaid together',
                  '$count bill, kasama ang bayad at hindi pa',
                ),
          style: text.titleMedium,
        ),
        if (missing > 0)
          Text(
            t(
              'Not a full year: $missing '
                  '${missing == 1 ? 'month has' : 'months have'} no bill.',
              'Hindi buong taon: $missing buwan ang walang bill.',
            ),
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
          (t('Average per bill', 'Karaniwan bawat bill'), summary.average),
          (
            t(
              'Highest: ${highest.periodLabel}',
              'Pinakamataas: ${highest.periodLabel}',
            ),
            highest.amount,
          ),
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
