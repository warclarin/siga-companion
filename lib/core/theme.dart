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
    required this.due,
    required this.dueContainer,
    required this.button,
    required this.onButton,
    required this.bar,
    required this.mutedBar,
    required this.shadow,
  });

  /// Background of the one panel per screen that should be noticed first.
  final Color hero;

  /// Where the light falls on that panel.
  final Color heroLight;

  /// A glow in its corner.
  final Color heroGlow;
  final Color heroShadow;
  final Color onHero;

  /// Paid and restored states. Readable on cards and on [successContainer].
  final Color success;
  final Color successContainer;

  /// Something to pay that is not late yet.
  final Color due;
  final Color dueContainer;

  /// The main button. Brighter than the scheme's primary colour, which has to
  /// be readable as text.
  final Color button;
  final Color onButton;

  /// The chart bar that matters.
  final Color bar;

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
          due: Color.lerp(due, other.due, t)!,
          dueContainer: Color.lerp(dueContainer, other.dueContainer, t)!,
          button: Color.lerp(button, other.button, t)!,
          onButton: Color.lerp(onButton, other.onButton, t)!,
          bar: Color.lerp(bar, other.bar, t)!,
          mutedBar: Color.lerp(mutedBar, other.mutedBar, t)!,
          shadow: Color.lerp(shadow, other.shadow, t)!,
        );
}

/// The orange of the brand, dark enough for a white icon.
const brandOrange = Color(0xFFD96A0B);

// Gold, orange, near-black and navy, after the electric cooperative's own
// posters. Statuses keep to colours that are not the brand's: navy for due,
// green for paid and a cool red for overdue.

const _light = AppColors(
  hero: Color(0xFFF99A1C),
  heroLight: Color(0xFFFFD42E),
  heroGlow: Color(0x99FFE45C),
  heroShadow: Color(0x59F99A1C),
  onHero: Color(0xFF231F1A),
  success: Color(0xFF12693F),
  successContainer: Color(0xFFD3F3E0),
  due: Color(0xFF1B3A7A),
  dueContainer: Color(0xFFE0E9FB),
  button: Color(0xFFF78F1E),
  onButton: Color(0xFF231F1A),
  bar: brandOrange,
  mutedBar: Color(0xFF9A8468),
  shadow: Color(0x245C3D1B),
);

const _dark = AppColors(
  hero: Color(0xFFDB7A12),
  heroLight: Color(0xFFF2B822),
  heroGlow: Color(0x66FFE27A),
  heroShadow: Color(0x00000000),
  onHero: Color(0xFF1E1509),
  success: Color(0xFF7FD6A6),
  successContainer: Color(0xFF14382A),
  due: Color(0xFFB5CCFF),
  dueContainer: Color(0xFF1C3161),
  button: Color(0xFFFFB347),
  onButton: Color(0xFF2B1700),
  bar: Color(0xFFFFB347),
  mutedBar: Color(0xFF9A8A73),
  shadow: Color(0x00000000),
);

ColorScheme _scheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  return ColorScheme.fromSeed(
    seedColor: brandOrange,
    brightness: brightness,
  ).copyWith(
    primary: light ? const Color(0xFFBF4E05) : const Color(0xFFFFBE5C),
    onPrimary: light ? const Color(0xFFFFFFFF) : const Color(0xFF3A1D00),
    primaryContainer: light ? const Color(0xFFFFEDC9) : const Color(0xFF47300F),
    onPrimaryContainer: light
        ? const Color(0xFF7A3300)
        : const Color(0xFFFFDFAE),
    // Tonal buttons share the accent tint.
    secondaryContainer: light
        ? const Color(0xFFFFEDC9)
        : const Color(0xFF47300F),
    onSecondaryContainer: light
        ? const Color(0xFF7A3300)
        : const Color(0xFFFFDFAE),
    // Page background, then cards on top of it.
    surface: light ? const Color(0xFFFFFAEE) : const Color(0xFF14110C),
    surfaceContainerLowest: light
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF201B14),
    surfaceContainerHighest: light
        ? const Color(0xFFF1EADB)
        : const Color(0xFF383024),
    onSurface: light ? const Color(0xFF231F1A) : const Color(0xFFF5EFE4),
    onSurfaceVariant: light ? const Color(0xFF625A4E) : const Color(0xFFBFB5A4),
    outlineVariant: light ? const Color(0xFFEBE2D0) : const Color(0xFF3C3428),
    error: light ? const Color(0xFFB3142B) : const Color(0xFFFFB2BC),
    errorContainer: light ? const Color(0xFFFDE4E8) : const Color(0xFF4D1620),
    onErrorContainer: light ? const Color(0xFF8E0F24) : const Color(0xFFFFD9DE),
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

/// For a [FilledButton] next to a more important one.
ButtonStyle quietButtonStyle(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: colors.secondaryContainer,
    foregroundColor: colors.onSecondaryContainer,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final colors = _scheme(brightness);
  final app = brightness == Brightness.light ? _light : _dark;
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
    extensions: [app],
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: app.button,
        foregroundColor: app.onButton,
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
