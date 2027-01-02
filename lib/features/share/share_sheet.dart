import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../core/widgets/surfaces.dart';
import '../../data/models/bill.dart';
import '../../data/models/saved_account.dart';
import 'bill_picture.dart';
import 'share_service.dart';

/// Shows the picture of [bill] before the user sends it to someone.
Future<void> showShareSheet(
  BuildContext context, {
  required Bill bill,
  required SavedAccount account,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _ShareSheet(bill: bill, account: account),
);

class _ShareSheet extends ConsumerStatefulWidget {
  const _ShareSheet({required this.bill, required this.account});

  final Bill bill;
  final SavedAccount account;

  @override
  ConsumerState<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<_ShareSheet> {
  final _picture = GlobalKey();

  /// Off until the user chooses to give it away.
  bool _showAccountNumber = false;
  bool _busy = false;
  bool _failed = false;

  Future<void> _share() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    var failed = false;
    try {
      // So the picture has the last change to the switch.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final png = await _takePicture();
      // Closing the preview calls it off.
      if (!mounted) return;
      await ref.read(shareServiceProvider).shareImage(png);
    } catch (error) {
      debugPrint('Could not share the bill: $error');
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = failed;
    });
  }

  /// At three times its size, so it stays sharp on any screen.
  Future<Uint8List> _takePicture() async {
    final boundary =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(format: ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding:
        const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md) +
        EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          t('Share this bill', 'Ibahagi ang bill na ito'),
          subtitle: t(
            'This picture is what will be sent.',
            'Ang larawang ito ang ipapadala.',
          ),
        ),
        Center(
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            // Shrinks on a narrow screen. The picture itself keeps its size.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RepaintBoundary(
                key: _picture,
                child: BillPicture(
                  bill: widget.bill,
                  account: widget.account,
                  showAccountNumber: _showAccountNumber,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Gap.sm),
        if (widget.account.accountNumber.isNotEmpty)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Show account number', 'Ipakita ang account number')),
            value: _showAccountNumber,
            onChanged: _busy
                ? null
                : (show) => setState(() => _showAccountNumber = show),
          ),
        if (_failed) ...[
          ErrorMessage(
            t(
              'The picture could not be shared.',
              'Hindi naibahagi ang larawan.',
            ),
          ),
          const SizedBox(height: Gap.sm),
        ],
        const SizedBox(height: Gap.sm),
        FilledButton(
          onPressed: _busy ? null : _share,
          child: Text(t('Share', 'Ibahagi')),
        ),
      ],
    ),
  );
}
