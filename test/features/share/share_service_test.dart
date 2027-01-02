import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/features/share/share_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.warren.sigacompanion/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('hands the picture to the phone', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    await const ShareService().shareImage(Uint8List.fromList([1, 2, 3]));
    expect(calls.single.method, 'image');
    expect(calls.single.arguments, isA<Uint8List>());
    expect(calls.single.arguments, [1, 2, 3]);
  });

  test('a failure on the phone is not hidden', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'failed'),
    );
    await expectLater(
      const ShareService().shareImage(Uint8List(0)),
      throwsA(isA<PlatformException>()),
    );
  });
}
