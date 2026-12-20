import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'components.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// A milestone's big moment (owner, v4.1.4: "a big confetti blast"): the
/// badge on graphite while confetti bursts from both bottom corners. Drawn
/// in code, no package. With "Remove animations" the confetti is simply
/// there, already settled.
class MilestoneCelebration extends StatefulWidget {
  const MilestoneCelebration({super.key, required this.milestone});

  final Milestone milestone;

  @override
  State<MilestoneCelebration> createState() => _MilestoneCelebrationState();
}

class _MilestoneCelebrationState extends State<MilestoneCelebration>
    with SingleTickerProviderStateMixin {
  late final _blast = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_blast.isAnimating || _blast.isCompleted) return;
    if (Motion.enabled(context)) {
      HapticFeedback.heavyImpact();
      _blast.forward();
    } else {
      _blast.value = 0.55; // mid-air, still
    }
  }

  @override
  void dispose() {
    _blast.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.milestone;
    return Theme(
      data: clusterTheme,
      child: Scaffold(
        backgroundColor: Palette.clusterBottom,
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.2),
                    radius: 0.8,
                    colors: [
                      Palette.lime.withValues(alpha: 0.18),
                      Palette.clusterBottom.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(Space.xxl),
                child: Column(
                  children: [
                    const Spacer(),
                    ScaleTransition(
                      scale: CurvedAnimation(
                        parent: _blast,
                        curve: const Interval(
                          0,
                          0.25,
                          curve: Curves.elasticOut,
                        ),
                      ),
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Palette.lime,
                        ),
                        child: Icon(
                          milestoneIcon(m.kind),
                          size: 68,
                          color: Palette.onLime,
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.xxl),
                    Text(
                      'Milestone!',
                      style: figureStyle(
                        20,
                        weight: FontWeight.w600,
                        color: Palette.lime,
                      ),
                    ),
                    const SizedBox(height: Space.sm),
                    Text(
                      milestoneTitle(m.kind),
                      textAlign: TextAlign.center,
                      style: figureStyle(
                        38,
                        weight: FontWeight.w700,
                        color: Palette.clusterText,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: Space.md),
                    Text(
                      milestoneDetail(m.kind),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Palette.clusterMuted,
                        fontSize: 17,
                        height: 1.4,
                      ),
                    ),
                    const Spacer(),
                    BrandButton(
                      label: 'Nice',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: ConfettiPainter(_blast)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens [MilestoneCelebration] full screen.
Future<void> celebrate(BuildContext context, Milestone milestone) =>
    Navigator.push<void>(
      context,
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: Motion.of(context, Motion.enter),
        pageBuilder: (_, _, _) => MilestoneCelebration(milestone: milestone),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );

/// Confetti from both bottom corners: paper bits that fly up, tumble and
/// fall, fading at the end. Deterministic (same burst every time).
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  static const _colors = [
    Palette.lime,
    Palette.accuracyGood,
    Palette.accuracyRough,
    Color(0xFF3987E5),
    Color(0xFFF2F3EF),
    Color(0xFFF18A59),
  ];

  static final List<_Bit> _bits = () {
    final random = math.Random(7);
    return [
      for (var i = 0; i < 160; i++)
        _Bit(
          fromLeft: i.isEven,
          angle: 0.95 + random.nextDouble() * 0.6, // radians above flat
          speed: 1.25 + random.nextDouble() * 0.95,
          spin: (random.nextDouble() - 0.5) * 18,
          size: 5 + random.nextDouble() * 7,
          color: _colors[random.nextInt(_colors.length)],
          round: random.nextInt(4) == 0,
          delay: random.nextDouble() * 0.12,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0) return;
    final paint = Paint();
    for (final bit in _bits) {
      final local = ((t - bit.delay) / (1 - bit.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      // Time in "seconds" of a little physics: launch, drag, gravity.
      final s = local * 2.2;
      final v = bit.speed * size.height;
      final dir = bit.fromLeft ? 1.0 : -1.0;
      final vx = math.cos(bit.angle) * v * dir * 0.55;
      final vy = -math.sin(bit.angle) * v;
      final drag = (1 - math.exp(-1.6 * s)) / 1.6;
      final x = (bit.fromLeft ? 0.0 : size.width) + vx * drag;
      final y = size.height + vy * drag + 0.5 * 0.42 * size.height * s * s;
      if (y > size.height + 20) continue;
      final fade = local < 0.8 ? 1.0 : (1 - (local - 0.8) / 0.2);
      paint.color = bit.color.withValues(alpha: fade.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(bit.spin * s);
      if (bit.round) {
        canvas.drawCircle(Offset.zero, bit.size / 2.4, paint);
      } else {
        // Flutters: the paper's width shrinks and grows as it turns.
        final flip = math.cos(bit.spin * s * 1.7).abs() * 0.8 + 0.2;
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: bit.size * flip,
            height: bit.size * 0.55,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _Bit {
  const _Bit({
    required this.fromLeft,
    required this.angle,
    required this.speed,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
    required this.delay,
  });

  final bool fromLeft;
  final double angle;
  final double speed;
  final double spin;
  final double size;
  final Color color;
  final bool round;
  final double delay;
}
