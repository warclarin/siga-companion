import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';
import 'package:siga_companion/core/language.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/data/backup_status.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/receipt_store.dart';
import 'package:siga_companion/data/reminders.dart';
import 'package:siga_companion/features/receipts/photo_picker.dart';
import 'package:siga_companion/data/widget_pages.dart';
import 'package:siga_companion/features/home_widget/home_widget.dart';
import 'package:siga_companion/features/reminders/notification_service.dart';
import 'package:siga_companion/providers.dart';

/// "Today" in widget tests.
final testNow = DateTime(2026, 12, 25, 9);

const home = SavedAccount(
  id: 'home',
  nickname: 'Home',
  accountNumber: '1000000001',
);

Bill bill(
  String id, {
  String accountId = 'home',
  required DateTime period,
  double amount = 100,
  DateTime? dueDate,
  double? kwh,
  bool paid = false,
  DateTime? paidDate,
  String reference = '',
  String receipt = '',
  String note = '',
}) => Bill(
  id: id,
  accountId: accountId,
  period: period,
  amount: amount,
  dueDate: dueDate,
  kwh: kwh,
  paid: paid,
  paidDate: paidDate,
  reference: reference,
  receipt: receipt,
  note: note,
);

/// A phone that remembers what it was asked to schedule.
class FakeNotifications implements NotificationService {
  List<Reminder> scheduled = [];
  int replaced = 0;

  /// Whether the phone lets the app show notifications, and what the user
  /// answers when asked.
  bool allowed = true;
  bool answer = true;
  int asked = 0;

  bool fails = false;
  Duration delay = Duration.zero;

  /// The most calls that ever ran together.
  int atOnce = 0;
  int _running = 0;

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async {
    asked++;
    return allowed = answer;
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    _running++;
    if (_running > atOnce) atOnce = _running;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    _running--;
    if (fails) throw Exception('No notifications here.');
    replaced++;
    scheduled = reminders;
  }
}

/// A camera and gallery that give the photo at [next], or null for a user who
/// goes back.
class FakePhotos implements PhotoPicker {
  FakePhotos([this.next]);

  String? next;
  String? lostPhoto;
  bool fails = false;
  final asked = <String>[];
  final discarded = <String>[];

  @override
  Future<String?> pick({required bool camera, bool forScan = false}) async {
    asked.add(camera ? 'camera' : 'gallery');
    if (fails) throw Exception('No camera here.');
    return next;
  }

  @override
  Future<String?> lost() async => lostPhoto;

  @override
  Future<void> discard(String path) async {
    discarded.add(path);
    if (path == lostPhoto) lostPhoto = null;
  }
}

/// Keeps photos in memory. Real files do not work inside a widget test.
class FakeReceipts implements ReceiptStore {
  FakeReceipts([Map<String, Uint8List> photos = const {}])
    : photos = {...photos};

  final Map<String, Uint8List> photos;
  bool full = false;
  int _written = 0;

  @override
  Future<String> add(String path) => write(utf8.encode(path));

  @override
  Future<String> write(Uint8List photo) async {
    if (full) throw Exception('The phone is full.');
    final name = 'new${++_written}.jpg';
    photos[name] = photo;
    return name;
  }

  @override
  Future<Uint8List?> read(String name) async => photos[name];

  @override
  Future<Map<String, Uint8List>> readAll(Set<String> names) async => {
    for (final name in names) name: ?photos[name],
  };

  @override
  Future<void> delete(String name) async => photos.remove(name);

  @override
  Future<void> keepOnly(Set<String> names) async =>
      photos.removeWhere((name, _) => !names.contains(name));
}

/// A home screen that remembers what its widget was last told to show.
class FakeHomeWidget implements HomeWidget {
  List<WidgetPage> pages = [];
  bool fails = false;

  @override
  Future<void> show(List<WidgetPage> pages) async {
    if (fails) throw Exception('No widget here.');
    this.pages = pages;
  }
}

/// Shows the whole app, or only [screen] if given, on the given saved data.
/// [rawBills] replaces the stored bills, for testing damaged data.
Future<void> pumpApp(
  WidgetTester tester, {
  List<SavedAccount> accounts = const [],
  List<Bill> bills = const [],
  String? rawBills,
  Widget? screen,
  Brightness brightness = Brightness.light,
  DateTime Function()? clock,
  FakeNotifications? notifications,
  FakeReceipts? receipts,
  FakeHomeWidget? homeWidget,
  ReminderSettings reminders = const ReminderSettings(answered: true),
  BackupStatus backup = const BackupStatus(),
  Language language = Language.english,
  List<Override> overrides = const [],
}) async {
  appLanguage = language;
  addTearDown(() => appLanguage = Language.english);
  String encode(List<Map<String, dynamic>> items) =>
      jsonEncode({'version': 1, 'items': items});
  SharedPreferences.setMockInitialValues({
    'saved_accounts': encode([for (final a in accounts) a.toJson()]),
    'saved_bills': rawBills ?? encode([for (final b in bills) b.toJson()]),
    'reminder_settings': jsonEncode(reminders.toJson()),
    'backup_status': jsonEncode(backup.toJson()),
  });
  // Drops the state of an app shown before in the same test.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        clockProvider.overrideWithValue(clock ?? () => testNow),
        notificationServiceProvider.overrideWithValue(
          notifications ?? FakeNotifications(),
        ),
        receiptStoreProvider.overrideWithValue(receipts ?? FakeReceipts()),
        homeWidgetProvider.overrideWithValue(homeWidget ?? FakeHomeWidget()),
        ...overrides,
      ],
      child: screen == null
          ? const SigaCompanionApp()
          : MaterialApp(theme: buildTheme(brightness), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

/// The smallest phone with the largest text. An overflow fails the test.
void useNarrowLargeText(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
