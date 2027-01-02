import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/year_summary.dart';

/// One year at a time, with arrows to step through the years that have a bill.
class YearView extends StatefulWidget {
  const YearView({super.key, required this.bills, required this.builder});

  final List<Bill> bills;

  /// What to show for a year, which always has a bill.
  final List<Widget> Function(int year) builder;

  @override
  State<YearView> createState() => _YearViewState();
}

class _YearViewState extends State<YearView> {
  /// Null until the user picks one.
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    final years = yearsWithBills(widget.bills);
    if (years.isEmpty) return const _NoBills();
    // The chosen year is gone once its last bill is deleted.
    final year = years.contains(_chosen) ? _chosen! : years.last;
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
          ...widget.builder(year),
        ],
      ),
    );
  }
}

class _NoBills extends StatelessWidget {
  const _NoBills();

  @override
  Widget build(BuildContext context) => const Center(
    child: SingleChildScrollView(
      child: EmptyState(
        icon: Icons.calendar_month_outlined,
        title: 'No bills yet',
        message:
            'Add your bills, and their total for each year will show '
            'here.',
      ),
    ),
  );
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

/// How a year compares with the one before, in its own section.
class YearComparison extends StatelessWidget {
  const YearComparison({
    super.key,
    required this.lastYear,
    required this.change,
    required this.note,
  });

  final int lastYear;
  final AmountChange change;

  /// Says what is compared.
  final String note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Compared with $lastYear'),
        AppCard(
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gap.xs,
              children: [
                Text(
                  describeChange(change, 'in $lastYear'),
                  style: text.titleMedium,
                ),
                Text(note, style: text.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "₱200.00 more than Dec 2025 (+10%)".
String describeChange(AmountChange change, String before) {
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
