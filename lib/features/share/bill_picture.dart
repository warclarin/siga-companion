import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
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
      if (bill.kwh case final kwh?)
        (t('Electricity used', 'Nagamit na kuryente'), formatKwh(kwh)),
      if (bill.costPerKwh case final cost?)
        (t('Cost per kWh', 'Presyo kada kWh'), formatPeso(cost)),
      if (showAccountNumber && account.accountNumber.isNotEmpty)
        (t('Account number', 'Account number'), account.numberLabel),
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
            Text(
              t(
                'Electric bill for ${bill.periodLabel}',
                'Bill sa kuryente para sa ${bill.periodLabel}',
              ),
            ),
            const SizedBox(height: Gap.md),
            HeroPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('Amount', 'Halaga')),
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
              t(
                'Made with SIGA Companion. Not an official bill.',
                'Gawa sa SIGA Companion. Hindi opisyal na bill.',
              ),
              style: text.bodySmall?.copyWith(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String get _status => switch (bill) {
    Bill(paid: true, paidDate: final date?) => t(
      'Paid ${formatDate(date)}',
      'Binayaran noong ${formatDate(date)}',
    ),
    Bill(paid: true) => t('Paid', 'Bayad na'),
    Bill(dueDate: final date?) => t(
      'Due ${formatDate(date)}',
      'Due sa ${formatDate(date)}',
    ),
    _ => t('Not paid yet', 'Hindi pa bayad'),
  };
}
