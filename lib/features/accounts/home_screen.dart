import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/saved_account.dart';
import '../../providers.dart';
import '../bills/bill_form.dart';
import '../reminders/reminder_cards.dart';
import '../settings/settings_screen.dart';
import '../year/year_overview_screen.dart';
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
    final loaded = [
      if (!accounts.hasError && bills.hasValue && !bills.hasError)
        ...?accounts.value,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('SIGA Companion'),
        actions: [
          IconButton(
            tooltip: t('Settings', 'Mga setting'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          const SizedBox(width: Gap.xs),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          if (loaded.isNotEmpty)
            // Free to change height while the main panel does.
            SliverToBoxAdapter(child: _Accounts(loaded))
          else
            // Centres short content, and scrolls anything taller than the screen.
            SliverFillRemaining(
              hasScrollBody: false,
              child: AsyncView(
                value: accounts,
                onRetry: () => ref.invalidate(accountsProvider),
                errorMessage: t(
                  'Your saved accounts could not be loaded.',
                  'Hindi ma-load ang mga naka-save mong account.',
                ),
                builder: (accounts) => accounts.isEmpty
                    ? Center(
                        child: EmptyState(
                          image: AppLogo(size: 96),
                          title: t('No accounts yet', 'Wala pang account'),
                          message: t(
                            'Add your first account to keep track of its '
                                'electric bills, due dates and usage.',
                            'Idagdag ang una mong account para masubaybayan ang mga bill sa kuryente, due date at konsumo nito.',
                          ),
                        ),
                      )
                    : AsyncView(
                        value: bills,
                        onRetry: () => ref.invalidate(billsProvider),
                        errorMessage: t(
                          'Your saved bills could not be loaded.',
                          'Hindi ma-load ang mga naka-save mong bill.',
                        ),
                        // Shown above once they have loaded.
                        builder: (_) => const SizedBox.shrink(),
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

/// For [month], or for the latest month without a bill.
Future<void> _addBill(
  BuildContext context,
  List<SavedAccount> accounts, {
  DateTime? month,
}) async {
  final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
  final account = accounts.length == 1
      ? accounts.single
      : await chooseAccount(context, accounts);
  if (account == null || !context.mounted) return;
  final added = await Navigator.push(
    context,
    MaterialPageRoute<DateTime>(
      builder: (_) => BillForm(accountId: account.id, month: month),
    ),
  );
  if (added == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        t(
          '${formatMonth(added)} bill added to ${account.nickname}',
          'Naidagdag ang bill ng ${formatMonth(added)} sa ${account.nickname}',
        ),
      ),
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
        ReminderCards(
          accounts: accounts,
          onAddBill: (accounts, month) =>
              _addBill(context, accounts, month: month),
        ),
        const SizedBox(height: Gap.md),
        SectionHeader(
          t('Your accounts', 'Mga account mo'),
          action: TextButton.icon(
            onPressed: () => _addAccount(context),
            icon: const Icon(Icons.add),
            label: Text(t('Add account', 'Magdagdag ng account')),
          ),
        ),
        for (final (i, account) in accounts.indexed)
          Padding(
            key: ValueKey(account.id),
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: AccountCard(account: account),
          ),
        _YearOverviewButton(accounts),
      ],
    ),
  );
}

/// Only when there is something to add up.
class _YearOverviewButton extends ConsumerWidget {
  const _YearOverviewButton(this.accounts);

  final List<SavedAccount> accounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = {for (final account in accounts) account.id};
    final bills = ref.watch(billsProvider).requireValue;
    if (ids.length < 2 || !bills.any((bill) => ids.contains(bill.accountId))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: Gap.sm),
      child: Center(
        child: TextButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).clearSnackBars();
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const YearOverviewScreen(),
              ),
            );
          },
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(t('Year overview', 'Buod ng taon')),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.accounts, required this.canAddBill});

  /// Null until they have loaded, or when they cannot be read.
  final List<SavedAccount>? accounts;
  final bool canAddBill;

  @override
  Widget build(BuildContext context) {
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
            label: Text(
              needsAccount
                  ? t('Add account', 'Magdagdag ng account')
                  : t('Add bill', 'Magdagdag ng bill'),
            ),
          ),
          // New users should know at once. Later it is under About in the settings.
          if (needsAccount) ...const [
            SizedBox(height: Gap.sm),
            UnofficialNote(),
          ],
        ],
      ),
    );
  }
}
