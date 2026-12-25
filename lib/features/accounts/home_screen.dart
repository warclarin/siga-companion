import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../bills/bill_form.dart';
import '../settings/settings_screen.dart';
import 'account_card.dart';
import 'accounts_hero.dart';
import 'add_account_screen.dart';
import 'choose_account.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    final bills = ref.watch(billsProvider);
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
                      value: bills,
                      onRetry: () => ref.invalidate(billsProvider),
                      errorMessage: 'Your saved bills could not be loaded.',
                      builder: (_) => _Accounts(accounts),
                    ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        accounts: accounts.hasError ? null : accounts.value,
        // Nothing can be saved while the bills cannot be read.
        canAddBill: bills.hasValue && !bills.hasError,
      ),
    );
  }
}

void _addAccount(BuildContext context) {
  // "Home added" would cover the next screen's button.
  ScaffoldMessenger.of(context).clearSnackBars();
  Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const AddAccountScreen()),
  );
}

Future<void> _addBill(BuildContext context, List<SavedAccount> accounts) async {
  final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
  final account = accounts.length == 1
      ? accounts.single
      : await chooseAccount(context, accounts);
  if (account == null || !context.mounted) return;
  final month = await Navigator.push(
    context,
    MaterialPageRoute<DateTime>(
      builder: (_) => BillForm(accountId: account.id),
    ),
  );
  if (month == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text('${formatMonth(month)} bill added to ${account.nickname}'),
      duration: const Duration(seconds: 3),
    ),
  );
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
        const SizedBox(height: Gap.md),
        SectionHeader(
          'Your accounts',
          action: TextButton.icon(
            onPressed: () => _addAccount(context),
            icon: const Icon(Icons.add),
            label: const Text('Add account'),
          ),
        ),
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
  const _BottomBar({required this.accounts, required this.canAddBill});

  /// Null until they have loaded, or when they cannot be read.
  final List<SavedAccount>? accounts;
  final bool canAddBill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accounts = this.accounts;
    // A bill needs an account to go to.
    final needsAccount = accounts != null && accounts.isEmpty;
    return BottomActionBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: needsAccount
                ? () => _addAccount(context)
                : accounts != null && canAddBill
                ? () => _addBill(context, accounts)
                : null,
            icon: const Icon(Icons.add),
            label: Text(needsAccount ? 'Add account' : 'Add bill'),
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
