import 'package:material_ui/material_ui.dart';

import '../language.dart';
import '../format.dart';
import '../theme.dart';

/// The standard card: a thin outline and a faint shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Gap.md),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(Corner.lg);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.of(context).shadow,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// The one panel per screen that should be noticed first. Text and icons
/// inside default to the panel's own foreground colour. Fades to a [child] of
/// another type or key.
class HeroPanel extends StatelessWidget {
  const HeroPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          bodyColor: colors.onHero,
          displayColor: colors.onHero,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Corner.lg),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.heroLight, colors.hero],
          ),
          boxShadow: [
            BoxShadow(
              color: colors.heroShadow,
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: DecoratedBox(
          // A soft glow in the corner, away from the text.
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Corner.lg),
            gradient: RadialGradient(
              center: Alignment.topRight,
              radius: 1.2,
              colors: [colors.heroGlow, colors.heroGlow.withValues(alpha: 0)],
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            textStyle: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onHero,
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: colors.onHero),
              child: Padding(
                padding: const EdgeInsets.all(Gap.lg),
                child: SmoothSize(
                  child: AnimatedSwitcher(
                    duration: motion(context, 300),
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.passthrough,
                      children: [...previous, ?current],
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grows and shrinks with its [child] instead of jumping.
class SmoothSize extends StatelessWidget {
  const SmoothSize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOutCubic,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// An amount in pesos that counts up or down to a new [value].
class CountingAmount extends StatelessWidget {
  const CountingAmount(this.value, {super.key});

  final double value;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(end: value),
    duration: motion(context, 600),
    curve: Curves.easeOutCubic,
    // A screen reader only gets the final amount.
    builder: (_, shown, _) => Semantics(
      label: formatPeso(value),
      excludeSemantics: true,
      child: AmountText(formatPeso(shown)),
    ),
  );
}

/// A large number that shrinks to fit instead of wrapping. Digits have equal
/// widths, so amounts line up.
class AmountText extends StatelessWidget {
  const AmountText(this.text, {super.key, this.style});

  final String text;

  /// Defaults to the 32-point display size.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      text,
      style: (style ?? Theme.of(context).textTheme.displaySmall)?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

enum Tone { neutral, accent, success, due, danger }

extension ToneColors on Tone {
  (Color background, Color foreground) resolve(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return switch (this) {
      Tone.neutral => (scheme.surfaceContainerHighest, scheme.onSurface),
      Tone.accent => (scheme.primaryContainer, scheme.onPrimaryContainer),
      Tone.success => (colors.successContainer, colors.success),
      Tone.due => (colors.dueContainer, colors.due),
      Tone.danger => (scheme.errorContainer, scheme.onErrorContainer),
    };
  }
}

/// A short status. Always has words and an icon, never colour alone.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.icon,
    this.tone = Tone.neutral,
  });

  final String label;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tone.resolve(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(Corner.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground, applyTextScaling: true),
          const SizedBox(width: Gap.xs),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// A decorative icon on a soft square, in a [tone] or a [color] of its own.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.tone = Tone.accent,
    this.color,
    this.size = 48,
  });

  final IconData icon;
  final Tone tone;

  /// Readable on a white card. Lightened in the dark.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    final (background, foreground) = color == null
        ? tone.resolve(context)
        : (
            color.withValues(alpha: 0.12),
            Theme.of(context).brightness == Brightness.light
                ? color
                : Color.lerp(color, Colors.white, 0.45)!,
          );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size / 3),
        ),
        child: Icon(icon, size: size / 2, color: foreground),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.action});

  final String title;
  final String? subtitle;

  /// A button on the title's line, with its own space around it.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final heading = Semantics(
      header: true,
      child: Text(title, style: text.titleLarge),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: action == null ? 12 : Gap.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (action case final action?)
            SpreadRow(heading, action)
          else
            heading,
          if (subtitle case final subtitle?)
            Text(subtitle, style: text.bodySmall),
        ],
      ),
    );
  }
}

/// This app has no tie to any electric cooperative, and says so.
class UnofficialNote extends StatelessWidget {
  const UnofficialNote({super.key});

  @override
  Widget build(BuildContext context) => Text(
    t(
      'Unofficial app. Works without internet.',
      'Hindi opisyal na app. Gumagana kahit walang internet.',
    ),
    style: Theme.of(context).textTheme.bodySmall,
    textAlign: TextAlign.center,
  );
}

/// Says why a list is empty and what happens next.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon,
    this.image,
    required this.title,
    required this.message,
    this.tone = Tone.accent,
  }) : assert((icon == null) != (image == null), 'Give an icon or an image');

  final IconData? icon;

  /// Shown in place of an icon.
  final Widget? image;
  final String title;
  final String message;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(Gap.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          image ??
              IconTile(
                icon!,
                tone: tone,
                color: tone == Tone.accent ? brandOrange : null,
                size: 72,
              ),
          const SizedBox(height: Gap.lg),
          Text(title, style: text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: Gap.sm),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Keeps a screen's main action within thumb reach. Place it below the
/// scrolling content.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      border: Border(
        top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.md),
        child: child,
      ),
    ),
  );
}

/// Pushes two items to opposite edges, or stacks them when they do not fit.
class SpreadRow extends StatelessWidget {
  const SpreadRow(this.start, this.end, {super.key});

  final Widget start;
  final Widget end;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Gap.md,
      runSpacing: Gap.xs,
      children: [start, end],
    ),
  );
}

/// The "all paid" check mark for a [HeroPanel]. Pops in once, unless the user
/// has turned animations off.
class SuccessMark extends StatelessWidget {
  const SuccessMark({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final icon = ExcludeSemantics(
      child: CircleAvatar(
        radius: 24,
        backgroundColor: colors.onHero,
        child: Icon(Icons.check, size: 32, color: colors.hero),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return icon;
    return TweenAnimationBuilder(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.5 + t / 2, child: child),
      ),
      child: icon,
    );
  }
}

/// What a [HeroPanel] says when there is nothing left to pay.
class AllPaidUp extends StatelessWidget {
  const AllPaidUp({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(alignment: AlignmentDirectional.centerStart, child: SuccessMark()),
      SizedBox(height: 12),
      AmountText(t('All paid up', 'Bayad na lahat')),
      SizedBox(height: Gap.xs),
      Text(
        t(
          'Nothing to pay. Enjoy your day!',
          'Wala kang babayaran. Magandang araw!',
        ),
      ),
    ],
  );
}

/// Says why a form could not be saved. Read out as soon as it appears.
class ErrorMessage extends StatelessWidget {
  const ErrorMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = Tone.danger.resolve(context);
    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(Corner.md),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: foreground),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(message, style: TextStyle(color: foreground)),
            ),
          ),
        ],
      ),
    );
  }
}
