import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';

/// The most months shown together.
const _most = 12;

/// Fewer would make a few wide bars.
const _fewest = 6;

int _monthNumber(DateTime date) => date.year * 12 + date.month - 1;

/// A column for each month, with the average across them. Tapping a month
/// shows its bill. Months without a kWh figure stay empty, so the distance
/// between columns is always the time between them.
class UsageChart extends StatefulWidget {
  const UsageChart({super.key, required this.bills});

  /// Oldest first, each with a kWh figure. Not empty.
  final List<Bill> bills;

  @override
  State<UsageChart> createState() => _UsageChartState();
}

class _UsageChartState extends State<UsageChart> {
  /// How many times [_most] months back.
  int _page = 0;

  /// The chosen bill's id. Without one, the latest month shown is chosen.
  String? _chosen;

  void _turn(int page) => setState(() {
    _page = page;
    _chosen = null;
  });

  @override
  Widget build(BuildContext context) {
    final bills = widget.bills;
    final oldest = _monthNumber(bills.first.period);
    final newest = _monthNumber(bills.last.period);
    final pages = (newest - oldest) ~/ _most + 1;
    final page = min(_page, pages - 1);
    final last = newest - page * _most;
    final count = pages > 1 ? _most : max(_fewest, newest - oldest + 1);
    final first = last - count + 1;
    final months = [
      for (var month = first; month <= last; month++)
        bills.where((b) => _monthNumber(b.period) == month).firstOrNull,
    ];
    final shown = [...months.nonNulls];
    final chosen =
        shown.where((b) => b.id == _chosen).firstOrNull ?? shown.lastOrNull;
    final range =
        '${formatMonth(DateTime(0, first + 1))} – '
        '${formatMonth(DateTime(0, last + 1))}';
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chosen == null)
          Text(
            t(
              'No kWh was added for these months.',
              'Walang inilagay na kWh para sa mga buwang ito.',
            ),
          )
        else
          _Details(chosen),
        const SizedBox(height: Gap.lg),
        _Columns(
          // Columns grow again for other months.
          key: ValueKey(page),
          firstMonth: first,
          months: months,
          chosen: chosen,
          onChoose: (bill) {
            if (bill.id == chosen?.id) return;
            HapticFeedback.selectionClick();
            setState(() => _chosen = bill.id);
          },
        ),
        const SizedBox(height: Gap.sm),
        if (pages > 1)
          Row(
            children: [
              IconButton(
                tooltip: t('Earlier months', 'Mas naunang mga buwan'),
                onPressed: page < pages - 1 ? () => _turn(page + 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  range,
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: t('Later months', 'Mas huling mga buwan'),
                onPressed: page > 0 ? () => _turn(page - 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          )
        else
          Text(range, style: text.bodySmall, textAlign: TextAlign.center),
      ],
    );
  }
}

double _average(Iterable<Bill> bills) =>
    bills.fold(0.0, (sum, b) => sum + b.kwh!) / bills.length;

/// The chosen month in numbers.
class _Details extends StatelessWidget {
  const _Details(this.bill);

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const aligned = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
    // A screen reader hears the same from each column.
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.xs,
        children: [
          SpreadRow(
            Text(bill.periodLabel, style: text.titleMedium),
            Text(formatKwh(bill.kwh!), style: text.titleMedium?.merge(aligned)),
          ),
          SpreadRow(
            Text(
              formatPeso(bill.amount),
              style: text.bodySmall?.merge(aligned),
            ),
            Text(switch (bill.costPerKwh) {
              final cost? => t(
                '${formatPeso(cost)} per kWh',
                '${formatPeso(cost)} kada kWh',
              ),
              // Keeps the chart in place while going through the months.
              null => '',
            }, style: text.bodySmall?.merge(aligned)),
          ),
        ],
      ),
    );
  }
}

class _Columns extends StatelessWidget {
  const _Columns({
    super.key,
    required this.firstMonth,
    required this.months,
    required this.chosen,
    required this.onChoose,
  });

  final int firstMonth;

  /// Null for a month without a kWh figure.
  final List<Bill?> months;
  final Bill? chosen;
  final ValueChanged<Bill> onChoose;

  static const _height = 160.0;

  /// The columns are too narrow to hit exactly, so the closest one counts.
  void _tap(double x, double width) {
    final at = x / width * months.length - 0.5;
    Bill? closest;
    var distance = double.infinity;
    for (final (i, bill) in months.indexed) {
      if (bill != null && (i - at).abs() < distance) {
        closest = bill;
        distance = (i - at).abs();
      }
    }
    if (closest != null) onChoose(closest);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = [...months.nonNulls];
    final highest = shown.map((b) => b.kwh!).fold(0.0, max);
    final average = shown.isEmpty ? 0.0 : _average(shown);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            // Each column already tells a screen reader everything.
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTapUp: (tap) => _tap(tap.localPosition.dx, box.maxWidth),
            child: Stack(
              children: [
                TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: motion(context, 500),
                  curve: Curves.easeOutCubic,
                  builder: (_, grown, _) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, bill) in months.indexed)
                        Expanded(
                          child: _Month(
                            number: firstMonth + i,
                            bill: bill,
                            height: _height,
                            share: bill == null || highest == 0
                                ? 0
                                : bill.kwh! / highest * grown,
                            isChosen: bill != null && bill.id == chosen?.id,
                          ),
                        ),
                    ],
                  ),
                ),
                if (shown.length > 1 && highest > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _height * (1 - average / highest),
                    child: CustomPaint(
                      size: const Size.fromHeight(1),
                      painter: _DashPainter(theme.colorScheme.onSurface),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (shown.length > 1) ...[
          const SizedBox(height: Gap.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: Gap.sm,
            children: [
              CustomPaint(
                size: const Size(20, 1),
                painter: _DashPainter(theme.colorScheme.onSurface),
              ),
              Flexible(
                child: Text(
                  t(
                    'Average ${formatKwh(average)}',
                    'Karaniwan ${formatKwh(average)}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.number,
    required this.bill,
    required this.height,
    required this.share,
    required this.isChosen,
  });

  final int number;
  final Bill? bill;
  final double height;
  final double share;
  final bool isChosen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bill = this.bill;
    final column = Column(
      children: [
        SizedBox(
          height: height,
          child: bill == null
              ? null
              : UsageBar(share: share, isChosen: isChosen),
        ),
        const SizedBox(height: Gap.xs),
        // The first letter is all that fits. The months are also written out
        // below the chart and, for the chosen one, above it.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Text(
            monthNames[number % 12][0],
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 12,
              fontWeight: isChosen ? FontWeight.w700 : null,
              color: isChosen
                  ? theme.colorScheme.onSurface
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    if (bill == null) return ExcludeSemantics(child: column);
    final cost = bill.costPerKwh;
    return Semantics(
      container: true,
      label: t(
        '${bill.periodLabel}: ${formatKwh(bill.kwh!)}. '
            'The bill was ${formatPeso(bill.amount)}'
            '${cost == null ? '' : ', about ${formatPeso(cost)} per kWh'}.',
        '${bill.periodLabel}: ${formatKwh(bill.kwh!)}. Ang bill ay ${formatPeso(bill.amount)}${cost == null ? '' : ', mga ${formatPeso(cost)} kada kWh'}.',
      ),
      excludeSemantics: true,
      child: column,
    );
  }
}

/// One column, standing on the bottom of the space it gets.
class UsageBar extends StatelessWidget {
  const UsageBar({super.key, required this.share, required this.isChosen});

  @visibleForTesting
  static const fillKey = ValueKey('usage-bar-fill');

  /// 0 to 1; anything outside is clamped.
  final double share;
  final bool isChosen;

  @override
  Widget build(BuildContext context) {
    final app = AppColors.of(context);
    return FractionallySizedBox(
      alignment: Alignment.bottomCenter,
      widthFactor: 0.64,
      heightFactor: share.clamp(0.0, 1.0),
      child: DecoratedBox(
        key: fillKey,
        decoration: BoxDecoration(
          color: isChosen ? app.bar : app.mutedBar,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(min(x + 4, size.width), 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
