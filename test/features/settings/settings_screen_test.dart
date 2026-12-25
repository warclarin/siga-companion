import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siga_companion/app.dart';

import '../../helpers.dart';

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String theme) async {
  await tester.ensureVisible(find.text(theme));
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

  testWidgets('says that the app is unofficial', (tester) async {
    await pumpApp(tester, accounts: const [home]);
    await _openSettings(tester);
    await tester.scrollUntilVisible(find.textContaining('Unofficial'), 100);
    expect(
      find.text('Unofficial app. Works without internet.'),
      findsOneWidget,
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
  });
}
