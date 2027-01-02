import 'package:material_ui/material_ui.dart';

import '../language.dart';

/// Asks before something is deleted. True only if the user chose [action].
Future<bool> confirmRemoval(
  BuildContext context, {
  required String title,
  required String message,
  String? action,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t('Cancel', 'Kanselahin')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.pop(context, true),
          child: Text(action ?? t('Delete', 'Burahin')),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Runs [change] and says so if it could not be saved. True if it was saved.
Future<bool> saveOrWarn(
  BuildContext context,
  Future<void> Function() change,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await change();
    return true;
  } catch (_) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          t('The change could not be saved.', 'Hindi na-save ang binago.'),
        ),
      ),
    );
    return false;
  }
}
