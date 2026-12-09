import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// A commuter motorcycle in line art, drawn in code: the garage's picture of
/// the rider's bike. Lime tank and headlight; [ink] for the frame.
class BikeArt extends StatelessWidget {
  const BikeArt({
    super.key,
    this.width = 240,
    this.ink = const Color(0xFFD3D8D3),
    this.tire = const Color(0xFF2A3034),
    this.accent = Palette.lime,
  });

  final double width;
  final Color ink;
  final Color tire;
  final Color accent;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * 140 / 240),
      painter: _BikePainter(ink: ink, tire: tire, accent: accent),
    ),
  );
}

class _BikePainter extends CustomPainter {
  _BikePainter({required this.ink, required this.tire, required this.accent});

  final Color ink;
  final Color tire;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 240, size.height / 140);
    Paint line(double width, [Color? color]) => Paint()
      ..color = color ?? ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Paint fill(Color color) => Paint()..color = color;

    const rear = Offset(58, 102);
    const front = Offset(186, 102);

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(122, 131), width: 200, height: 8),
      fill(Colors.black.withValues(alpha: 0.28)),
    );

    // Wheels: tyre, rim, spokes and hub.
    for (final c in [rear, front]) {
      canvas.drawCircle(c, 26, line(8, tire));
      canvas.drawCircle(c, 29.5, line(1.2, ink.withValues(alpha: 0.35)));
      canvas.drawCircle(c, 18, line(1.6));
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5;
        canvas.drawLine(
          c,
          c + Offset(18 * math.cos(a), 18 * math.sin(a)),
          line(1.2, ink.withValues(alpha: 0.55)),
        );
      }
      canvas.drawCircle(c, 4.5, fill(ink));
    }
    // Front disc brake.
    canvas.drawCircle(front, 9, line(1.6, accent));

    // Rear fender and front mudguard.
    canvas.drawArc(
      Rect.fromCircle(center: rear, radius: 34),
      3.5,
      1.55,
      false,
      line(3.5),
    );
    canvas.drawArc(
      Rect.fromCircle(center: front, radius: 33),
      3.45,
      1.5,
      false,
      line(3.5),
    );

    // Swingarm and rear shock.
    canvas.drawLine(rear, const Offset(106, 94), line(5));
    canvas.drawLine(const Offset(72, 96), const Offset(84, 68), line(3.5));

    // Exhaust.
    final exhaust = Path()
      ..moveTo(128, 104)
      ..quadraticBezierTo(112, 116, 92, 115)
      ..lineTo(40, 112);
    canvas.drawPath(exhaust, line(6, ink.withValues(alpha: 0.85)));
    canvas.drawLine(
      const Offset(40, 112),
      const Offset(34, 109),
      line(6, ink.withValues(alpha: 0.85)),
    );

    // Engine block with cooling fins.
    final engine = RRect.fromRectAndRadius(
      const Rect.fromLTWH(98, 78, 38, 28),
      const Radius.circular(7),
    );
    canvas.drawRRect(engine, fill(tire));
    canvas.drawRRect(engine, line(2));
    for (var i = 0; i < 4; i++) {
      final x = 106.0 + i * 7;
      canvas.drawLine(Offset(x, 82), Offset(x, 92), line(1.4));
    }

    // Frame: head stock down to the engine, and the seat rail.
    canvas.drawLine(const Offset(160, 50), const Offset(118, 82), line(5));
    canvas.drawLine(const Offset(110, 68), const Offset(54, 64), line(3.5));

    // Side panel.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(80, 66, 24, 16),
        const Radius.circular(5),
      ),
      fill(ink.withValues(alpha: 0.22)),
    );

    // Seat.
    final seat = Path()
      ..moveTo(56, 60)
      ..cubicTo(70, 50, 96, 51, 114, 56)
      ..lineTo(112, 63)
      ..cubicTo(94, 61, 72, 62, 56, 66)
      ..close();
    canvas.drawPath(seat, fill(tire));
    canvas.drawPath(seat, line(2));

    // Tail and tail lamp.
    canvas.drawLine(const Offset(56, 62), const Offset(40, 58), line(4));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(33, 54, 9, 6),
        const Radius.circular(2),
      ),
      fill(const Color(0xFFEC835A)),
    );

    // Fuel tank: the lime heart of the drawing.
    final tank = Path()
      ..moveTo(112, 58)
      ..cubicTo(116, 44, 146, 38, 162, 48)
      ..lineTo(160, 62)
      ..cubicTo(146, 68, 124, 70, 112, 66)
      ..close();
    canvas.drawPath(
      tank,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accent, Color.lerp(accent, Colors.black, 0.35)!],
        ).createShader(const Rect.fromLTWH(112, 40, 50, 30)),
    );
    canvas.drawLine(
      const Offset(122, 52),
      const Offset(150, 47),
      line(2, Colors.white.withValues(alpha: 0.55)),
    );

    // Front fork.
    canvas.drawLine(const Offset(162, 44), front, line(5));
    canvas.drawLine(
      const Offset(168, 46),
      front + const Offset(4, -14),
      line(2.5, ink.withValues(alpha: 0.6)),
    );

    // Handlebar, mirror.
    canvas.drawLine(const Offset(156, 40), const Offset(172, 32), line(4));
    canvas.drawLine(const Offset(164, 36), const Offset(158, 20), line(1.6));
    canvas.drawCircle(const Offset(157, 17), 3.5, fill(ink));

    // Headlight with a soft glow.
    canvas.drawCircle(
      const Offset(178, 52),
      14,
      Paint()
        ..color = accent.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(const Offset(178, 52), 7.5, fill(accent));
    canvas.drawCircle(const Offset(178, 52), 7.5, line(1.6));
  }

  @override
  bool shouldRepaint(_BikePainter old) =>
      old.ink != ink || old.tire != tire || old.accent != accent;
}

/// MeraBiKE's mark, as on the app icon and splash: a gauge filled most of
/// the way, then the name with "BiKE" in lime.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28});

  /// The gauge's height; the name is set to match.
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'MeraBiKE',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: Size.square(size), painter: _GaugeMarkPainter()),
        SizedBox(width: size * 0.32),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text: 'Mera',
                style: TextStyle(color: Palette.clusterText),
              ),
              const TextSpan(
                text: 'BiKE',
                style: TextStyle(color: Palette.lime),
              ),
            ],
            style: figureStyle(
              size * 0.82,
              weight: FontWeight.w700,
              height: 1,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The icon's gauge (res/drawable/ic_launcher_foreground.xml), scaled from
/// its 108-unit canvas: the dial is 48 units across, centred at (54, 56).
class _GaugeMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 58;
    final center = Offset(size.width / 2, size.height / 2 + unit * 2);
    final radius = 24 * unit;
    final rect = Rect.fromCircle(center: center, radius: radius);
    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7 * unit
      ..strokeCap = StrokeCap.round;
    const start = 0.75 * math.pi; // 135°
    canvas
      ..drawArc(rect, start, 1.5 * math.pi, false, arc(Palette.clusterTrack))
      ..drawArc(rect, start, 1.5 * math.pi * 0.72, false, arc(Palette.lime));
    const needle = start + 1.5 * math.pi * 0.72;
    canvas
      ..drawLine(
        center,
        center + Offset(math.cos(needle), math.sin(needle)) * 17 * unit,
        Paint()
          ..color = Palette.clusterText
          ..strokeWidth = 4.5 * unit
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(center, 5.5 * unit, Paint()..color = Palette.lime)
      ..drawCircle(center, 2.2 * unit, Paint()..color = Palette.clusterBottom);
  }

  @override
  bool shouldRepaint(_GaugeMarkPainter old) => false;
}
