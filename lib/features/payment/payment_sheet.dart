import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/account_number.dart';
import '../../data/models/bill.dart';
import 'wallet_service.dart';

/// Helps the user pay [bill] in a wallet app. Wallets do not let other apps
/// fill in a payment, so the details are shown here and can be copied. They do
/// not report back either, so [onMarkPaid] is only called when the user says so.
Future<void> showPaymentSheet(
  BuildContext context, {
  required Bill bill,
  required bool overdue,
  required String accountNumber,
  required VoidCallback onMarkPaid,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _PaymentSheet(
    bill: bill,
    overdue: overdue,
    accountNumber: accountNumber,
    onMarkPaid: onMarkPaid,
  ),
);

class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({
    required this.bill,
    required this.overdue,
    required this.accountNumber,
    required this.onMarkPaid,
  });

  final Bill bill;
  final bool overdue;

  /// Without dashes, as wallets want it. Empty when the user did not give one.
  final String accountNumber;
  final VoidCallback onMarkPaid;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  final _question = GlobalKey();
  String? _message;

  /// The last wallet that opened.
  Wallet? _opened;
  bool _busy = false;

  // Plain digits, so it can be pasted into an amount field.
  String get _amount => widget.bill.amount.toStringAsFixed(2);

  void _show(String message) {
    if (mounted) setState(() => _message = message);
  }

  /// Copies [value] and says how it went.
  Future<String> _copy(String label, String value) async =>
      await ref.read(walletServiceProvider).copy(value)
      ? '$label copied.'
      : 'The ${label.toLowerCase()} could not be copied.';

  Future<void> _open(Wallet wallet) async {
    setState(() => _busy = true);
    final wallets = ref.read(walletServiceProvider);
    // The number is the harder of the two to type.
    final copied = widget.accountNumber.isEmpty
        ? await _copy('Amount', _amount)
        : await _copy('Account number', widget.accountNumber);
    final name = wallet.label;
    final result = await wallets.open(wallet);
    final message = switch (result) {
      WalletOpenResult.app => copied,
      WalletOpenResult.store =>
        '$copied $name did not open, so its store page was opened instead.',
      WalletOpenResult.failed =>
        '$copied $name could not be opened. Open it yourself to pay.',
    };
    _busy = false;
    if (result == WalletOpenResult.app) _opened = wallet;
    _show(message);
    // It may be below the edge of a small screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_question.currentContext case final context?) {
        Scrollable.ensureVisible(context, alignment: 0.5);
      }
    });
  }

  void _markPaid() {
    Navigator.pop(context);
    widget.onMarkPaid();
  }

  Text _openLabel(Wallet wallet) =>
      Text('Open ${wallet.label}', textAlign: TextAlign.center);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final number = widget.accountNumber;
    return SingleChildScrollView(
      padding:
          const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md) +
          EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader('Pay the ${widget.bill.periodLabel} bill'),
          _CopyRow(
            label: 'Amount',
            value: AmountText(formatPeso(widget.bill.amount)),
            onCopy: () async => _show(await _copy('Amount', _amount)),
          ),
          if (widget.overdue)
            Text(
              'This bill is overdue. A penalty may apply.',
              style: text.bodySmall,
            ),
          const Divider(height: Gap.lg),
          if (number.isEmpty)
            const Text(
              'This account has no account number. To copy it from here, edit '
              'the account on the home screen.',
            )
          else
            _CopyRow(
              label: 'Account number',
              value: AmountText(
                formatAccountNumber(number),
                style: text.titleLarge,
              ),
              onCopy: () async => _show(await _copy('Account number', number)),
            ),
          const SizedBox(height: Gap.lg),
          for (final (i, step) in [
            'Open a wallet below. The '
                '${number.isEmpty ? 'amount' : 'account number'} is copied '
                'for you.',
            'Choose your electric cooperative as the biller.',
            number.isEmpty
                ? 'Enter the account number, paste the amount, and pay.'
                : 'Paste the account number, enter the amount, and pay.',
          ].indexed)
            _Step(number: i + 1, text: step),
          Text(
            'You make the payment in the wallet. This app cannot see it.',
            style: text.bodySmall,
          ),
          if (_message case final message?) ...[
            const SizedBox(height: Gap.md),
            Semantics(
              liveRegion: true,
              child: Text(message, style: text.titleSmall),
            ),
          ],
          if (_opened case final wallet?) ...[
            const SizedBox(height: Gap.md),
            Column(
              key: _question,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gap.sm,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Did you pay in ${wallet.label}?',
                    style: text.titleMedium,
                  ),
                ),
                FilledButton(
                  onPressed: _busy ? null : _markPaid,
                  child: const Text(
                    'Mark as paid',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ],
          for (final wallet in Wallet.values) ...[
            const SizedBox(height: Gap.md),
            // Once a wallet has opened, marking as paid is the next step.
            _opened == null
                ? FilledButton(
                    onPressed: _busy ? null : () => _open(wallet),
                    child: _openLabel(wallet),
                  )
                : FilledButton.tonal(
                    onPressed: _busy ? null : () => _open(wallet),
                    child: _openLabel(wallet),
                  ),
          ],
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gap.sm,
        children: [
          Text(
            '$number.',
            // Digits of equal width, so the steps line up.
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final Widget value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            value,
          ],
        ),
      ),
      const SizedBox(width: Gap.md),
      IconButton.filledTonal(
        onPressed: onCopy,
        tooltip: 'Copy ${label.toLowerCase()}',
        style: IconButton.styleFrom(minimumSize: const Size.square(48)),
        icon: const Icon(Icons.copy),
      ),
    ],
  );
}
