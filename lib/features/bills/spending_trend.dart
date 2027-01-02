import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';

/// What the bills of one month came to.
typedef MonthTotal = ({DateTime month, double total});

int _monthNumber(DateTime date) => date.year * 12 + date.month;

/// The latest [months] months, oldest first. A month in which one of the
/// accounts has no bill is left out, as its total would look like a drop.
List<MonthTotal> monthlyTotals(List<Bill> bills, {int months = 6}) {
  if (bills.isEmpty) return const [];
  final latest = bills.map((b) => _monthNumber(b.period)).reduce(max);
  final recent = [
    for (final bill in bills)
      if (_monthNumber(bill.period) > latest - months) bill,
  ];
  final accounts = {for (final bill in recent) bill.accountId};
  final periods = {for (final bill in recent) bill.period}.toList()..sort();
  return [
    for (final period in periods)
      if (recent.where((b) => b.period == period).toList() case final of
          when of.length == accounts.length)
        (month: period, total: of.fold(0.0, (sum, b) => sum + b.amount)),
  ];
}

/// Puts a small line of the last months' bills beside [child] in a
/// [HeroPanel], if there are enough months and there is room for it.
class WithTrend extends StatelessWidget {
  const WithTrend({super.key, required this.bills, required this.child});

  final List<Bill> bills;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final totals = monthlyTotals(bills);
    // Two months are a comparison, not a trend.
    final show =
        totals.length >= 3 &&
        MediaQuery.textScalerOf(context).scale(16) <= 20 &&
        MediaQuery.sizeOf(context).width >= 340;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: child),
        if (show) ...[const SizedBox(width: Gap.md), SpendingTrend(totals)],
      ],
    );
  }
}

class SpendingTrend extends StatelessWidget {
  const SpendingTrend(this.totals, {super.key});

  /// At least two, oldest first.
  final List<MonthTotal> totals;

  @override
  Widget build(BuildContext context) {
    final first = totals.first;
    final last = totals.last;
    final color = AppColors.of(context).onHero;
    return Semantics(
      label: t(
        'Monthly bills went from ${formatPeso(first.total)} in '
            '${formatMonth(first.month)} to ${formatPeso(last.total)} in '
            '${formatMonth(last.month)}.',
        'Ang buwanang bill ay ${formatPeso(first.total)} noong ${formatMonth(first.month)} at ${formatPeso(last.total)} noong ${formatMonth(last.month)}.',
      ),
      excludeSemantics: true,
      child: SizedBox(
        width: 96,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomPaint(
              size: const Size(96, 44),
              painter: _TrendPainter(totals, color),
            ),
            const SizedBox(height: Gap.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final month in [first.month, last.month])
                  Text(
                    monthNames[month.month - 1],
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(fontSize: 12),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.totals, this.color);

  final List<MonthTotal> totals;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = 5.0;
    final amounts = [for (final t in totals) t.total];
    final lowest = amounts.reduce(min);
    final range = amounts.reduce(max) - lowest;
    final start = _monthNumber(totals.first.month);
    final span = _monthNumber(totals.last.month) - start;
    final points = [
      for (final t in totals)
        Offset(
          edge +
              (size.width - 2 * edge) * (_monthNumber(t.month) - start) / span,
          // Equal months make a flat line through the middle.
          size.height -
              edge -
              (size.height - 2 * edge) *
                  (range == 0 ? 0.5 : (t.total - lowest) / range),
        ),
    ];
    final line = Path()..addPolygon(points, false);
    final area = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas
      ..drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(points.last, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.totals != totals || old.color != color;
}
