import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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

const _columns = 4;

class _MonthDialogState extends State<_MonthDialog> {
  late int _year = widget.initial.year;

  Widget _yearButton(String tooltip, IconData icon, int year) => IconButton(
    tooltip: tooltip,
    icon: Icon(icon),
    onPressed: year < widget.first.year || year > widget.last.year
        ? null
        : () => setState(() => _year = year),
  );

  Widget _month(DateTime month) {
    final scheme = Theme.of(context).colorScheme;
    final selected = month == widget.initial;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: TextButton(
          onPressed: () => Navigator.pop(context, month),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
            foregroundColor: selected ? scheme.onPrimary : scheme.onSurface,
            backgroundColor: selected ? scheme.primary : null,
            side: selected ? null : BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Corner.sm),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(monthNames[month.month - 1]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.all(Gap.md),
      title: Text(t('Billing month', 'Buwan ng bill')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _yearButton(
                t('Previous year', 'Nakaraang taon'),
                Icons.chevron_left,
                _year - 1,
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$_year', style: theme.textTheme.titleLarge),
                  ),
                ),
              ),
              _yearButton(
                t('Next year', 'Susunod na taon'),
                Icons.chevron_right,
                _year + 1,
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          for (var first = 0; first < monthNames.length; first += _columns)
            Padding(
              padding: const EdgeInsets.only(top: Gap.sm),
              child: Row(
                spacing: Gap.sm,
                children: [
                  for (var i = first; i < first + _columns; i++)
                    Expanded(child: _month(DateTime(_year, i + 1))),
                ],
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', 'Kanselahin')),
        ),
      ],
    );
  }
}
