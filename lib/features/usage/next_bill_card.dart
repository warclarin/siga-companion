import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/next_bill.dart';
import '../../providers.dart';

/// A rough guess at the next bill, with space above it. Takes up no room when
/// there is too little to go on.
class NextBillCard extends ConsumerWidget {
  const NextBillCard({super.key, required this.bills});

  /// All of one account's bills.
  final List<Bill> bills;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estimate = estimateNextBill(bills, ref.watch(todayProvider));
    if (estimate == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    // Centavos would make a guess look exact.
    final amount = formatPeso(estimate.amount).split('.').first;
    final lowest = formatPeso(estimate.lowest);
    final highest = formatPeso(estimate.highest);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: AppCard(
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gap.xs,
            children: [
              Text(
                t(
                  'Next bill, ${formatMonth(estimate.period)}',
                  'Susunod na bill, ${formatMonth(estimate.period)}',
                ),
                style: text.titleMedium,
              ),
              AmountText(
                t('About $amount', 'Mga $amount'),
                style: text.titleLarge,
              ),
              Text(
                lowest == highest
                    ? t(
                        'Your last 3 bills were $lowest each.',
                        'Tig-$lowest ang huling 3 bill mo.',
                      )
                    : t(
                        'Your last 3 bills were $lowest to $highest.',
                        '$lowest hanggang $highest ang huling 3 bill mo.',
                      ),
              ),
              Text(
                t(
                  'This is a rough guess from those 3 bills, not an official '
                      'figure.',
                  'Tantiya lang ito mula sa 3 bill na iyon, hindi opisyal na halaga.',
                ),
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
