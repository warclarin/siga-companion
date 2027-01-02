import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../receipts/receipt_screen.dart';
import 'nickname.dart';

/// An account's photo, or its icon without one. Says nothing to screen readers,
/// as the nickname is always beside it.
class AccountPicture extends ConsumerWidget {
  const AccountPicture({
    super.key,
    required this.nickname,
    required this.icon,
    required this.photo,
    this.size = 48,
  });

  final String nickname;
  final String icon;
  final String photo;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = AccountKind.of(nickname, icon: icon);
    final tile = IconTile(kind.icon, color: kind.color, size: size);
    if (photo.isEmpty) return tile;
    return ExcludeSemantics(
      child: ClipRRect(
        // The same shape as the icons.
        borderRadius: BorderRadius.circular(size / 3),
        child: SizedBox.square(
          dimension: size,
          child: ReceiptPhoto(
            photo,
            fit: BoxFit.cover,
            width: 256,
            missing: tile,
          ),
        ),
      ),
    );
  }
}

/// Lets the user pick an icon or a photo for the account in a form.
class AccountPictureField extends StatelessWidget {
  const AccountPictureField({
    super.key,
    required this.nickname,
    required this.icon,
    required this.photo,
    required this.onIcon,
    required this.onAddPhoto,
    required this.onRemovePhoto,
  });

  /// What is typed so far. The icon follows it until one is picked.
  final TextEditingController nickname;
  final String icon;
  final String photo;

  /// All null while the form is busy.
  final ValueChanged<AccountKind>? onIcon;
  final VoidCallback? onAddPhoto;
  final VoidCallback? onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Icon or photo', 'Icon o litrato'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: Gap.sm),
        if (photo.isNotEmpty)
          Semantics(
            image: true,
            label: t('Photo of the account', 'Litrato ng account'),
            child: AccountPicture(
              nickname: nickname.text,
              icon: icon,
              photo: photo,
              size: 96,
            ),
          )
        else
          ListenableBuilder(
            listenable: nickname,
            builder: (_, _) {
              final shown = AccountKind.of(nickname.text, icon: icon);
              return Wrap(
                spacing: Gap.xs,
                runSpacing: Gap.xs,
                children: [
                  for (final kind in AccountKind.values)
                    Semantics(
                      button: true,
                      selected: kind == shown,
                      label: kind.label,
                      child: Tooltip(
                        message: kind.label,
                        excludeFromSemantics: true,
                        child: InkWell(
                          onTap: onIcon == null ? null : () => onIcon!(kind),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                width: 2,
                                color: kind == shown
                                    ? scheme.onSurface
                                    : Colors.transparent,
                              ),
                            ),
                            child: IconTile(kind.icon, color: kind.color),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        Wrap(
          children: [
            TextButton.icon(
              onPressed: onAddPhoto,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(
                photo.isEmpty
                    ? t('Use a photo', 'Gumamit ng litrato')
                    : t('Replace photo', 'Palitan ang litrato'),
              ),
            ),
            if (photo.isNotEmpty)
              TextButton(
                onPressed: onRemovePhoto,
                child: Text(t('Use an icon', 'Gumamit ng icon')),
              ),
          ],
        ),
      ],
    );
  }
}
