import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/data/backup_status.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
import 'package:siga_companion/data/reminders.dart';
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
  FakeHomeWidget? homeWidget,
  ReminderSettings reminders = const ReminderSettings(answered: true),
  BackupStatus backup = const BackupStatus(),
  List<Override> overrides = const [],
}) async {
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
