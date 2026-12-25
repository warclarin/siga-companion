import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/features/settings/about_section.dart';

import '../../helpers.dart';

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String theme) async {
  await tester.ensureVisible(find.text(theme));
  await tester.pumpAndSettle();
  await tester.tap(find.text(theme));
  await tester.pumpAndSettle();
}

/// Starts the app again with whatever is saved.
Future<void> _restart(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(const ProviderScope(child: SigaCompanionApp()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('follows the phone until a theme is chosen', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await pumpApp(tester);
    expect(_brightness(tester), Brightness.dark);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('a chosen theme applies at once and after a restart', (
    tester,
  ) async {
    await pumpApp(tester);
    await _openSettings(tester);
    await _choose(tester, 'Dark');
    expect(_brightness(tester), Brightness.dark);

    await _restart(tester);
    expect(_brightness(tester), Brightness.dark);

    await _openSettings(tester);
    await _choose(tester, 'Light');
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('can go back to following the phone', (tester) async {
    await pumpApp(tester);
    await _openSettings(tester);
    await _choose(tester, 'Dark');
    await _choose(tester, 'Same as phone');
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('an unknown saved theme follows the phone', (tester) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'sepia'});
    await _restart(tester);
    expect(find.text('SIGA Companion'), findsOneWidget);
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('says who the app is not from and where bills are kept', (
    tester,
  ) async {
    await pumpApp(tester, accounts: const [home]);
    await _openSettings(tester);
    for (final text in [
      'Not made by or connected with NONECO',
      'never sends your bills anywhere',
      'uninstalling the app deletes them',
    ]) {
      await tester.scrollUntilVisible(find.textContaining(text), 100);
      expect(find.textContaining(text), findsOneWidget);
    }
  });

  testWidgets('shows the version in pubspec.yaml', (tester) async {
    final version = RegExp(
      r'^version: ([\d.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    await pumpApp(tester);
    await _openSettings(tester);
    await tester.scrollUntilVisible(find.text('Version $version'), 100);
    expect(find.text('Version $version'), findsOneWidget);
  });

  testWidgets('opens the open-source licenses', (tester) async {
    await pumpApp(tester);
    await _openSettings(tester);
    await tester.scrollUntilVisible(find.text('Open-source licenses'), 100);
    await tester.ensureVisible(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licenses'));
    // The page shows a spinner while it reads the licenses.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets("the licenses include the font's", (tester) async {
    registerFontLicense();
    final fontLicense = await tester.runAsync(
      () => LicenseRegistry.licenses.firstWhere(
        (license) => license.packages.contains(appFont),
      ),
    );
    expect(
      fontLicense!.paragraphs.map((p) => p.text).join(' '),
      contains('SIL Open Font License'),
    );
  });

  testWidgets('fits a 320 px screen at 2x text, with large tap targets', (
    tester,
  ) async {
    useNarrowLargeText(tester);
    await pumpApp(tester);
    await _openSettings(tester);
    await _choose(tester, 'Dark');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await tester.scrollUntilVisible(find.text('Open-source licenses'), 100);
    await tester.ensureVisible(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
