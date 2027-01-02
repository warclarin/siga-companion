import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../providers.dart';
import 'photo_picker.dart';

enum _Source { camera, gallery, lost }

/// Asks for a photo and hands it to [use], then deletes it. False if the user
/// changed their mind. Throws if the camera or gallery did not open.
Future<bool> withPhoto(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required PhotoUse purpose,
  required Future<void> Function(String path) use,
}) async {
  final picker = ref.read(photoPickerProvider);
  final lost = await picker.lost();
  if (!context.mounted) return false;
  final source = await showModalBottomSheet<_Source>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _Sources(title: title, hasLost: lost != null),
  );
  if (source == null) return false;
  final path = source == _Source.lost
      ? lost
      : await picker.pick(camera: source == _Source.camera, use: purpose);
  if (path == null) return false;
  try {
    await use(path);
  } finally {
    await picker.discard(path);
    if (lost != null && lost != path) await picker.discard(lost);
  }
  return true;
}

class _Sources extends StatelessWidget {
  const _Sources({required this.title, required this.hasLost});

  final String title;
  final bool hasLost;

  @override
  Widget build(BuildContext context) {
    Widget source(
      _Source source,
      IconData icon,
      String title, [
      String? more,
    ]) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      leading: Icon(icon),
      title: Text(title),
      subtitle: more == null ? null : Text(more),
      onTap: () => Navigator.pop(context, source),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: Gap.md + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
          if (hasLost)
            source(
              _Source.lost,
              Icons.restore,
              t('Use the photo from before', 'Gamitin ang naunang litrato'),
              t(
                'Your phone closed the app before the photo could be used.',
                'Isinara ng phone mo ang app bago nagamit ang litrato.',
              ),
            ),
          source(
            _Source.camera,
            Icons.photo_camera_outlined,
            t('Take a photo', 'Kumuha ng litrato'),
          ),
          source(
            _Source.gallery,
            Icons.photo_library_outlined,
            t('Choose from gallery', 'Pumili sa gallery'),
          ),
        ],
      ),
    );
  }
}
