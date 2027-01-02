import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/year_summary.dart';
import '../../providers.dart';

/// What one account's bills came to in a year.
class YearTab extends ConsumerWidget {
  const YearTab({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
    value: ref.watch(usageSeriesForAccountProvider(accountId)),
    onRetry: () => ref.invalidate(billsProvider),
    errorMessage: 'Could not load your year.',
    builder: (bills) => bills.isEmpty
        ? const Center(
            child: SingleChildScrollView(
              child: EmptyState(
                icon: Icons.calendar_month_outlined,
                title: 'No bills yet',
                message:
                    'Add your bills, and their total for each year will show '
                    'here.',
              ),
            ),
          )
        : _Year(bills: bills),
  );
}

class _Year extends StatefulWidget {
  const _Year({required this.bills});

  /// Not empty.
  final List<Bill> bills;

  @override
  State<_Year> createState() => _YearState();
}

class _YearState extends State<_Year> {
  /// Null until the user picks one.
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    final years = yearsWithBills(widget.bills);
    // The chosen year is gone once its last bill is deleted.
    final year = years.contains(_chosen) ? _chosen! : years.last;
    final summary = YearSummary.of(widget.bills, year);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.md) + MediaQuery.paddingOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (years.length > 1) ...[
            _YearPicker(
              years: years,
              year: year,
              onChoose: (year) => setState(() => _chosen = year),
            ),
            const SizedBox(height: Gap.sm),
          ],
          HeroPanel(child: _Total(summary)),
          const SizedBox(height: Gap.md),
          AppCard(child: _Facts(summary)),
          if (summary.comparison case final comparison?) ...[
            const SizedBox(height: Gap.xl),
            SectionHeader('Compared with ${year - 1}'),
            AppCard(
              child: _Comparison(
                lastYear: year - 1,
                months: comparison.months,
                change: comparison.change,
              ),
            ),
          ],
          const SizedBox(height: Gap.xl),
          SectionHeader('Bills in $year'),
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
        ],
      ),
    );
  }
}

/// Steps through the years that have a bill.
class _YearPicker extends StatelessWidget {
  const _YearPicker({
    required this.years,
    required this.year,
    required this.onChoose,
  });

  /// Oldest first.
  final List<int> years;
  final int year;
  final ValueChanged<int> onChoose;

  Widget _button(String tooltip, IconData icon, int index) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon),
    onPressed: index < 0 || index >= years.length
        ? null
        : () => onChoose(years[index]),
  );

  @override
  Widget build(BuildContext context) {
    final index = years.indexOf(year);
    return Row(
      children: [
        _button('Earlier year', Icons.chevron_left, index - 1),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              '$year',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
        ),
        _button('Later year', Icons.chevron_right, index + 1),
      ],
    );
  }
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

class _Comparison extends StatelessWidget {
  const _Comparison({
    required this.lastYear,
    required this.months,
    required this.change,
  });

  final int lastYear;
  final int months;
  final AmountChange change;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.xs,
        children: [
          Text(_describe(change, 'in $lastYear'), style: text.titleMedium),
          Text(
            months == 1
                ? 'Compares the 1 month that has a bill in both years.'
                : 'Compares the $months months that have a bill in both years.',
            style: text.bodySmall,
          ),
        ],
      ),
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
                _describe(change, formatMonth(lastYear)),
                style: text.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

/// "₱200.00 more than Dec 2025 (+10%)".
String _describe(AmountChange change, String before) {
  final size = formatPeso(change.difference.abs());
  if (size == formatPeso(0)) return 'Same as $before';
  final more = change.difference > 0;
  final percent = switch (change.percent?.round()) {
    null => '',
    0 => ' (under 1%)',
    final percent => ' (${more ? '+' : ''}$percent%)',
  };
  return '$size ${more ? 'more' : 'less'} than $before$percent';
}
