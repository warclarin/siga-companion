import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';

const nicknameMaxLength = 30;

/// What an account can be for. Each has its own icon and colour, which works in
/// light and dark mode. Saved by name, so do not rename any.
enum AccountKind {
  home('Home', Icons.home_outlined, brandOrange),
  rental('Rental', Icons.apartment_outlined, Color(0xFF7F56E0)),
  store('Store', Icons.storefront_outlined, Color(0xFF2F63C4)),
  other(null, Icons.home_work_outlined, Color(0xFF0C857C)),
  family(null, Icons.family_restroom_outlined, Color(0xFFC2417C)),
  office(null, Icons.work_outline, Color(0xFF546478)),
  farm(null, Icons.agriculture_outlined, Color(0xFF3F7D2C)),
  restaurant(null, Icons.restaurant_outlined, Color(0xFFC0392B)),
  workshop(null, Icons.handyman_outlined, Color(0xFF8A6116)),
  school(null, Icons.school_outlined, Color(0xFF2F63C4)),
  church(null, Icons.church_outlined, Color(0xFF7F56E0)),
  water(null, Icons.water_drop_outlined, Color(0xFF0C7FA8));

  const AccountKind(this.suggestion, this.icon, this.color);

  /// The nickname offered for it.
  final String? suggestion;
  final IconData icon;
  final Color color;

  /// What the icon is called, for screen readers.
  String get label => switch (this) {
    home => t('Home', 'Bahay'),
    rental => t('Rental', 'Paupahan'),
    store => t('Store', 'Tindahan'),
    other => t('Buildings', 'Mga gusali'),
    family => t('Family', 'Pamilya'),
    office => t('Office', 'Opisina'),
    farm => t('Farm', 'Bukid'),
    restaurant => t('Restaurant', 'Kainan'),
    workshop => t('Workshop', 'Talyer'),
    school => t('School', 'Paaralan'),
    church => t('Church', 'Simbahan'),
    water => t('Water pump', 'Bomba ng tubig'),
  };

  /// The one picked as [icon], or else the one that fits [nickname].
  static AccountKind of(String nickname, {String icon = ''}) =>
      values.asNameMap()[icon] ??
      values.firstWhere(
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
