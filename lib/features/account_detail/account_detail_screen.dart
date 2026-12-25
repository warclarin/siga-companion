import 'package:material_ui/material_ui.dart';

import '../../data/models/saved_account.dart';
import '../bills/bills_tab.dart';
import '../usage/usage_tab.dart';

class AccountDetailScreen extends StatelessWidget {
  const AccountDetailScreen({super.key, required this.account});

  final SavedAccount account;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(account.nickname),
            if (account.accountNumber.isNotEmpty)
              Text(
                'Account ${account.accountNumber}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Bills'),
            Tab(text: 'Usage'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          BillsTab(accountId: account.id),
          UsageTab(accountId: account.id),
        ],
      ),
    ),
  );
}
