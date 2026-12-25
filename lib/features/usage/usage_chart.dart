import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';

/// One bar per month, oldest first. Long histories start with the latest
/// [_recent] months, so this month is never far away.
class UsageChart extends StatefulWidget {
  const UsageChart({super.key, required this.bills});

  /// Oldest first, each with a kWh figure.
  final List<Bill> bills;

  @override
  State<UsageChart> createState() => _UsageChartState();
}

const _recent = 12;

class _UsageChartState extends State<UsageChart> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final bills = widget.bills;
    final earlier = bills.length - _recent;
    final shown = _showAll || earlier <= 0 ? bills : bills.sublist(earlier);
    final highest = shown.map((b) => b.kwh!).fold(0.0, max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.lg,
      children: [
        // On top, because that is where the earlier months appear.
        if (earlier > 0)
          TextButton(
            onPressed: () => setState(() => _showAll = !_showAll),
            child: Text(
              _showAll
                  ? 'Show only the latest $_recent'
                  : 'Show $earlier earlier month${earlier == 1 ? '' : 's'}',
              textAlign: TextAlign.center,
            ),
          ),
        for (final bill in shown) _Month(bill: bill, highest: highest),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.bill, required this.highest});

  final Bill bill;
  final double highest;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const aligned = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
    final kwh = formatKwh(bill.kwh!);
    final amount = formatPeso(bill.amount);
    final cost = switch (bill.costPerKwh) {
      final cost? => '${formatPeso(cost)} per kWh',
      null => null,
    };
    return Semantics(
      container: true,
      label:
          '${bill.periodLabel}: $kwh. The bill was $amount'
          '${cost == null ? '' : ', about $cost'}.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.xs,
        children: [
          SpreadRow(
            Text(bill.periodLabel, style: text.titleMedium),
            Text(kwh, style: text.titleMedium?.merge(aligned)),
          ),
          UsageBar(share: highest > 0 ? bill.kwh! / highest : 0),
          SpreadRow(
            Text(amount, style: text.bodySmall?.merge(aligned)),
            cost == null
                ? const SizedBox.shrink()
                : Text(cost, style: text.bodySmall?.merge(aligned)),
          ),
        ],
      ),
    );
  }
}

/// Decorative: the kWh is always written out above it.
class UsageBar extends StatelessWidget {
  const UsageBar({super.key, required this.share});

  @visibleForTesting
  static const fillKey = ValueKey('usage-bar-fill');

  /// 0 to 1; anything outside is clamped.
  final double share;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const end = BorderRadiusDirectional.horizontal(end: Radius.circular(4));
    return Container(
      height: 12,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: end,
      ),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: share.clamp(0.0, 1.0),
        heightFactor: 1,
        child: DecoratedBox(
          key: fillKey,
          decoration: BoxDecoration(color: colors.primary, borderRadius: end),
        ),
      ),
    );
  }
}
