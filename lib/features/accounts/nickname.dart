import 'package:material_ui/material_ui.dart';

const nicknameMaxLength = 30;

const nicknameSuggestions = {
  'Home': Icons.home_outlined,
  'Rental': Icons.apartment_outlined,
  'Store': Icons.storefront_outlined,
};

IconData iconForNickname(String nickname) {
  for (final MapEntry(:key, :value) in nicknameSuggestions.entries) {
    if (nickname.toLowerCase().contains(key.toLowerCase())) return value;
  }
  return Icons.home_work_outlined;
}

String? validateNickname(String? value) =>
    (value ?? '').trim().isEmpty ? 'Enter a nickname.' : null;

class NicknameField extends StatelessWidget {
  const NicknameField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    enabled: enabled,
    maxLength: nicknameMaxLength,
    // The limit only matters to someone close to it.
    buildCounter: (
      _, {
      required currentLength,
      required isFocused,
      required maxLength,
    }) => currentLength < 20 ? null : Text('$currentLength/$maxLength'),
    textCapitalization: TextCapitalization.words,
    textInputAction: TextInputAction.next,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    decoration: const InputDecoration(labelText: 'Nickname', errorMaxLines: 3),
    validator: validateNickname,
    onFieldSubmitted: (_) => onSubmitted(),
  );
}
