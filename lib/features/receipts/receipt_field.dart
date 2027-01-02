import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import 'receipt_screen.dart';

/// The receipt of a bill in its form: a button to add a photo, or the photo.
class ReceiptField extends StatelessWidget {
  const ReceiptField({
    super.key,
    required this.name,
    required this.onAdd,
    required this.onRemove,
  });

  /// Empty without a photo.
  final String name;

  /// Also replaces the photo. Null while the form is busy.
  final VoidCallback? onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    if (name.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(t('Add receipt photo', 'Magdagdag ng litrato ng resibo')),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Receipt', 'Resibo'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: Gap.sm),
        Semantics(
          button: true,
          label: t('View receipt', 'Tingnan ang resibo'),
          child: Material(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Corner.md),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openReceipt(context, name),
              child: SizedBox(
                width: 120,
                height: 120,
                child: ReceiptPhoto(
                  name,
                  fit: BoxFit.cover,
                  width: 480,
                  missing: Icon(
                    Icons.broken_image_outlined,
                    color: scheme.onSurfaceVariant,
                    semanticLabel: t(
                      'The photo is missing',
                      'Nawawala ang litrato',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Wrap(
          children: [
            TextButton(
              onPressed: () => openReceipt(context, name),
              child: Text(t('View photo', 'Tingnan ang litrato')),
            ),
            TextButton(
              onPressed: onAdd,
              child: Text(t('Replace photo', 'Palitan ang litrato')),
            ),
            TextButton(
              onPressed: onRemove,
              child: Text(t('Remove photo', 'Alisin ang litrato')),
            ),
          ],
        ),
      ],
    );
  }
}
