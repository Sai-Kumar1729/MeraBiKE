import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'components.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Accuracy as three segments: Rough ▮▯▯, Good ▮▮▯, Very good ▮▮▮, with
/// its name beside it (never the segments alone). On graphite the filled
/// segments take the accuracy's colour: amber, mint, lime.
class AccuracyMeter extends StatelessWidget {
  const AccuracyMeter({
    super.key,
    required this.confidence,
    this.showLabel = true,
    this.prefix = 'Accuracy: ',
  });

  final Confidence confidence;
  final bool showLabel;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final filled = confidence.index + 1;
    final onDark = Theme.of(context).brightness == Brightness.dark;
    final on = onDark ? accuracyColor(confidence) : brand.accent;
    final off = onDark ? Palette.clusterTrack : Palette.lightContainerHighest;
    return Semantics(
      label: '$prefix${accuracyLabel(confidence)}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            Container(
              width: 16,
              height: 6,
              decoration: BoxDecoration(
                color: i < filled ? on : off,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 3),
          ],
          if (showLabel) ...[
            const SizedBox(width: 6),
            Text(
              '$prefix${accuracyLabel(confidence)}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The headline mileage on graphite: the range in the accuracy's colour
/// (amber, mint), or one lime number once accuracy is Very good. It
/// counts up once, unless animations are off.
class MileageHeadline extends StatelessWidget {
  const MileageHeadline({
    super.key,
    required this.value,
    required this.band,
    required this.confidence,
    this.size = 64,
    this.animate = true,
    this.alignment = AlignmentDirectional.centerStart,
  });

  final double value;
  final KmplBand band;
  final Confidence confidence;

  /// Font size of one number; a range is drawn a little smaller.
  final double size;
  final bool animate;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final single = isSingleFigure(confidence);
    final style = figureStyle(
      single ? size : size * 0.8,
      weight: FontWeight.w700,
      color: accuracyColor(confidence),
      height: 1,
      letterSpacing: single ? -1.5 : -1,
    );
    String text(double t) {
      if (single) return kmpl(value * t);
      final high = band.high;
      return high == null
          ? '${kmpl(band.low * t)}+'
          : '${kmpl(band.low * t)}–${kmpl(high * t)}';
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          animate
              ? CountUpText(text: text, style: style)
              : Text(text(1), style: style),
          const SizedBox(width: 8),
          Text(
            'km/L',
            style: figureStyle(size * 0.32, color: Palette.clusterMuted),
          ),
        ],
      ),
    );
  }
}

/// How much fuel a result rests on, as three coloured zones on graphite:
/// Rough (under 4 L, amber), Good (4–8 L, mint), Very good (above 8 L,
/// lime). The zones fill up to the litres measured, and the current
/// zone's name is lit. It says at a glance why the result is still a
/// range, and how far it is to one number.
class AccuracyScale extends StatelessWidget {
  const AccuracyScale({super.key, required this.litres, this.animate = true});

  final double litres;
  final bool animate;

  /// Where the scale ends: Very good gets as much room as the other two.
  static const _end = Confidence.highAboveLitres * 1.5;

  @override
  Widget build(BuildContext context) {
    final now = Confidence.forLitres(litres);
    final label = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: Palette.clusterMuted,
    );
    Widget zone(Confidence c) => Expanded(
      child: Text(
        accuracyLabel(c),
        textAlign: switch (c) {
          Confidence.low => TextAlign.start,
          Confidence.medium => TextAlign.center,
          Confidence.high => TextAlign.end,
        },
        style: c == now
            ? label.copyWith(
                color: accuracyColor(c),
                fontWeight: FontWeight.w800,
              )
            : label,
      ),
    );
    return Semantics(
      label:
          'Accuracy: ${accuracyLabel(now)}, '
          '${litres.toStringAsFixed(1)} litres measured',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: animate ? 0 : 1, end: 1),
            duration: Motion.of(context, const Duration(milliseconds: 900)),
            curve: Motion.enterCurve,
            builder: (context, t, _) => CustomPaint(
              size: const Size.fromHeight(16),
              painter: _ScalePainter(
                share: (litres / _end).clamp(0.0, 1.0) * t,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              zone(Confidence.low),
              zone(Confidence.medium),
              zone(Confidence.high),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScalePainter extends CustomPainter {
  _ScalePainter({required this.share});

  /// How far along the scale the litres reach, 0–1.
  final double share;

  static const _gap = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final zones = [
      (Palette.accuracyRough, 0.0, 1 / 3),
      (Palette.accuracyGood, 1 / 3, 2 / 3),
      (Palette.accuracyVeryGood, 2 / 3, 1.0),
    ];
    for (final (color, from, to) in zones) {
      final left = size.width * from + (from == 0 ? 0 : _gap / 2);
      final right = size.width * to - (to == 1 ? 0 : _gap / 2);
      final track = RRect.fromLTRBR(
        left,
        y - 4,
        right,
        y + 4,
        const Radius.circular(4),
      );
      canvas.drawRRect(track, Paint()..color = color.withValues(alpha: 0.18));
      final filledTo = (size.width * share).clamp(left, right);
      if (filledTo > left) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            left,
            y - 4,
            filledTo,
            y + 4,
            const Radius.circular(4),
          ),
          Paint()..color = color,
        );
      }
    }
    // The rider's place on the scale.
    final x = (size.width * share).clamp(6.0, size.width - 6);
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = Palette.clusterText);
    canvas.drawCircle(Offset(x, y), 4, Paint()..color = Palette.clusterBottom);
  }

  @override
  bool shouldRepaint(_ScalePainter old) => old.share != share;
}

/// The measuring ring: litres logged since the checkpoint, against the
/// 4 L (Good) and 8 L (Very good) marks.
class MeasureRing extends StatelessWidget {
  const MeasureRing({
    super.key,
    required this.litres,
    required this.size,
    required this.child,
  });

  final double litres;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final target = Confidence.highAboveLitres;
    return Semantics(
      label: '${litres.toStringAsFixed(1)} litres logged since the checkpoint',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (litres / target).clamp(0.0, 1.0)),
        duration: Motion.of(context, const Duration(milliseconds: 1000)),
        curve: Motion.enterCurve,
        builder: (context, value, child) => CustomPaint(
          size: Size.square(size),
          painter: RingPainter(
            value: value,
            ticks: const [Confidence.mediumFromLitres / 8],
          ),
          child: SizedBox.square(
            dimension: size,
            child: Center(child: child),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// A lime ring on a graphite track. [ticks] are fractions marked on it.
class RingPainter extends CustomPainter {
  RingPainter({
    required this.value,
    this.ticks = const [],
    this.stroke = 12,
    this.glow = true,
    this.color = Palette.lime,
  });

  final double value;

  /// The filled arc: lime, or the accuracy colour on the reveal.
  final Color color;
  final List<double> ticks;
  final double stroke;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - stroke / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Palette.clusterTrack
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value > 0) {
      final sweep = 2 * math.pi * value;
      if (glow) {
        canvas.drawArc(
          rect,
          -math.pi / 2,
          sweep,
          false,
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..shader = SweepGradient(
            colors: [Color.lerp(color, Palette.clusterBottom, 0.3)!, color],
            stops: [0, value.clamp(0.01, 1.0)],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final tick in ticks) {
      final angle = -math.pi / 2 + 2 * math.pi * tick;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + dir * (radius - stroke / 2 - 3),
        center + dir * (radius + stroke / 2 + 3),
        Paint()
          ..color = Palette.clusterMuted
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.value != value || old.color != color;
}

/// The bike's gauge with the checkpoint bar lit and flagged, on graphite:
/// Home's first steps and the tour.
class CheckpointGauge extends StatelessWidget {
  const CheckpointGauge({
    super.key,
    required this.level,
    required this.gaugeBars,
    this.barHeight = 12,
  });

  final AnchorLevel level;
  final int gaugeBars;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    final full = level.kind == AnchorKind.full;
    final at = full ? gaugeBars : level.bars ?? 1;
    return Semantics(
      label: 'Your checkpoint: ${levelLabel(level)}',
      excludeSemantics: true,
      child: Row(
        children: [
          Text('E', style: figureStyle(14, color: Palette.clusterMuted)),
          const SizedBox(width: 8),
          for (var bar = 1; bar <= gaugeBars; bar++) ...[
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: barHeight + 6,
                    child: bar == at
                        ? Icon(
                            Icons.flag_rounded,
                            size: barHeight + 4,
                            color: Palette.lime,
                          )
                        : null,
                  ),
                  Container(
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: bar <= at ? Palette.lime : Palette.clusterTrack,
                      borderRadius: BorderRadius.circular(barHeight / 3),
                    ),
                  ),
                ],
              ),
            ),
            if (bar < gaugeBars) const SizedBox(width: 4),
          ],
          const SizedBox(width: 8),
          Text('F', style: figureStyle(14, color: Palette.clusterMuted)),
        ],
      ),
    );
  }
}

/// The fuel gauge as the rider sees it on the bike: a row of bars from E to
/// F. Tap the bars showing before filling; the checkpoint level carries a
/// flag. "Full" and "Didn't look" sit beside it.
class FuelGaugePicker extends StatelessWidget {
  const FuelGaugePicker({
    super.key,
    required this.gaugeBars,
    required this.bars,
    required this.full,
    required this.checkpoint,
    required this.onChanged,
  });

  /// Bars on this bike's gauge.
  final int gaugeBars;

  /// Bars read before filling; null when not read (or full).
  final int? bars;
  final bool full;

  /// The rider's checkpoint level, marked with a flag.
  final AnchorLevel checkpoint;

  /// (bars, full): (null, false) is "didn't look".
  final void Function(int? bars, bool full) onChanged;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    final flagAt = checkpoint.kind == AnchorKind.prefill
        ? checkpoint.bars
        : null;

    Widget segment(int value) {
      final selected = !full && bars == value;
      final lit = !full && bars != null && value <= bars! && value > 0;
      final isFlag = flagAt == value;
      final label = value == 1 ? '1 bar' : '$value bars';
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label + (isFlag ? ', your checkpoint' : ''),
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('gauge-$value'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(value, false);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                children: [
                  SizedBox(
                    height: 18,
                    child: isFlag
                        ? Icon(
                            Icons.flag_rounded,
                            size: 16,
                            color: brand.accent,
                          )
                        : null,
                  ),
                  AnimatedContainer(
                    duration: Motion.of(context, Motion.press),
                    height: 44,
                    decoration: BoxDecoration(
                      color: lit || (value == 0 && selected)
                          ? (value == 0 ? brand.attentionTint : Palette.lime)
                          : theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        width: 2,
                        color: selected
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$value',
                      style: figureStyle(
                        18,
                        weight: FontWeight.w700,
                        color: lit
                            ? Palette.onLime
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final reading = full
        ? 'Filled to full'
        : bars == null
        ? "Didn't look"
        : bars == 1
        ? '1 bar'
        : '$bars bars';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12, right: 6),
              child: Text('E', style: figureStyle(15, color: brand.muted)),
            ),
            for (var v = 0; v <= gaugeBars; v++) segment(v),
            Padding(
              padding: const EdgeInsets.only(bottom: 12, left: 6),
              child: Text('F', style: figureStyle(15, color: brand.muted)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          reading,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 12),
        // Chips wrap, so large text never squeezes them.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const ValueKey('gauge-full'),
              label: const Text('Filled to full'),
              avatar: checkpoint.kind == AnchorKind.full
                  ? Icon(Icons.flag_rounded, size: 16, color: brand.accent)
                  : null,
              selected: full,
              onSelected: (_) => onChanged(null, true),
            ),
            ChoiceChip(
              key: const ValueKey('gauge-skip'),
              label: const Text("Didn't look"),
              selected: !full && bars == null,
              onSelected: (_) => onChanged(null, false),
            ),
          ],
        ),
      ],
    );
  }
}

/// A thin progress bar with a rounded fill.
class ThinProgress extends StatelessWidget {
  const ThinProgress({
    super.key,
    required this.value,
    this.color,
    this.track,
    this.height = 6,
  });

  final double value;
  final Color? color;
  final Color? track;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: track ?? scheme.surfaceContainerHigh),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
              duration: Motion.of(context, const Duration(milliseconds: 700)),
              curve: Motion.enterCurve,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color ?? Brand.of(context).accent,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
