import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siga_companion/features/payment/wallet_service.dart';
import 'package:url_launcher/url_launcher.dart';

const _gcashStore =
    'https://play.google.com/store/apps/details?id=com.globe.gcash.android';
const _mayaStore = 'https://play.google.com/store/apps/details?id=com.paymaya';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Everything that was tried, in order.
  late List<String> opened;
  late List<LaunchMode> modes;

  /// [works] says which links and packages can be opened.
  WalletService service(bool Function(String target) works) => WalletService(
    openLink: (link, mode) async {
      opened.add('$link');
      modes.add(mode);
      return works('$link');
    },
    openApp: (package) async {
      opened.add(package);
      return works(package);
    },
  );

  bool isStore(String target) =>
      target.contains('play.google') || target.contains('apps.apple');

  setUp(() {
    opened = [];
    modes = [];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('GCash opens on its electric billers', () async {
    final result = await service((_) => true).open(Wallet.gcash);
    expect(result, WalletOpenResult.app);
    expect(opened, ['gcash://com.mynt.gcash/app/006300100101']);
    expect(modes, [LaunchMode.externalApplication]);
  });

  test('GCash still opens if its bills link stops working', () async {
    final result = await service((target) => !target.startsWith('gcash'))
        .open(Wallet.gcash);
    expect(result, WalletOpenResult.app);
    expect(opened.last, 'com.globe.gcash.android');
  });

  test('Maya opens on its bills page, but never in a browser', () async {
    final result = await service((_) => true).open(Wallet.maya);
    expect(result, WalletOpenResult.app);
    expect(opened, ['https://www.maya.ph/app/paybills']);
    expect(modes, [LaunchMode.externalNonBrowserApplication]);
  });

  test('Maya still opens if it does not take its bills link', () async {
    final result = await service((target) => !target.contains('maya.ph'))
        .open(Wallet.maya);
    expect(result, WalletOpenResult.app);
    expect(opened.last, 'com.paymaya');
  });

  test('a wallet that is not installed opens its store page', () async {
    final store = service(isStore);
    expect(await store.open(Wallet.gcash), WalletOpenResult.store);
    expect(opened.last, _gcashStore);
    expect(await store.open(Wallet.maya), WalletOpenResult.store);
    expect(opened.last, _mayaStore);
  });

  test('an iPhone uses the App Store', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service(isStore).open(Wallet.maya);
    expect(opened.last, 'https://apps.apple.com/ph/app/id991673877');
  });

  test('errors count as not opened', () async {
    final result = await service((_) => throw PlatformException(code: 'x'))
        .open(Wallet.gcash);
    expect(result, WalletOpenResult.failed);
    expect(opened, hasLength(3));
  });

  test('asks Android to open the app by its package', () async {
    const channel = MethodChannel('com.warren.sigacompanion/apps');
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final wallets = WalletService(openLink: (_, _) async => false);
    expect(await wallets.open(Wallet.maya), WalletOpenResult.app);
    expect(received?.method, 'open');
    expect(received?.arguments, 'com.paymaya');
  });

  test('copying reports whether it worked', () async {
    Object? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      copied = (call.arguments as Map)['text'];
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    expect(await const WalletService().copy('1000000001'), isTrue);
    expect(copied, '1000000001');

    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => throw PlatformException(code: 'x'),
    );
    expect(await const WalletService().copy('1000000001'), isFalse);
  });
}
