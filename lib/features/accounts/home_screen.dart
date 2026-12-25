import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../settings/settings_screen.dart';
import 'account_card.dart';
import 'accounts_hero.dart';
import 'add_account_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('SIGA Companion'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: Gap.xs),
        ],
      ),
      // Centres short content, and scrolls anything taller than the screen.
      body: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: AsyncView(
              value: accounts,
              onRetry: () => ref.invalidate(accountsProvider),
              errorMessage: 'Your saved accounts could not be loaded.',
              builder: (accounts) => accounts.isEmpty
                  ? const Center(
                      child: EmptyState(
                        icon: Icons.home_outlined,
                        title: 'No accounts yet',
                        message:
                            'Add your first account to keep track of its '
                            'electric bills, due dates and usage.',
                      ),
                    )
                  : AsyncView(
                      value: ref.watch(billsProvider),
                      onRetry: () => ref.invalidate(billsProvider),
                      errorMessage: 'Your saved bills could not be loaded.',
                      builder: (_) => _Accounts(accounts),
                    ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        prominent: accounts.value?.isEmpty ?? false,
      ),
    );
  }
}

class _Accounts extends StatelessWidget {
  const _Accounts(this.accounts);

  final List<SavedAccount> accounts;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.md, Gap.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccountsHero(accounts: accounts),
        const SizedBox(height: Gap.lg),
        const SectionHeader('Your accounts'),
        for (final (i, account) in accounts.indexed)
          Padding(
            key: ValueKey(account.id),
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: AccountCard(account: account),
          ),
      ],
    ),
  );
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.prominent});

  /// True when adding an account is the only thing to do.
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return BottomActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: prominent
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                  ),
            onPressed: () {
              // "Home added" would cover the next screen's button.
              ScaffoldMessenger.of(context).clearSnackBars();
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AddAccountScreen(),
                ),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Add account'),
          ),
          const SizedBox(height: Gap.sm),
          Text(
            'Unofficial app. Works without internet.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
