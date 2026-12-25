import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

enum Wallet {
  gcash(
    label: 'GCash',
    // The list of electric billers, as published by GCash in
    // https://www.gcash.com/.well-known/apple-app-site-association.
    billsLink: 'gcash://com.mynt.gcash/app/006300100101',
    androidPackage: 'com.globe.gcash.android',
    appStoreId: '520020791',
  ),
  maya(
    label: 'Maya',
    // https://www.maya.ph/.well-known/ passes links under /app/ to the app.
    billsLink: 'https://www.maya.ph/app/paybills',
    androidPackage: 'com.paymaya',
    appStoreId: '991673877',
  );

  const Wallet({
    required this.label,
    required this.billsLink,
    required this.androidPackage,
    required this.appStoreId,
  });

  final String label;

  /// Neither wallet publishes a link to a single biller.
  final String billsLink;

  /// Also listed in AndroidManifest.xml, or Android hides the app from us.
  final String androidPackage;
  final String appStoreId;

  String get _storeLink => switch (defaultTargetPlatform) {
    TargetPlatform.iOS ||
    TargetPlatform.macOS => 'https://apps.apple.com/ph/app/id$appStoreId',
    _ => 'https://play.google.com/store/apps/details?id=$androidPackage',
  };
}

enum WalletOpenResult { app, store, failed }

final walletServiceProvider = Provider<WalletService>(
  (ref) => const WalletService(),
);

class WalletService {
  const WalletService({
    this.openLink = _openLink,
    this.openApp = _openAndroidApp,
  });

  final Future<bool> Function(Uri link, LaunchMode mode) openLink;
  final Future<bool> Function(String package) openApp;

  /// Returns false if the clipboard is not available.
  Future<bool> copy(String text) => _succeeds(() async {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  });

  /// Opens the wallet as close to its bills page as possible, or its store
  /// page if it is not installed.
  Future<WalletOpenResult> open(Wallet wallet) async {
    final bills = Uri.parse(wallet.billsLink);
    // A web link would open in the browser when the app does not take it.
    final mode = bills.scheme == 'https'
        ? LaunchMode.externalNonBrowserApplication
        : LaunchMode.externalApplication;
    if (await _succeeds(() => openLink(bills, mode))) {
      return WalletOpenResult.app;
    }
    if (await _succeeds(() => openApp(wallet.androidPackage))) {
      return WalletOpenResult.app;
    }
    final store = Uri.parse(wallet._storeLink);
    if (await _succeeds(
      () => openLink(store, LaunchMode.externalApplication),
    )) {
      return WalletOpenResult.store;
    }
    return WalletOpenResult.failed;
  }

  Future<bool> _succeeds(Future<bool> Function() action) async {
    try {
      return await action();
    } on Exception {
      return false;
    }
  }
}

Future<bool> _openLink(Uri link, LaunchMode mode) =>
    launchUrl(link, mode: mode);

/// Handled in MainActivity.kt. False if the app is not installed, and on other
/// platforms, which cannot open an app without a link.
Future<bool> _openAndroidApp(String package) async {
  if (defaultTargetPlatform != TargetPlatform.android) return false;
  const channel = MethodChannel('com.warren.sigacompanion/apps');
  return await channel.invokeMethod<bool>('open', package) ?? false;
}
