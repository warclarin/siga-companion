import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final shareServiceProvider = Provider<ShareService>(
  (ref) => const ShareService(),
);

/// Sends a picture to another app, with the phone's own share sheet. The other
/// half is in ShareBill.kt.
class ShareService {
  const ShareService();

  static const _channel = MethodChannel('com.warren.sigacompanion/share');

  /// Done once the share sheet is open. The phone does not say what the user
  /// does there.
  Future<void> shareImage(Uint8List png) =>
      _channel.invokeMethod<void>('image', png);
}
