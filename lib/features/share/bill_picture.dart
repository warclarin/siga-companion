import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';

/// [bill] as a picture to send to someone else. Looks the same on every phone:
/// always light, and with text of a fixed size. Leaves out the note and the
/// payment's reference number, which are the user's own.
class BillPicture extends StatelessWidget {
  const BillPicture({
    super.key,
    required this.bill,
    required this.account,
    required this.showAccountNumber,
  });

  static const double width = 360;

  final Bill bill;
  final SavedAccount account;
  final bool showAccountNumber;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.noScaling,
      boldText: false,
      // The picture could be taken halfway through one.
      disableAnimations: true,
    ),
    child: Theme(
      data: buildTheme(Brightness.light),
      child: SizedBox(
        width: width,
        child: Builder(builder: _content),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final facts = [
      if (bill.kwh case final kwh?) ('Electricity used', formatKwh(kwh)),
      if (bill.costPerKwh case final cost?) ('Cost per kWh', formatPeso(cost)),
      if (showAccountNumber && account.accountNumber.isNotEmpty)
        ('Account number', account.numberLabel),
    ];
    return Material(
      // Without see-through corners, which some apps show as black.
      color: theme.colorScheme.surface,
      textStyle: text.bodyMedium,
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(account.nickname, style: text.titleLarge),
            Text('Electric bill for ${bill.periodLabel}'),
            const SizedBox(height: Gap.md),
            HeroPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Amount'),
                  AmountText(formatPeso(bill.amount)),
                  const SizedBox(height: Gap.xs),
                  Text(_status),
                ],
              ),
            ),
            if (facts.isNotEmpty) ...[
              const SizedBox(height: Gap.md),
              AppCard(
                child: Column(
                  spacing: Gap.sm,
                  children: [
                    for (final (label, value) in facts)
                      SpreadRow(
                        Text(label, style: text.bodySmall),
                        AmountText(value, style: text.titleMedium),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: Gap.lg),
            Text(
              'Made with SIGA Companion. Not an official bill.',
              style: text.bodySmall?.copyWith(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String get _status => switch (bill) {
    Bill(paid: true, paidDate: final date?) => 'Paid ${formatDate(date)}',
    Bill(paid: true) => 'Paid',
    Bill(dueDate: final date?) => 'Due ${formatDate(date)}',
    _ => 'Not paid yet',
  };
}
