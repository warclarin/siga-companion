import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/saved_account.dart';
import 'account_picture.dart';

/// Asks which of [accounts] a new bill is for. Null if the user backs out.
Future<SavedAccount?> chooseAccount(
  BuildContext context,
  List<SavedAccount> accounts,
) => showModalBottomSheet<SavedAccount>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => SingleChildScrollView(
    padding: EdgeInsets.only(
      bottom: Gap.md + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: Gap.lg),
          child: SectionHeader(
            t(
              'Which account is the bill for?',
              'Para sa aling account ang bill?',
            ),
          ),
        ),
        for (final account in accounts)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: Gap.lg,
              vertical: Gap.xs,
            ),
            leading: AccountPicture(
              nickname: account.nickname,
              icon: account.icon,
              photo: account.photo,
              size: 40,
            ),
            title: Text(
              account.nickname,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: account.accountNumber.isEmpty
                ? null
                : Text(
                    'Account ${account.numberLabel}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
            onTap: () => Navigator.pop(context, account),
          ),
      ],
    ),
  ),
);
