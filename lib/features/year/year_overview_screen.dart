import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/year_summary.dart';
import '../../providers.dart';
import 'year_view.dart';

/// What the bills of all accounts together came to in a year.
class YearOverviewScreen extends ConsumerWidget {
  const YearOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Year overview')),
    body: AsyncView(
      value: ref.watch(accountsProvider),
      onRetry: () => ref.invalidate(accountsProvider),
      errorMessage: 'Your saved accounts could not be loaded.',
      builder: (accounts) => AsyncView(
        value: ref.watch(billsProvider),
        onRetry: () => ref.invalidate(billsProvider),
        errorMessage: 'Your saved bills could not be loaded.',
        builder: (bills) {
          final ids = {for (final account in accounts) account.id};
          return YearView(
            // A year with only bills of deleted accounts is not offered.
            bills: [
              for (final bill in bills)
                if (ids.contains(bill.accountId)) bill,
            ],
            builder: (year) =>
                _sections(YearOverview.of(accounts, bills, year)),
          );
        },
      ),
    ),
  );

  List<Widget> _sections(YearOverview overview) => [
    HeroPanel(child: _Total(overview)),
    if (overview.comparison case (:final bills, :final change)) ...[
      const SizedBox(height: Gap.xl),
      YearComparison(
        lastYear: overview.year - 1,
        change: change,
        note: bills == 1
            ? 'Compares 1 bill with the same account and month in '
                  '${overview.year - 1}.'
            : 'Compares $bills bills with the same accounts and months in '
                  '${overview.year - 1}.',
      ),
    ],
    const SizedBox(height: Gap.xl),
    SectionHeader('Accounts in ${overview.year}'),
    AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, account) in overview.accounts.indexed) ...[
            if (i > 0) const Divider(indent: Gap.md, endIndent: Gap.md),
            _Account(account, year: overview.year),
          ],
        ],
      ),
    ),
  ];
}

class _Total extends StatelessWidget {
  const _Total(this.overview);

  final YearOverview overview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bills = overview.bills;
    final accounts = overview.accountsWithBills;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Total for ${overview.year}', style: text.titleMedium),
        const SizedBox(height: Gap.sm),
        AmountText(formatPeso(overview.total)),
        const SizedBox(height: Gap.sm),
        Text(switch ((bills, accounts)) {
          (1, _) => '1 bill from 1 account',
          (_, 1) => '$bills bills from 1 account',
          _ => '$bills bills from $accounts accounts',
        }, style: text.titleMedium),
        const Text('Paid and unpaid bills together.'),
      ],
    );
  }
}

class _Account extends StatelessWidget {
  const _Account(this.account, {required this.year});

  final AccountYear account;
  final int year;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bills = account.bills;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.xs,
          children: [
            SpreadRow(
              Text(account.account.nickname, style: text.titleMedium),
              // "₱0.00" would look like a bill for nothing.
              bills == 0
                  ? const SizedBox.shrink()
                  : AmountText(
                      formatPeso(account.total),
                      style: text.titleMedium,
                    ),
            ),
            SpreadRow(
              Text(switch (bills) {
                0 => 'No bills in $year',
                1 => '1 bill',
                _ => '$bills bills',
              }, style: text.bodySmall),
              bills == 0 || account.percent == null
                  ? const SizedBox.shrink()
                  : Text(_share(account.percent!), style: text.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}

String _share(double percent) => percent > 0 && percent.round() == 0
    ? 'Under 1% of the total'
    : '${percent.round()}% of the total';
