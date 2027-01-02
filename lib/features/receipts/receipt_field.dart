import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import 'receipt_screen.dart';

/// A photo in the form of a bill: a button to add it, or the photo itself.
class ReceiptField extends StatelessWidget {
  const ReceiptField({
    super.key,
    required this.title,
    required this.addLabel,
    required this.name,
    required this.onAdd,
    required this.onRemove,
  });

  /// What it is a photo of.
  final String title;
  final String addLabel;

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
          label: Text(addLabel),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: Gap.sm),
        Semantics(
          button: true,
          label: 'View ${title.toLowerCase()}',
          child: Material(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Corner.md),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openPhoto(context, name, title: title),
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
                    semanticLabel: 'The photo is missing',
                  ),
                ),
              ),
            ),
          ),
        ),
        Wrap(
          children: [
            TextButton(
              onPressed: () => openPhoto(context, name, title: title),
              child: const Text('View photo'),
            ),
            TextButton(onPressed: onAdd, child: const Text('Replace photo')),
            TextButton(onPressed: onRemove, child: const Text('Remove photo')),
          ],
        ),
      ],
    );
  }
}
