import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/language.dart';
import '../../core/theme.dart';
import '../../providers.dart';

String get _missing => t(
  'This photo is no longer on your phone. You can remove it from the bill and '
      'add another.',
  'Wala na sa phone mo ang litratong ito. Maaari mo itong alisin sa bill at magdagdag ng iba.',
);

/// Shows the receipt with this [name] on the whole screen.
Future<void> openReceipt(BuildContext context, String name) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => ReceiptScreen(name)),
);

/// A receipt to look at closely: pinch or double tap to zoom.
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen(this.name, {super.key});

  final String name;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final _zoom = TransformationController();
  Offset _tapped = Offset.zero;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// For those who cannot pinch.
  void _toggleZoom() {
    const scale = 2.5;
    _zoom.value = _zoom.value.isIdentity()
        ? (Matrix4.identity()
            ..translateByDouble(
              _tapped.dx * (1 - scale),
              _tapped.dy * (1 - scale),
              0,
              1,
            )
            ..scaleByDouble(scale, scale, 1, 1))
        : Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Receipt', 'Resibo'))),
    body: SafeArea(
      child: GestureDetector(
        onDoubleTapDown: (details) => _tapped = details.localPosition,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _zoom,
          maxScale: 6,
          child: SizedBox.expand(
            child: ReceiptPhoto(
              widget.name,
              fit: BoxFit.contain,
              missing: const _MissingPhoto(),
            ),
          ),
        ),
      ),
    ),
  );
}

class _MissingPhoto extends StatelessWidget {
  const _MissingPhoto();

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(Gap.lg),
      child: Text(_missing, textAlign: TextAlign.center),
    ),
  );
}

/// The photo with this [name], or [missing] if it is gone or damaged.
class ReceiptPhoto extends ConsumerWidget {
  const ReceiptPhoto(
    this.name, {
    super.key,
    required this.fit,
    required this.missing,
    this.width,
  });

  final String name;
  final BoxFit fit;
  final Widget missing;

  /// Saves memory for a photo that is shown smaller than it is.
  final int? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(receiptPhotoProvider(name))) {
        AsyncData(value: final Uint8List photo) => Image.memory(
          photo,
          fit: fit,
          cacheWidth: width,
          semanticLabel: t('Photo of the receipt', 'Litrato ng resibo'),
          errorBuilder: (_, _, _) => missing,
        ),
        AsyncData() || AsyncError() => missing,
        _ => const SizedBox.shrink(),
      };
}
