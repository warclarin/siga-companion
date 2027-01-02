import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../providers.dart';
import 'next_bill_card.dart';
import 'usage_chart.dart';

/// One account's kWh over time.
class UsageTab extends ConsumerWidget {
  const UsageTab({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView(
    value: ref.watch(usageSeriesForAccountProvider(accountId)),
    onRetry: () => ref.invalidate(billsProvider),
    errorMessage: 'Could not load your usage.',
    builder: (bills) {
      final measured = [
        for (final bill in bills)
          if (bill.kwh != null) bill,
      ];
      if (measured.isEmpty) {
        return const Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: Icons.bar_chart,
              title: 'No usage yet',
              message:
                  'Add the kWh from your bill, and each month will show here '
                  'so you can see your usage go up or down.',
            ),
          ),
        );
      }
      final missing = bills.length - measured.length;
      // Not a ListView: that would forget the chosen month when the
      // chart scrolls out of view.
      return SingleChildScrollView(
        padding: const EdgeInsets.all(Gap.md) + MediaQuery.paddingOf(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HeroPanel(
              child: _Latest(
                latest: measured.last,
                previous: measured.length > 1
                    ? measured[measured.length - 2]
                    : null,
              ),
            ),
            NextBillCard(bills: bills),
            if (missing > 0) ...[
              const SizedBox(height: Gap.md),
              _MissingKwh(count: missing),
            ],
            const SizedBox(height: Gap.xl),
            const SectionHeader(
              'Usage by month',
              subtitle:
                  'The cost per kWh is a rough figure: the whole bill divided '
                  "by its kWh. It is not your utility's rate.",
            ),
            AppCard(child: UsageChart(bills: measured)),
          ],
        ),
      );
    },
  );
}

class _Latest extends StatelessWidget {
  const _Latest({required this.latest, required this.previous});

  final Bill latest;
  final Bill? previous;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Usage in ${latest.periodLabel}', style: text.titleMedium),
        const SizedBox(height: Gap.sm),
        AmountText(formatKwh(latest.kwh!)),
        const SizedBox(height: Gap.md),
        if (previous case final previous?)
          _Trend(
            now: latest.kwh!,
            before: previous.kwh!,
            month: previous.periodLabel,
          )
        else
          Text(
            'Nothing to compare with yet. Add the kWh of another month to '
            'see the change.',
            style: text.bodyMedium,
          ),
      ],
    );
  }
}

/// The change since the last month that has a kWh figure.
class _Trend extends StatelessWidget {
  const _Trend({required this.now, required this.before, required this.month});

  final double now;
  final double before;
  final String month;

  @override
  Widget build(BuildContext context) {
    final change = now - before;
    final size = formatKwh(change.abs());
    final difference = '$size ${change > 0 ? 'more' : 'less'}';
    final percent = before > 0 ? (change / before * 100).round() : null;
    final (icon, message) = switch (percent) {
      _ when size == formatKwh(0) => (Icons.drag_handle, 'Same as $month'),
      null => (
        Icons.arrow_upward,
        '$difference than $month, which had ${formatKwh(0)}',
      ),
      > -5 && < 5 => (
        Icons.drag_handle,
        'About the same as $month ($difference)',
      ),
      _ => (
        change > 0 ? Icons.arrow_upward : Icons.arrow_downward,
        '$difference than $month (${change > 0 ? '+' : ''}$percent%)',
      ),
    };
    // Half as much again, unless that is only a few kWh.
    final isSpike = change >= 20 && change >= before / 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gap.md,
      children: [
        if (isSpike)
          const StatusPill(
            label: 'Big increase',
            icon: Icons.warning_amber_rounded,
            tone: Tone.danger,
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Gap.sm,
          children: [
            Icon(icon, applyTextScaling: true),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MissingKwh extends StatelessWidget {
  const _MissingKwh({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Gap.md),
    child: Text(
      count == 1
          ? '1 bill has no kWh, so it is not shown here.'
          : '$count bills have no kWh, so they are not shown here.',
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );
}
