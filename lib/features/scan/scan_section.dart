import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';

/// The button that reads a paper bill, and what came of it.
class ScanSection extends StatelessWidget {
  const ScanSection({
    super.key,
    required this.reading,
    required this.onScan,
    this.note,
  });

  final bool reading;

  /// Null while the form is busy.
  final VoidCallback? onScan;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = Tone.accent.resolve(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.md,
      children: [
        FilledButton.icon(
          style: quietButtonStyle(context),
          onPressed: onScan,
          icon: const Icon(Icons.document_scanner_outlined),
          label: Text(
            reading
                ? t('Reading the bill…', 'Binabasa ang bill…')
                : t('Scan bill', 'I-scan ang bill'),
          ),
        ),
        if (note case final note?)
          Container(
            padding: const EdgeInsets.all(Gap.md),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(Corner.md),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: foreground),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(note, style: TextStyle(color: foreground)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
