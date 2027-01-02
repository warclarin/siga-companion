import 'package:material_ui/material_ui.dart';

import '../language.dart';
import '../theme.dart';

/// Looks like a text field, but opens a picker.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
    this.clearTooltip,
    this.helperText,
  });

  final String label;
  final String? value;

  /// Null while it cannot be changed.
  final VoidCallback? onTap;

  /// Null when a value is required.
  final VoidCallback? onClear;

  /// "Clear" and the label, unless given.
  final String? clearTooltip;
  final String? helperText;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Corner.md),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 3,
          suffixIcon: value == null || onClear == null
              ? const Icon(Icons.calendar_today_outlined)
              : IconButton(
                  tooltip:
                      clearTooltip ??
                      t(
                        'Clear ${label.toLowerCase()}',
                        'Alisin ang ${label.toLowerCase()}',
                      ),
                  icon: const Icon(Icons.close),
                  onPressed: onClear,
                ),
        ),
        child: Text(value ?? ''),
      ),
    ),
  );
}
