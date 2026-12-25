import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';

/// Lets the user pick a month between the years of [first] and [last]. Null if
/// they cancel.
Future<DateTime?> showMonthDialog(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
}) => showDialog<DateTime>(
  context: context,
  builder: (_) => _MonthDialog(initial: initial, first: first, last: last),
);

class _MonthDialog extends StatefulWidget {
  const _MonthDialog({
    required this.initial,
    required this.first,
    required this.last,
  });

  final DateTime initial;
  final DateTime first;
  final DateTime last;

  @override
  State<_MonthDialog> createState() => _MonthDialogState();
}

class _MonthDialogState extends State<_MonthDialog> {
  late int _year = widget.initial.year;

  Widget _yearButton(String tooltip, IconData icon, int year) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon),
    onPressed: year < widget.first.year || year > widget.last.year
        ? null
        : () => setState(() => _year = year),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(Gap.md),
      title: const Text('Billing month'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _yearButton('Previous year', Icons.chevron_left, _year - 1),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$_year', style: theme.textTheme.titleLarge),
                  ),
                ),
              ),
              _yearButton('Next year', Icons.chevron_right, _year + 1),
            ],
          ),
          const SizedBox(height: Gap.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Gap.sm,
            runSpacing: Gap.xs,
            children: [
              for (final (i, name) in monthNames.indexed)
                ChoiceChip(
                  label: Text(name),
                  selected: widget.initial == DateTime(_year, i + 1),
                  onSelected: (_) =>
                      Navigator.pop(context, DateTime(_year, i + 1)),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  labelStyle: theme.textTheme.labelMedium,
                  backgroundColor: scheme.surfaceContainerLowest,
                  selectedColor: scheme.primaryContainer,
                  side: BorderSide(color: scheme.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Corner.sm),
                  ),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
