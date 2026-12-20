import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';

import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// The owner's two bike pictures (v4.1.5): one for commuters below 150 cc,
/// one for bigger bikes from 150 cc. Real-looking cut-outs on a transparent
/// background, with no logos; the bike's name stays as text.
String bikePicture(EngineSize size) => switch (size) {
  EngineSize.below150 => 'assets/bikes/below150.webp',
  EngineSize.from150 => 'assets/bikes/from150.webp',
};

/// The bike's picture in a 3:2 frame [width] wide. The bikes are black, so
/// a soft light behind them ([spotlight]) keeps them clear on graphite.
class BikeArt extends StatelessWidget {
  const BikeArt({
    super.key,
    this.width = 240,
    this.size = EngineSize.below150,
    this.spotlight = true,
  });

  final double width;
  final EngineSize size;
  final bool spotlight;

  /// Width to height.
  static const aspect = 1.5;

  @override
  Widget build(BuildContext context) {
    final height = width / aspect;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: spotlight ? const _Spotlight() : null,
          child: Image.asset(
            bikePicture(size),
            width: width,
            height: height,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}

/// A soft oval of light behind the bike that fades to nothing inside its
/// frame, so no edge shows.
class _Spotlight extends CustomPainter {
  const _Spotlight();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height * 0.56)
      ..scale(size.width / 2, size.height * 0.44);
    final unit = Rect.fromCircle(center: Offset.zero, radius: 1);
    canvas
      ..drawOval(
        unit,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x30FFFFFF), Color(0x12FFFFFF), Color(0x00FFFFFF)],
            stops: [0, 0.55, 1],
          ).createShader(unit),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Spotlight oldDelegate) => false;
}

/// The bike's picture on a small graphite badge, for light and dark pages
/// alike: Home's top left, the bike picker and "Your bike".
class BikeBadge extends StatelessWidget {
  const BikeBadge({
    super.key,
    this.size = EngineSize.below150,
    this.width = 96,
  });

  final EngineSize size;
  final double width;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(width * 0.17),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Palette.clusterTop, Palette.clusterBottom],
      ),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        width * 0.05,
        width * 0.03,
        width * 0.05,
        width * 0.02,
      ),
      child: BikeArt(width: width * 0.9, size: size),
    ),
  );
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
