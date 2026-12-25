import 'package:material_ui/material_ui.dart';

/// Part of the app, so it also works offline.
const appFont = 'Manrope';

/// Spacing steps on the 4/8-point grid.
abstract final class Gap {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class Corner {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
}

/// Colours that Material's scheme has no role for.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.hero,
    required this.heroLight,
    required this.heroGlow,
    required this.heroShadow,
    required this.onHero,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.mutedBar,
    required this.shadow,
  });

  /// Background of the one panel per screen that should be noticed first.
  final Color hero;

  /// Where the light falls on that panel.
  final Color heroLight;

  /// A glow in its corner. Not white, which would turn the blue grey.
  final Color heroGlow;
  final Color heroShadow;
  final Color onHero;

  /// Paid and restored states. Readable on cards and on [successContainer].
  final Color success;
  final Color successContainer;

  /// Something to pay that is not late yet.
  final Color warning;
  final Color warningContainer;

  /// Chart bars next to the one that matters. Still visible on cards and on
  /// the accent tint.
  final Color mutedBar;
  final Color shadow;

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => other == null
      ? this
      : AppColors(
          hero: Color.lerp(hero, other.hero, t)!,
          heroLight: Color.lerp(heroLight, other.heroLight, t)!,
          heroGlow: Color.lerp(heroGlow, other.heroGlow, t)!,
          heroShadow: Color.lerp(heroShadow, other.heroShadow, t)!,
          onHero: Color.lerp(onHero, other.onHero, t)!,
          success: Color.lerp(success, other.success, t)!,
          successContainer: Color.lerp(
            successContainer,
            other.successContainer,
            t,
          )!,
          warning: Color.lerp(warning, other.warning, t)!,
          warningContainer: Color.lerp(
            warningContainer,
            other.warningContainer,
            t,
          )!,
          mutedBar: Color.lerp(mutedBar, other.mutedBar, t)!,
          shadow: Color.lerp(shadow, other.shadow, t)!,
        );
}

const _light = AppColors(
  hero: Color(0xFF14308C),
  heroLight: Color(0xFF2F63F0),
  heroGlow: Color(0x994A8CFF),
  heroShadow: Color(0x4D1F4FD8),
  onHero: Color(0xFFFFFFFF),
  success: Color(0xFF12693F),
  successContainer: Color(0xFFD3F3E0),
  warning: Color(0xFF7A4600),
  warningContainer: Color(0xFFFFEBC2),
  mutedBar: Color(0xFF7083B5),
  shadow: Color(0x241B2A5C),
);

const _dark = AppColors(
  hero: Color(0xFF1A2C6E),
  heroLight: Color(0xFF345BD6),
  heroGlow: Color(0x804A7DF5),
  heroShadow: Color(0x00000000),
  onHero: Color(0xFFFFFFFF),
  success: Color(0xFF7FD6A6),
  successContainer: Color(0xFF14382A),
  warning: Color(0xFFFFD48A),
  warningContainer: Color(0xFF45310C),
  mutedBar: Color(0xFF7384B0),
  shadow: Color(0x00000000),
);

ColorScheme _scheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  return ColorScheme.fromSeed(
    seedColor: const Color(0xFF1F4FD8),
    brightness: brightness,
  ).copyWith(
    primary: light ? const Color(0xFF1F4FD8) : const Color(0xFFA9C0FF),
    onPrimary: light ? const Color(0xFFFFFFFF) : const Color(0xFF0B1F5C),
    primaryContainer: light ? const Color(0xFFE6EDFF) : const Color(0xFF22315F),
    onPrimaryContainer: light
        ? const Color(0xFF17388F)
        : const Color(0xFFD5E0FF),
    // Tonal buttons share the accent tint.
    secondaryContainer: light
        ? const Color(0xFFE6EDFF)
        : const Color(0xFF22315F),
    onSecondaryContainer: light
        ? const Color(0xFF17388F)
        : const Color(0xFFD5E0FF),
    // Page background, then cards on top of it.
    surface: light ? const Color(0xFFF3F5FA) : const Color(0xFF0D1220),
    surfaceContainerLowest: light
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF171E30),
    surfaceContainerHighest: light
        ? const Color(0xFFE6EAF3)
        : const Color(0xFF28314A),
    onSurface: light ? const Color(0xFF121A2E) : const Color(0xFFE9EDF7),
    onSurfaceVariant: light ? const Color(0xFF505A73) : const Color(0xFFAAB4CC),
    outlineVariant: light ? const Color(0xFFDDE2EE) : const Color(0xFF2B3550),
    error: light ? const Color(0xFFB3261E) : const Color(0xFFFFB4AB),
    errorContainer: light ? const Color(0xFFFDE7E5) : const Color(0xFF4A1C1A),
    onErrorContainer: light ? const Color(0xFF8C1D18) : const Color(0xFFFFDAD6),
    surfaceTint: Colors.transparent,
  );
}

/// Four sizes (32, 20, 16, 14) and two weights, both a step bolder than usual
/// as [appFont] is a light design. Navigation labels, which have
/// to fit five across, are the only exception.
TextTheme _text(ColorScheme colors) {
  TextStyle style(double size, double height, {bool strong = false}) =>
      TextStyle(
        fontSize: size,
        height: height,
        fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
        letterSpacing: size >= 20 ? -0.3 : 0,
        color: colors.onSurface,
      );
  final display = style(32, 1.2, strong: true);
  final title = style(20, 1.3, strong: true);
  final strong = style(16, 1.4, strong: true);
  final body = style(16, 1.5);
  final small = style(14, 1.4);
  final smallStrong = style(14, 1.4, strong: true);
  return TextTheme(
    displayLarge: display,
    displayMedium: display,
    displaySmall: display,
    headlineLarge: display,
    headlineMedium: display,
    headlineSmall: title,
    titleLarge: title,
    titleMedium: strong,
    titleSmall: smallStrong,
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: small.copyWith(color: colors.onSurfaceVariant),
    labelLarge: strong,
    labelMedium: smallStrong,
    labelSmall: small,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final colors = _scheme(brightness);
  final base = ThemeData(
    colorScheme: colors,
    fontFamily: appFont,
    textTheme: _text(colors),
  );
  // Taken from the finished theme so these styles carry the font family.
  final text = base.textTheme;
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Corner.md),
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corner.md),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    extensions: [brightness == Brightness.light ? _light : _dark],
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: buttonShape,
        textStyle: text.labelLarge,
        // Light from above, so buttons do not look flat.
        backgroundBuilder: (_, states, child) => DecoratedBox(
          decoration: BoxDecoration(
            // The button does not clip this to its shape.
            borderRadius: BorderRadius.circular(Corner.md),
            gradient: states.contains(WidgetState.disabled)
                ? null
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(
                        brightness == Brightness.light
                            ? 0x26FFFFFF
                            : 0x12FFFFFF,
                      ),
                      const Color(0x00FFFFFF),
                    ],
                  ),
          ),
          child: child,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.all(16),
      enabledBorder: border(colors.outlineVariant),
      disabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary, 2),
      errorBorder: border(colors.error),
      focusedErrorBorder: border(colors.error, 2),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceContainerLowest,
      indicatorColor: colors.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall?.copyWith(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w400,
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Corner.lg)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainerLowest,
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.sm),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: buttonShape,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
  );
}
