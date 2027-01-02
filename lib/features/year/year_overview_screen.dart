import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
    appBar: AppBar(title: Text(t('Year overview', 'Buod ng taon'))),
    body: AsyncView(
      value: ref.watch(accountsProvider),
      onRetry: () => ref.invalidate(accountsProvider),
      errorMessage: t(
        'Your saved accounts could not be loaded.',
        'Hindi ma-load ang mga naka-save mong account.',
      ),
      builder: (accounts) => AsyncView(
        value: ref.watch(billsProvider),
        onRetry: () => ref.invalidate(billsProvider),
        errorMessage: t(
          'Your saved bills could not be loaded.',
          'Hindi ma-load ang mga naka-save mong bill.',
        ),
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
            ? t(
                'Compares 1 bill with the same account and month in '
                    '${overview.year - 1}.',
                'Inihahambing ang 1 bill sa parehong account at buwan noong ${overview.year - 1}.',
              )
            : t(
                'Compares $bills bills with the same accounts and months in '
                    '${overview.year - 1}.',
                'Inihahambing ang $bills bill sa parehong mga account at buwan noong ${overview.year - 1}.',
              ),
      ),
    ],
    const SizedBox(height: Gap.xl),
    SectionHeader(
      t('Accounts in ${overview.year}', 'Mga account noong ${overview.year}'),
    ),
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
        Text(
          t('Total for ${overview.year}', 'Kabuuan para sa ${overview.year}'),
          style: text.titleMedium,
        ),
        const SizedBox(height: Gap.sm),
        AmountText(formatPeso(overview.total)),
        const SizedBox(height: Gap.sm),
        Text(switch ((bills, accounts)) {
          (1, _) => t('1 bill from 1 account', '1 bill mula sa 1 account'),
          (_, 1) => t(
            '$bills bills from 1 account',
            '$bills bill mula sa 1 account',
          ),
          _ => t(
            '$bills bills from $accounts accounts',
            '$bills bill mula sa $accounts account',
          ),
        }, style: text.titleMedium),
        Text(
          t(
            'Paid and unpaid bills together.',
            'Kasama ang bayad at hindi pa bayad.',
          ),
        ),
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
                0 => t('No bills in $year', 'Walang bill noong $year'),
                1 => '1 bill',
                _ => t('$bills bills', '$bills bill'),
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
    ? t('Under 1% of the total', 'Wala pang 1% ng kabuuan')
    : t('${percent.round()}% of the total', '${percent.round()}% ng kabuuan');
