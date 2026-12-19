import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// The dark theme, for anything drawn on the cluster panel.
final ThemeData clusterTheme = buildTheme(Brightness.dark);

/// The instrument-cluster panel: graphite in both themes, with a faint lime
/// glow. Widgets inside it get the dark theme.
class ClusterPanel extends StatelessWidget {
  const ClusterPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 20, 22, 22),
    this.glow = const Alignment(0.9, -1.1),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Where the lime glow sits.
  final Alignment glow;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.hero),
        boxShadow: brand.heroShadow,
        border: brand.isDark
            ? Border.all(color: Palette.lime.withValues(alpha: 0.10))
            : null,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Palette.clusterTop, Palette.clusterBottom],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.hero),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: glow,
              radius: 1.1,
              colors: [
                Palette.lime.withValues(alpha: 0.16),
                Palette.lime.withValues(alpha: 0.0),
              ],
            ),
          ),
          child: Theme(
            data: clusterTheme,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Palette.clusterText),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card on the page: white on warm neutral, or graphite with a hairline.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.xl),
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final radius = BorderRadius.circular(Radii.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: color == null ? brand.cardShadow : null,
      ),
      child: Material(
        color: color ?? brand.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: brand.isDark && color == null
              ? BorderSide(color: brand.hairline)
              : BorderSide.none,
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

/// Small capitals over a figure: "YOUR MILEAGE".
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: eyebrowStyle(color ?? Brand.of(context).muted),
  );
}

/// A section title, with an optional action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, Space.xxl, 0, Space.sm),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 20),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

/// A figure with ₹ set in Roboto (Barlow has none), a little smaller.
/// "₹1,208", "₹3.29–3.93".
class MoneyFigure extends StatelessWidget {
  const MoneyFigure(
    this.text, {
    super.key,
    required this.size,
    this.color,
    this.weight = FontWeight.w700,
    this.suffix,
  });

  /// The text, ₹ signs included.
  final String text;
  final double size;
  final Color? color;
  final FontWeight weight;

  /// Smaller text after the figure: " /km".
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Theme.of(context).colorScheme.onSurface;
    final figure = figureStyle(size, weight: weight, color: color);
    final rupee = TextStyle(
      fontFamily: 'Roboto',
      fontSize: size * 0.72,
      fontWeight: FontWeight.w600,
      color: color,
    );
    final parts = text.split('₹');
    return Text.rich(
      TextSpan(
        children: [
          for (final (i, part) in parts.indexed) ...[
            if (i > 0) TextSpan(text: '₹', style: rupee),
            if (part.isNotEmpty) TextSpan(text: part, style: figure),
          ],
          if (suffix != null)
            TextSpan(
              text: suffix,
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w600,
                color: color.withValues(alpha: 0.7),
              ),
            ),
        ],
      ),
    );
  }
}

/// A labelled figure: "Fuel cost" / "₹3.29–3.93" / "per km".
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final String? caption;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: brand.accent),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: brand.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: MoneyFigure(value, size: 28, weight: FontWeight.w700),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              style: theme.textTheme.bodySmall?.copyWith(color: brand.muted),
            ),
          ],
        ],
      ),
    );
  }
}

enum Tone { neutral, positive, caution, attention }

(Color, Color) toneColors(BuildContext context, Tone tone) {
  final brand = Brand.of(context);
  final scheme = Theme.of(context).colorScheme;
  return switch (tone) {
    Tone.neutral => (scheme.surfaceContainer, scheme.onSurfaceVariant),
    Tone.positive => (brand.limeTint, brand.onLimeTint),
    Tone.caution => (brand.cautionTint, brand.caution),
    Tone.attention => (brand.attentionTint, brand.attention),
  };
}

/// One short line on Home or Garage: a tinted icon, a title, a detail.
class AttentionRow extends StatelessWidget {
  const AttentionRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = Tone.neutral,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Tone tone;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (tint, ink) = toneColors(context, tone);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.sm),
      child: SurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: ink, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Brand.of(context).muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ?trailing,
            if (trailing == null && onTap != null)
              Icon(Icons.chevron_right_rounded, color: Brand.of(context).muted),
          ],
        ),
      ),
    );
  }
}

/// A small rounded label: "Done", "Due soon".
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key, this.tone = Tone.neutral, this.icon});

  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (tint, ink) = toneColors(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: ink),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// The main action: lime with graphite text, full width.
class BrandButton extends StatelessWidget {
  const BrandButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: Palette.lime,
      foregroundColor: Palette.onLime,
      disabledBackgroundColor: Palette.lime.withValues(alpha: 0.5),
      disabledForegroundColor: Palette.onLime.withValues(alpha: 0.6),
      minimumSize: const Size.fromHeight(56),
      textStyle: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
    ),
    onPressed: busy || onPressed == null
        ? null
        : () {
            HapticFeedback.lightImpact();
            onPressed!();
          },
    child: busy
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Palette.onLime,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 22),
                const SizedBox(width: 10),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          ),
  );
}

/// A calm empty state: an icon in a soft disc, a title, a line, an action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: brand.limeTint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: brand.onLimeTint),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: brand.muted),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// A number that counts up to [value] once, unless animations are off.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.format,
    required this.style,
    this.duration = const Duration(milliseconds: 1100),
    this.delay = Duration.zero,
  });

  final double value;
  final String Function(double) format;
  final TextStyle style;
  final Duration duration;
  final Duration delay;

  @override
  Widget build(BuildContext context) => CountUpText(
    text: (t) => format(value * t),
    style: style,
    duration: duration,
    delay: delay,
  );
}

/// Text that counts up once: [text] is called with 0 → 1 (eased), or just
/// with 1 when animations are off. For a range, both ends count together.
class CountUpText extends StatelessWidget {
  const CountUpText({
    super.key,
    required this.text,
    required this.style,
    this.duration = const Duration(milliseconds: 1100),
    this.delay = Duration.zero,
  });

  final String Function(double t) text;
  final TextStyle style;
  final Duration duration;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (!Motion.enabled(context)) return Text(text(1), style: style);
    final total = duration + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, t, _) {
        final eased = Interval(
          start,
          1,
          curve: Curves.easeOutCubic,
        ).transform(t);
        return Text(text(eased), style: style);
      },
    );
  }
}

/// Fades and lifts [child] in after [delay], once.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 12,
  });

  final Widget child;
  final Duration delay;
  final double offset;

  @override
  Widget build(BuildContext context) {
    if (!Motion.enabled(context)) return child;
    final total = Motion.enter + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      child: child,
      builder: (context, t, child) {
        final v = Interval(start, 1, curve: Motion.enterCurve).transform(t);
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, offset * (1 - v)),
            child: child,
          ),
        );
      },
    );
  }
}

/// The newest message replaces any still showing.
void tell(BuildContext context, String text, {IconData? icon}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(snack(text, icon: icon));
}

SnackBar snack(String text, {IconData? icon}) => SnackBar(
  content: Row(
    children: [
      if (icon != null) ...[
        Icon(icon, color: Palette.lime, size: 20),
        const SizedBox(width: 12),
      ],
      Expanded(child: Text(text)),
    ],
  ),
);
