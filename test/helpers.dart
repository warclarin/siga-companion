import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/data/models/bill.dart';
import 'package:siga_companion/data/models/saved_account.dart';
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
  note: note,
);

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
  List<Override> overrides = const [],
}) async {
  String encode(List<Map<String, dynamic>> items) =>
      jsonEncode({'version': 1, 'items': items});
  SharedPreferences.setMockInitialValues({
    'saved_accounts': encode([for (final a in accounts) a.toJson()]),
    'saved_bills': rawBills ?? encode([for (final b in bills) b.toJson()]),
  });
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        clockProvider.overrideWithValue(clock ?? () => testNow),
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
