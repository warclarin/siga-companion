import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';

const nicknameMaxLength = 30;

/// What an account's nickname says it is for. Each has its own icon and
/// colour, which works in light and dark mode.
enum AccountKind {
  home('Home', Icons.home_outlined, brandOrange),
  rental('Rental', Icons.apartment_outlined, Color(0xFF7F56E0)),
  store('Store', Icons.storefront_outlined, Color(0xFF2F63C4)),
  other(null, Icons.home_work_outlined, Color(0xFF0C857C));

  const AccountKind(this.suggestion, this.icon, this.color);

  /// The nickname offered for it.
  final String? suggestion;
  final IconData icon;
  final Color color;

  static AccountKind of(String nickname) => values.firstWhere(
    (kind) => switch (kind.suggestion) {
      final name? => nickname.toLowerCase().contains(name.toLowerCase()),
      null => true,
    },
  );
}

String? validateNickname(String? value) => (value ?? '').trim().isEmpty
    ? t('Enter a nickname.', 'Maglagay ng palayaw.')
    : null;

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
    decoration: InputDecoration(
      labelText: t('Nickname', 'Palayaw'),
      errorMaxLines: 3,
    ),
    validator: validateNickname,
    onFieldSubmitted: (_) => onSubmitted(),
  );
}
