import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';

/// Lets the user pick a day of the month, 1 to 31. Null if they cancel.
Future<int?> showDayDialog(BuildContext context, {int? initial}) =>
    showDialog<int>(
      context: context,
      builder: (_) => _DayDialog(initial: initial),
    );

const _columns = 5;
const _days = 31;

class _DayDialog extends StatelessWidget {
  const _DayDialog({required this.initial});

  final int? initial;

  Widget _day(BuildContext context, int day) {
    final scheme = Theme.of(context).colorScheme;
    final selected = day == initial;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: TextButton(
          onPressed: () => Navigator.pop(context, day),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
            foregroundColor: selected ? scheme.onPrimary : scheme.onSurface,
            backgroundColor: selected ? scheme.primary : null,
            side: selected ? null : BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Corner.sm),
            ),
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text('$day')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    insetPadding: const EdgeInsets.all(Gap.md),
    title: Text(t('Reading day', 'Araw ng pagbasa ng metro')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var first = 1; first <= _days; first += _columns)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Row(
              spacing: Gap.sm,
              children: [
                for (var day = first; day < first + _columns; day++)
                  Expanded(
                    child: day <= _days ? _day(context, day) : const SizedBox(),
                  ),
              ],
            ),
          ),
        const SizedBox(height: Gap.xs),
        Text(
          t(
            'If a month is shorter, its last day is used.',
            'Kung mas maikli ang buwan, ang huling araw nito ang gagamitin.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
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
