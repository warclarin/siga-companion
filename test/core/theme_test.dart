import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:siga_companion/core/theme.dart';
import 'package:siga_companion/features/accounts/nickname.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  test('the font ships with the app and is used everywhere', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(
      await rootBundle.loadString('FontManifest.json'),
      contains('"$appFont"'),
    );
    for (final brightness in Brightness.values) {
      final theme = buildTheme(brightness);
      final text = theme.textTheme;
      for (final style in [
        text.displaySmall, text.titleLarge, text.titleMedium, //
        text.titleSmall, text.bodyLarge, text.bodyMedium, text.bodySmall,
        text.labelLarge, text.labelMedium, text.labelSmall,
        theme.appBarTheme.titleTextStyle,
        theme.dialogTheme.titleTextStyle,
        theme.dialogTheme.contentTextStyle,
        theme.filledButtonTheme.style!.textStyle!.resolve({}),
        theme.textButtonTheme.style!.textStyle!.resolve({}),
      ]) {
        expect(style!.fontFamily, appFont);
      }
    }
  });

  for (final brightness in Brightness.values) {
    test('text colours meet 4.5:1 contrast in ${brightness.name} mode', () {
      final theme = buildTheme(brightness);
      final s = theme.colorScheme;
      final c = theme.extension<AppColors>()!;
      final card = s.surfaceContainerLowest;
      for (final (name, text, background) in [
        ('body on page', s.onSurface, s.surface),
        ('body on card', s.onSurface, card),
        ('secondary on page', s.onSurfaceVariant, s.surface),
        ('secondary on card', s.onSurfaceVariant, card),
        ('primary on page', s.primary, s.surface),
        ('primary on card', s.primary, card),
        ('button', s.onPrimary, s.primary),
        ('accent pill', s.onPrimaryContainer, s.primaryContainer),
        ('tonal button', s.onSecondaryContainer, s.secondaryContainer),
        ('neutral pill', s.onSurface, s.surfaceContainerHighest),
        ('error on card', s.error, card),
        ('danger pill', s.onErrorContainer, s.errorContainer),
        ('success on card', c.success, card),
        ('success pill', c.success, c.successContainer),
        ('hero', c.onHero, c.hero),
        ('hero, light end', c.onHero, c.heroLight),
        ('warning pill', c.warning, c.warningContainer),
      ]) {
        expect(
          contrast(text, background),
          greaterThanOrEqualTo(4.5),
          reason: name,
        );
      }
    });

    test('account icons stand out in ${brightness.name} mode', () {
      final card = buildTheme(brightness).colorScheme.surfaceContainerLowest;
      final colors = {
        for (final name in ['Home', 'Rental', 'Store', 'Farm'])
          name: AccountKind.of(name).color,
      };
      expect(colors.values.toSet(), hasLength(4));
      for (final MapEntry(key: name, value: color) in colors.entries) {
        expect(
          contrast(Colors.white, color),
          greaterThanOrEqualTo(3),
          reason: '$name icon',
        );
        expect(
          contrast(color, card),
          greaterThanOrEqualTo(3),
          reason: '$name on card',
        );
      }
    });
  }
}
