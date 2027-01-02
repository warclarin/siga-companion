import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
    title: Text(t('Add reference number', 'Magdagdag ng reference number')),
    content: TextField(
      controller: _reference,
      autofocus: true,
      maxLength: referenceMaxLength,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: t('Reference number', 'Reference number'),
        helperText: t(
          'From your GCash or Maya receipt.',
          'Mula sa resibo mo sa GCash o Maya.',
        ),
        helperMaxLines: 3,
        counterText: '',
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(t('Cancel', 'Kanselahin')),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
        onPressed: _save,
        child: Text(t('Save', 'I-save')),
      ),
    ],
  );
}
