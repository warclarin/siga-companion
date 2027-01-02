import 'package:material_ui/material_ui.dart';

import 'bill_form.dart';

/// Asks for a payment's reference number. Null if the user changed their mind.
Future<String?> askReference(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _Dialog());

class _Dialog extends StatefulWidget {
  const _Dialog();

  @override
  State<_Dialog> createState() => _DialogState();
}

class _DialogState extends State<_Dialog> {
  final _reference = TextEditingController();

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _reference.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Add reference number'),
    content: TextField(
      controller: _reference,
      autofocus: true,
      maxLength: referenceMaxLength,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      decoration: const InputDecoration(
        labelText: 'Reference number',
        helperText: 'From your GCash or Maya receipt.',
        helperMaxLines: 3,
        counterText: '',
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
        onPressed: _save,
        child: const Text('Save'),
      ),
    ],
  );
}
