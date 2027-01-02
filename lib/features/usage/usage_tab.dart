import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
    errorMessage: t(
      'Could not load your usage.',
      'Hindi ma-load ang konsumo mo.',
    ),
    builder: (bills) {
      final measured = [
        for (final bill in bills)
          if (bill.kwh != null) bill,
      ];
      if (measured.isEmpty) {
        return Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: Icons.bar_chart,
              title: t('No usage yet', 'Wala pang konsumo'),
              message: t(
                'Add the kWh from your bill, and each month will show here '
                    'so you can see your usage go up or down.',
                'Ilagay ang kWh mula sa bill mo, at lalabas dito ang bawat buwan para makita mo kung tumataas o bumababa ang konsumo mo.',
              ),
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
            SectionHeader(
              t('Usage by month', 'Konsumo bawat buwan'),
              subtitle: t(
                'The cost per kWh is a rough figure: the whole bill divided '
                    "by its kWh. It is not your utility's rate.",
                'Tantiya lang ang presyo kada kWh: ang buong bill na hinati sa kWh nito. Hindi ito ang opisyal na singil ng kooperatiba.',
              ),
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
        Text(
          t(
            'Usage in ${latest.periodLabel}',
            'Konsumo noong ${latest.periodLabel}',
          ),
          style: text.titleMedium,
        ),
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
            t(
              'Nothing to compare with yet. Add the kWh of another month to '
                  'see the change.',
              'Wala pang maihahambing. Ilagay ang kWh ng isa pang buwan para makita ang pagbabago.',
            ),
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
    final difference = change > 0
        ? t('$size more', 'Mas mataas nang $size')
        : t('$size less', 'Mas mababa nang $size');
    final percent = before > 0 ? (change / before * 100).round() : null;
    final (icon, message) = switch (percent) {
      _ when size == formatKwh(0) => (
        Icons.drag_handle,
        t('Same as $month', 'Kapareho ng $month'),
      ),
      null => (
        Icons.arrow_upward,
        t(
          '$difference than $month, which had ${formatKwh(0)}',
          '$difference kaysa $month, na may ${formatKwh(0)}',
        ),
      ),
      > -5 && < 5 => (
        Icons.drag_handle,
        t(
          'About the same as $month ($difference)',
          'Halos kapareho ng $month ($difference)',
        ),
      ),
      _ => (
        change > 0 ? Icons.arrow_upward : Icons.arrow_downward,
        t(
          '$difference than $month (${change > 0 ? '+' : ''}$percent%)',
          '$difference kaysa $month (${change > 0 ? '+' : ''}$percent%)',
        ),
      ),
    };
    // Half as much again, unless that is only a few kWh.
    final isSpike = change >= 20 && change >= before / 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gap.md,
      children: [
        if (isSpike)
          StatusPill(
            label: t('Big increase', 'Malaking pagtaas'),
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
          ? t(
              '1 bill has no kWh, so it is not shown here.',
              'May 1 bill na walang kWh, kaya hindi ito ipinapakita rito.',
            )
          : t(
              '$count bills have no kWh, so they are not shown here.',
              'May $count bill na walang kWh, kaya hindi ipinapakita ang mga ito rito.',
            ),
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );
}
