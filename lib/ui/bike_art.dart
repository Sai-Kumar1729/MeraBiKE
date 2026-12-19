import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';

import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Paint colours a rider can give their bike in Garage (otherwise its
/// model's usual colour), with names for screen readers.
const bikePaints = <(String, Color)>[
  ('Black', Color(0xFF1E2124)),
  ('Grey', Color(0xFF5F666C)),
  ('Silver', Color(0xFFA9AFB5)),
  ('White', Color(0xFFE3E6E9)),
  ('Red', Color(0xFFB3261E)),
  ('Wine', Color(0xFF7A1A1F)),
  ('Orange', Color(0xFFE0562A)),
  ('Yellow', Color(0xFFF2B705)),
  ('Green', Color(0xFF2E7D32)),
  ('Olive', Color(0xFF4E5D36)),
  ('Blue', Color(0xFF1F55B0)),
  ('Navy', Color(0xFF233A64)),
  ('Purple', Color(0xFF5B2C83)),
  ('Brown', Color(0xFF5B4A3E)),
];

/// A motorcycle's side view, drawn in code from its model's [BikeLook]: our
/// own drawing (no logos or badges) with paintwork, chrome, black plastics,
/// rubber and glass. [paint] replaces the look's colour (the rider's own).
/// Made for a graphite background.
class BikeArt extends StatelessWidget {
  const BikeArt({
    super.key,
    this.width = 240,
    this.look = BikeLook.plain,
    this.paint,
  });

  final double width;
  final BikeLook look;
  final Color? paint;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * 140 / 240),
      painter: _BikePainter(look: look, body: paint ?? Color(look.paint)),
    ),
  );
}

/// Draws on a 240 × 140 canvas: the rear axle at (58, 102), the front at
/// (186, 102), the ground at 131. The bike faces right, so this is its right
/// side: the exhaust, the brake pedal and the kick lever.
class _BikePainter extends CustomPainter {
  _BikePainter({required this.look, required this.body})
    : bodyLight = Color.lerp(body, Colors.white, 0.45)!,
      bodyDark = Color.lerp(body, Colors.black, 0.55)!;

  final BikeLook look;
  final Color body;
  final Color bodyLight;
  final Color bodyDark;

  static const _rear = Offset(58, 102);
  static const _front = Offset(186, 102);

  static const _black = Color(0xFF17191C);
  static const _blackEdge = Color(0xFF4A5056);
  static const _rubber = Color(0xFF0D0E10);
  static const _alloy = Color(0xFFBFC4C9);
  static const _alloyDark = Color(0xFF737A81);
  static const _seatBlack = Color(0xFF1B1D20);
  static const _tailRed = Color(0xFFD7262B);
  static const _amber = Color(0xFFFFA62B);
  static const _amberDark = Color(0xFFB36B00);
  static const _chrome = [
    Color(0xFF5E666D),
    Color(0xFFF6F8FA),
    Color(0xFFB5BCC3),
    Color(0xFF555C63),
  ];
  static const _matteBlack = [
    Color(0xFF4A4F55),
    Color(0xFF22252A),
    Color(0xFF111215),
  ];
  static const _rubberGrip = [Color(0xFF3A3F45), _rubber];

  bool get _sporty => look.tank == TankStyle.muscular;
  bool get _raised => look.tail == TailStyle.raised;

  Paint _fill(Color color) => Paint()..color = color;

  Paint _stroke(double width, Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _vertical(Rect bounds, List<Color> colors, [List<double>? stops]) =>
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ).createShader(bounds);

  /// Glossy paintwork: light on top, deep below, as under a light from
  /// above.
  Paint _paintwork(Rect bounds) =>
      _vertical(bounds, [bodyLight, body, bodyDark], const [0, 0.45, 1]);

  /// A round tube from [a] to [b], shaded across its width.
  void _tube(
    Canvas canvas,
    Offset a,
    Offset b,
    double width,
    List<Color> colors, {
    bool round = true,
  }) {
    final d = b - a;
    canvas
      ..save()
      ..translate(a.dx, a.dy)
      ..rotate(math.atan2(d.dy, d.dx));
    final rect = Rect.fromLTWH(0, -width / 2, d.distance, width);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(round ? width / 2 : 1)),
        _vertical(rect, colors),
      )
      ..restore();
  }

  /// A filled panel with a fine edge, so dark parts read on graphite.
  void _part(Canvas canvas, Path path, Paint fill, {Color edge = _blackEdge}) {
    canvas
      ..drawPath(path, fill)
      ..drawPath(path, _stroke(0.7, edge));
  }

  /// A painted panel with a soft shine along its top.
  void _panel(Canvas canvas, Path path) {
    final bounds = path.getBounds();
    _part(canvas, path, _paintwork(bounds), edge: bodyDark);
    canvas
      ..save()
      ..clipPath(path)
      ..drawRect(
        Rect.fromLTWH(bounds.left, bounds.top, bounds.width, 2.4),
        _fill(Colors.white.withValues(alpha: 0.22)),
      )
      ..restore();
  }

  void _glow(Canvas canvas, Offset center, double radius) => canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.6),
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 240, size.height / 140);
    _backdrop(canvas);
    _rearFender(canvas);
    _wheel(canvas, _rear, front: false);
    _wheel(canvas, _front, front: true);
    _driveChain(canvas);
    _frame(canvas);
    _swingarm(canvas);
    _shocks(canvas);
    _engine(canvas);
    _exhaust(canvas);
    if (look.guard) _guard(canvas);
    _controls(canvas);
    _sidePanel(canvas);
    _tail(canvas);
    _seat(canvas);
    if (!_raised) _grabRail(canvas);
    if (look.rack && !_raised) _rack(canvas);
    _tank(canvas);
    // The mudguard sits between the fork legs: the near leg is in front.
    _frontFender(canvas);
    _fork(canvas);
    _cockpit(canvas);
    _headlamp(canvas);
  }

  void _backdrop(Canvas canvas) {
    // A soft light behind the bike, and its shadow on the ground.
    final light = Rect.fromCenter(
      center: const Offset(122, 80),
      width: 250,
      height: 150,
    );
    canvas
      ..drawOval(
        light,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.10),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(light),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(122, 131), width: 205, height: 8),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
  }

  void _wheel(Canvas canvas, Offset c, {required bool front}) {
    Offset at(double r, double a) =>
        c + Offset(r * math.cos(a), r * math.sin(a));

    // Tyre: tread blocks round the edge, a lit sidewall bead.
    canvas.drawCircle(c, 29, _fill(_rubber));
    for (var i = 0; i < 40; i++) {
      final a = i * math.pi / 20;
      canvas.drawLine(
        at(27.6, a),
        at(29, a + 0.05),
        _stroke(1.2, const Color(0xFF24272B)),
      );
    }
    canvas
      ..drawCircle(c, 29, _stroke(0.6, const Color(0xFF41464C)))
      ..drawCircle(c, 25.5, _stroke(1.4, const Color(0xFF26292D)))
      // Light catching the top of the tyre.
      ..drawArc(
        Rect.fromCircle(center: c, radius: 27.5),
        3.6,
        1.6,
        false,
        _stroke(1, Colors.white.withValues(alpha: 0.13)),
      );

    if (look.wheels == WheelStyle.spoke) {
      // A chrome rim, laced spokes, a big hub.
      canvas
        ..drawCircle(c, 21, _stroke(3.2, const Color(0xFFD6DBE0)))
        ..drawCircle(c, 19.6, _stroke(0.6, const Color(0xFF7E858C)))
        ..drawCircle(c, 22.4, _stroke(0.6, const Color(0xFF8A9198)));
      for (var i = 0; i < 18; i++) {
        final a = i * 2 * math.pi / 18;
        canvas.drawLine(
          at(7, a),
          at(19.4, a + (i.isEven ? 0.45 : -0.45)),
          _stroke(0.5, const Color(0xFFCDD2D7)),
        );
      }
    } else {
      // A black alloy wheel with a machined lip.
      canvas
        ..drawCircle(c, 20.6, _stroke(3.4, const Color(0xFF1C1F23)))
        ..drawCircle(c, 22.2, _stroke(0.9, const Color(0xFFB4BAC0)));
      const spokeColor = Color(0xFF25292E);
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5 - math.pi / 2;
        if (_sporty) {
          // Split spokes.
          for (final side in [-0.14, 0.14]) {
            canvas.drawLine(
              at(9, a),
              at(19.5, a + side),
              _stroke(1.9, spokeColor),
            );
          }
          canvas.drawLine(at(4.5, a), at(9.2, a), _stroke(3, spokeColor));
        } else {
          final spoke = Path()
            ..moveTo(at(5, a - 0.38).dx, at(5, a - 0.38).dy)
            ..lineTo(at(19.6, a - 0.09).dx, at(19.6, a - 0.09).dy)
            ..lineTo(at(19.6, a + 0.09).dx, at(19.6, a + 0.09).dy)
            ..lineTo(at(5, a + 0.38).dx, at(5, a + 0.38).dy)
            ..close();
          canvas
            ..drawPath(spoke, _fill(spokeColor))
            ..drawLine(
              at(6.5, a - 0.22),
              at(19, a - 0.07),
              _stroke(0.5, const Color(0xFF7A8189)),
            );
        }
      }
    }

    // Brake: a drilled disc with its red caliper, or a drum hub.
    if (front && look.frontDisc) {
      canvas.drawCircle(c, 12.8, _stroke(3.6, const Color(0xFFA9B0B7)));
      for (var i = 0; i < 10; i++) {
        canvas.drawCircle(
          at(12.8, i * math.pi / 5 + 0.2),
          0.55,
          _fill(const Color(0xFF3A3F45)),
        );
      }
      canvas.drawCircle(c, 10, _stroke(1.2, const Color(0xFF2A2E33)));
      final caliper = at(13.2, -2.3);
      const box = Rect.fromLTWH(-3.6, -5.5, 7.2, 11);
      canvas
        ..save()
        ..translate(caliper.dx, caliper.dy)
        ..rotate(-0.7)
        ..drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(2.6)),
          _vertical(box, const [Color(0xFFEF4B3F), Color(0xFF8E1B1B)]),
        )
        ..restore();
    } else {
      final drum = Rect.fromCircle(center: c, radius: 9.5);
      canvas
        ..drawCircle(
          c,
          9.5,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.35, -0.45),
              colors: [Color(0xFFE2E6EA), _alloyDark],
            ).createShader(drum),
        )
        ..drawCircle(c, 9.5, _stroke(0.6, const Color(0xFF3A3F45)))
        ..drawCircle(c, 6.5, _stroke(0.5, const Color(0xFF8A9198)))
        // The brake arm.
        ..drawLine(
          at(6, front ? -1.9 : -2.5),
          at(13, front ? -1.7 : -2.3),
          _stroke(1.8, _alloyDark),
        );
    }
    canvas
      ..drawCircle(c, 3, _fill(_alloy))
      ..drawCircle(c, 1.3, _fill(const Color(0xFF3A3F45)));
  }

  void _rearFender(Canvas canvas) {
    if (_raised) {
      // A short hugger over the tyre.
      canvas.drawArc(
        Rect.fromCircle(center: _rear, radius: 31.5),
        4.0,
        1.05,
        false,
        _stroke(3.6, _black),
      );
      return;
    }
    canvas
      ..drawArc(
        Rect.fromCircle(center: _rear, radius: 33),
        2.85,
        1.85,
        false,
        _stroke(4.6, _black),
      )
      ..drawArc(
        Rect.fromCircle(center: _rear, radius: 35.2),
        3.1,
        1.5,
        false,
        _stroke(0.6, _blackEdge),
      );
  }

  /// The drive chain and rear sprocket (or the chain case on commuters).
  void _driveChain(Canvas canvas) {
    canvas.drawCircle(_rear, 8, _stroke(1.6, const Color(0xFF5C636A)));
    if (!_sporty) {
      // An enclosed chain case.
      final cover = Path()
        ..moveTo(52, 92)
        ..lineTo(114, 98)
        ..lineTo(114, 106)
        ..lineTo(52, 111)
        ..quadraticBezierTo(46, 102, 52, 92)
        ..close();
      _part(canvas, cover, _vertical(cover.getBounds(), _matteBlack));
      return;
    }
    for (final y in [-7.6, 7.6]) {
      canvas.drawLine(
        _rear + Offset(0, y),
        Offset(112, 102 + y * 0.45),
        _stroke(1.2, const Color(0xFF8D949B)),
      );
    }
  }

  void _frame(Canvas canvas) {
    // Only what shows: the down tube and the rear frame under the seat.
    _tube(canvas, const Offset(161, 50), const Offset(141, 88), 5, _matteBlack);
    _tube(
      canvas,
      const Offset(108, 70),
      _raised ? const Offset(52, 58) : const Offset(56, 64),
      3.4,
      _matteBlack,
    );
  }

  void _swingarm(Canvas canvas) {
    if (!_sporty) return; // Hidden behind the chain case.
    _tube(
      canvas,
      _rear,
      const Offset(110, 97),
      look.shock == ShockStyle.mono ? 6.5 : 5,
      _matteBlack,
      round: false,
    );
    canvas.drawCircle(const Offset(110, 97), 2.4, _fill(_alloyDark));
  }

  void _shocks(Canvas canvas) {
    if (look.shock == ShockStyle.mono) {
      // A mono shock under the seat: only its spring shows.
      final spring = _stroke(
        1.6,
        _sporty ? const Color(0xFFD32F2F) : const Color(0xFF8A9198),
      );
      for (var t = 0.0; t <= 1; t += 0.2) {
        final p = Offset.lerp(const Offset(100, 86), const Offset(106, 72), t)!;
        canvas.drawLine(p - const Offset(3, 1), p + const Offset(3, 1), spring);
      }
      return;
    }
    // Twin shocks: a black body, a chrome rod, the spring round it.
    const bottom = Offset(70, 99);
    final top = _raised ? const Offset(80, 63) : const Offset(83, 66);
    _tube(canvas, Offset.lerp(bottom, top, 0.3)!, top, 2.2, _chrome);
    _tube(canvas, bottom, Offset.lerp(bottom, top, 0.38)!, 4.6, _matteBlack);
    final along = top - bottom;
    final normal = Offset(-along.dy, along.dx) / along.distance * 3.4;
    for (var t = 0.36; t < 0.9; t += 0.07) {
      final p = bottom + along * t;
      canvas.drawLine(
        p - normal,
        p + normal + along * 0.025,
        _stroke(1.3, const Color(0xFFA7AEB5)),
      );
    }
    canvas
      ..drawCircle(bottom, 1.9, _fill(_alloy))
      ..drawCircle(top, 1.9, _fill(_alloy));
  }

  void _engine(Canvas canvas) {
    final cases = _sporty
        ? const [Color(0xFF5A6168), Color(0xFF2B2F34)]
        : const [Color(0xFFD8DCE0), Color(0xFF7D848B)];

    // The cylinder, leaning forward, with its cooling fins.
    canvas
      ..save()
      ..translate(132, 89)
      ..rotate(0.36);
    const block = Rect.fromLTWH(-8, -21, 16, 21);
    canvas.drawRect(block, _vertical(block, const [_alloyDark, _black]));
    for (var i = 0; i < 6; i++) {
      final y = -3.0 - i * 3.1;
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-10.5, y - 0.9, 21, 1.8),
            const Radius.circular(0.9),
          ),
          _fill(cases.first),
        )
        ..drawLine(
          Offset(-10, y + 0.9),
          Offset(10, y + 0.9),
          _stroke(0.5, const Color(0xFF30343A)),
        );
    }
    const head = Rect.fromLTWH(-9.5, -28, 19, 8);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(head, const Radius.circular(2.5)),
        _vertical(head, cases),
      )
      // Spark plug cap.
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-13.5, -27, 4.5, 6),
          const Radius.circular(1.5),
        ),
        _fill(_black),
      )
      ..restore();

    // Crankcase with the round clutch cover, and the sump below.
    final crank = RRect.fromRectAndRadius(
      const Rect.fromLTWH(98, 87, 44, 26),
      const Radius.circular(11),
    );
    canvas
      ..drawRRect(crank, _vertical(crank.outerRect, cases))
      ..drawRRect(crank, _stroke(0.7, const Color(0xFF3A3F45)));
    const cover = Offset(126, 100);
    canvas
      ..drawCircle(
        cover,
        9.5,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            colors: [Color.lerp(cases.first, Colors.white, 0.55)!, cases.last],
          ).createShader(Rect.fromCircle(center: cover, radius: 9.5)),
      )
      ..drawCircle(cover, 9.5, _stroke(0.6, const Color(0xFF3A3F45)))
      ..drawCircle(cover, 5, _stroke(0.6, const Color(0xFF59606A)))
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(104, 108, 30, 6),
          const Radius.circular(3),
        ),
        _fill(const Color(0xFF2A2E33)),
      );
  }

  void _exhaust(Canvas canvas) {
    // The header pipe from the cylinder head, down and under the engine.
    final start = switch (look.exhaust) {
      ExhaustStyle.long => const Offset(104, 116),
      ExhaustStyle.short => const Offset(106, 117),
      ExhaustStyle.underbelly => const Offset(124, 116),
    };
    final header = Path()
      ..moveTo(147, 80)
      ..cubicTo(152, 96, 146, 112, 128, 116)
      ..lineTo(start.dx, start.dy);
    canvas
      ..drawPath(header, _stroke(3.4, const Color(0xFF5F666D)))
      ..drawPath(
        header,
        _stroke(0.9, const Color(0xFFC9CED3).withValues(alpha: 0.75)),
      );

    const can = [Color(0xFF50565C), Color(0xFF24272B), Color(0xFF0F1012)];
    switch (look.exhaust) {
      case ExhaustStyle.long:
        // A long silencer rising gently to the back, with its guard.
        _tube(canvas, start, const Offset(42, 109.5), 8.2, can);
        _tube(
          canvas,
          const Offset(44, 109.7),
          const Offset(36, 108.8),
          6,
          _chrome,
        );
        _heatShield(canvas, const Offset(96, 113.6), const Offset(62, 110.2));
      case ExhaustStyle.short:
        // A short, upswept silencer under the pillion seat.
        _tube(canvas, start, const Offset(76, 104), 10, can);
        _tube(
          canvas,
          const Offset(78, 105),
          const Offset(70, 101.5),
          7,
          _chrome,
        );
        _heatShield(canvas, const Offset(102, 112.5), const Offset(84, 104.8));
      case ExhaustStyle.underbelly:
        // A stubby box under the engine.
        final box = RRect.fromRectAndRadius(
          const Rect.fromLTWH(96, 112, 34, 10),
          const Radius.circular(3),
        );
        canvas
          ..drawRRect(box, _vertical(box.outerRect, _matteBlack))
          ..drawRRect(box, _stroke(0.6, _blackEdge));
        _tube(canvas, const Offset(98, 117), const Offset(90, 116), 5, _chrome);
    }
  }

  /// The guard over the silencer: chrome on some bikes, black on most.
  void _heatShield(Canvas canvas, Offset from, Offset to) {
    _tube(
      canvas,
      from,
      to,
      5.4,
      look.chrome
          ? _chrome
          : const [Color(0xFF8D949B), Color(0xFF3B4046), Color(0xFF1B1D21)],
    );
    final d = to - from;
    for (var t = 0.25; t < 0.8; t += 0.18) {
      final p = from + d * t;
      canvas.drawLine(
        p + const Offset(0, -1.7),
        p + const Offset(1.4, 1.7),
        _stroke(1, const Color(0xFF16181B)),
      );
    }
  }

  void _guard(Canvas canvas) {
    final guard = Path()
      ..moveTo(150, 64)
      ..cubicTo(166, 78, 160, 100, 146, 108);
    canvas
      ..drawPath(guard, _stroke(3.4, const Color(0xFF6B737A)))
      ..drawPath(guard, _stroke(1.2, const Color(0xFFEEF1F4)));
  }

  /// Footpegs, the brake pedal and rod, and the kick lever.
  void _controls(Canvas canvas) {
    canvas.drawLine(
      const Offset(112, 108),
      const Offset(70, 99.5),
      _stroke(0.8, const Color(0xFF9AA1A8)),
    );
    _tube(canvas, const Offset(80, 99), const Offset(88, 99.5), 3, _matteBlack);
    _tube(canvas, const Offset(113, 108), const Offset(128, 104.5), 2, const [
      _alloy,
      _alloyDark,
    ]);
    _tube(
      canvas,
      const Offset(106, 107),
      const Offset(116, 107.5),
      3.6,
      _rubberGrip,
    );
    if (!_sporty) {
      // The kick lever, folded.
      _tube(canvas, const Offset(103, 95), const Offset(95, 104), 2, const [
        _alloy,
        _alloyDark,
      ]);
      _tube(
        canvas,
        const Offset(95.5, 103.5),
        const Offset(92, 107),
        2.6,
        _rubberGrip,
      );
    }
  }

  void _sidePanel(Canvas canvas) {
    final panel = switch (look.tank) {
      TankStyle.slim =>
        Path()
          ..moveTo(86, 64)
          ..lineTo(112, 64)
          ..lineTo(108, 81)
          ..quadraticBezierTo(98, 85, 86, 79)
          ..close(),
      TankStyle.shrouded =>
        Path()
          ..moveTo(78, 62)
          ..lineTo(112, 63)
          ..lineTo(106, 84)
          ..lineTo(82, 80)
          ..close(),
      TankStyle.muscular =>
        Path()
          ..moveTo(74, 58)
          ..lineTo(108, 63)
          ..lineTo(100, 83)
          ..lineTo(88, 77)
          ..close(),
    };
    // The air box behind it, then the panel in the bike's colour.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(90, 70, 24, 16),
        const Radius.circular(3),
      ),
      _fill(_black),
    );
    _panel(canvas, panel);
  }

  void _tail(Canvas canvas) {
    if (_raised) {
      // The number plate's bracket with an indicator (the plate faces
      // back, so only its edge shows), then the upswept tail with an LED
      // lamp at its tip.
      _tube(canvas, const Offset(48, 58), const Offset(37, 74), 3, _matteBlack);
      _tube(canvas, const Offset(37, 72), const Offset(35, 84), 2.4, const [
        Color(0xFFE9ECEF),
        Color(0xFF9AA1A8),
      ]);
      _tube(canvas, const Offset(44, 68), const Offset(37, 66), 2.8, const [
        _amber,
        _amberDark,
      ]);
      _panel(
        canvas,
        Path()
          ..moveTo(94, 60)
          ..lineTo(58, 53)
          ..lineTo(30, 43)
          ..lineTo(31.5, 49)
          ..lineTo(56, 62)
          ..lineTo(94, 70)
          ..close(),
      );
      canvas
        ..drawLine(
          const Offset(31, 44.5),
          const Offset(39, 48),
          _stroke(2.4, _tailRed),
        )
        ..drawLine(
          const Offset(32, 44.6),
          const Offset(37, 46.8),
          _stroke(0.7, const Color(0xFFFFB3B3)),
        );
      return;
    }
    // A tail in the bike's colour ending in the lamp, an indicator below.
    _panel(
      canvas,
      Path()
        ..moveTo(86, 64)
        ..lineTo(58, 61)
        ..cubicTo(48, 59, 40, 57, 34, 55)
        ..lineTo(33, 61)
        ..cubicTo(42, 64, 58, 68, 86, 71)
        ..close(),
    );
    final lamp = RRect.fromRectAndRadius(
      const Rect.fromLTWH(28, 53, 11, 8),
      const Radius.circular(2.5),
    );
    canvas
      ..drawRRect(
        lamp,
        _vertical(lamp.outerRect, const [_tailRed, Color(0xFF8B1014)]),
      )
      ..drawRRect(lamp, _stroke(0.5, const Color(0xFF5A0A0D)))
      ..drawLine(
        const Offset(30, 55),
        const Offset(36, 55),
        _stroke(0.8, const Color(0xFFFFB3B3)),
      );
    // The number plate below the lamp, edge on; then the indicator.
    _tube(canvas, const Offset(29.5, 61), const Offset(28, 73), 2.2, const [
      Color(0xFFE9ECEF),
      Color(0xFF9AA1A8),
    ]);
    _tube(canvas, const Offset(40, 63), const Offset(34, 66), 1.4, _matteBlack);
    _tube(canvas, const Offset(35, 65.5), const Offset(30, 67), 3, const [
      _amber,
      _amberDark,
    ]);
  }

  void _seat(Canvas canvas) {
    void draw(Path path) {
      _part(
        canvas,
        path,
        _vertical(
          path.getBounds(),
          const [Color(0xFF41464C), _seatBlack, _seatBlack],
          const [0, 0.35, 1],
        ),
      );
      // Stitching along the top.
      final metric = path.computeMetrics().first;
      for (var d = 4.0; d < metric.length * 0.42; d += 2.6) {
        final p = metric.getTangentForOffset(d)!.position;
        canvas.drawCircle(
          p + const Offset(0, 1.7),
          0.3,
          _fill(const Color(0xFF6A7078)),
        );
      }
    }

    if (look.seat == SeatStyle.split) {
      draw(
        Path()
          ..moveTo(114, 56)
          ..cubicTo(108, 53, 96, 52, 87, 56)
          ..lineTo(86, 63)
          ..cubicTo(92, 62, 102, 62, 112, 63)
          ..close(),
      );
      draw(
        _raised
            ? (Path()
                ..moveTo(86, 52)
                ..cubicTo(76, 47, 62, 46, 52, 51)
                ..lineTo(54, 56)
                ..cubicTo(64, 55, 76, 56, 86, 57)
                ..close())
            : (Path()
                ..moveTo(84, 56)
                ..cubicTo(76, 53, 64, 53, 56, 58)
                ..lineTo(56, 64)
                ..cubicTo(64, 62, 74, 61, 84, 62)
                ..close()),
      );
    } else if (look.seat == SeatStyle.stepped && !_raised) {
      draw(
        Path()
          ..moveTo(114, 56)
          ..cubicTo(110, 55, 105, 55, 97, 56)
          ..quadraticBezierTo(90, 56, 86, 51)
          ..cubicTo(76, 50, 62, 52, 56, 59)
          ..lineTo(56, 66)
          ..cubicTo(72, 62, 94, 61, 112, 63)
          ..close(),
      );
    } else if (_raised) {
      draw(
        Path()
          ..moveTo(114, 56)
          ..cubicTo(96, 50, 70, 45, 52, 52)
          ..lineTo(54, 59)
          ..cubicTo(72, 59, 94, 61, 112, 63)
          ..close(),
      );
    } else {
      draw(
        Path()
          ..moveTo(114, 56)
          ..cubicTo(96, 51, 70, 50, 56, 60)
          ..lineTo(56, 66)
          ..cubicTo(72, 62, 94, 61, 112, 63)
          ..close(),
      );
    }
  }

  void _grabRail(Canvas canvas) {
    _tube(
      canvas,
      const Offset(46, 58.5),
      const Offset(70, 56.5),
      2.6,
      look.chrome ? _chrome : const [Color(0xFF8D949B), Color(0xFF2B2F34)],
    );
  }

  void _rack(Canvas canvas) {
    const bar = [_alloy, _alloyDark];
    _tube(canvas, const Offset(28, 51.5), const Offset(60, 49.5), 2.2, bar);
    _tube(canvas, const Offset(34, 51), const Offset(37, 59), 1.8, bar);
    for (final x in [38.0, 45.0, 52.0]) {
      canvas.drawLine(
        Offset(x, 50.8),
        Offset(x + 1, 54),
        _stroke(1.2, _alloyDark),
      );
    }
  }

  void _tank(Canvas canvas) {
    final tank = _sporty
        ? (Path()
            ..moveTo(108, 62)
            ..cubicTo(110, 44, 136, 34, 156, 36)
            ..cubicTo(164, 37, 168, 42, 168, 50)
            ..lineTo(166, 60)
            ..cubicTo(164, 70, 156, 80, 146, 86)
            ..lineTo(136, 84)
            ..cubicTo(134, 76, 124, 72, 108, 70)
            ..close())
        : (Path()
            ..moveTo(112, 62)
            ..cubicTo(114, 48, 132, 42, 150, 43)
            ..cubicTo(158, 44, 163, 48, 164, 54)
            ..lineTo(162, 64)
            ..cubicTo(150, 70, 128, 72, 112, 68)
            ..close());
    final bounds = tank.getBounds();
    _part(canvas, tank, _paintwork(bounds), edge: bodyDark);

    if (look.tank == TankStyle.shrouded) {
      // Shrouds below the tank's front, over the frame, with a black
      // insert.
      _panel(
        canvas,
        Path()
          ..moveTo(150, 61)
          ..lineTo(164, 55)
          ..cubicTo(166, 65, 160, 77, 150, 85)
          ..lineTo(140, 85)
          ..cubicTo(144, 77, 146, 69, 150, 61)
          ..close(),
      );
      canvas.drawPath(
        Path()
          ..moveTo(152, 71)
          ..lineTo(159, 64)
          ..cubicTo(158, 72, 154, 78, 148, 82)
          ..close(),
        _fill(_black.withValues(alpha: 0.85)),
      );
    }
    if (_sporty) {
      // A crease, and a black insert low on the shroud.
      canvas
        ..drawPath(
          Path()
            ..moveTo(161, 54)
            ..quadraticBezierTo(150, 66, 140, 78),
          _stroke(1.2, bodyDark),
        )
        ..drawPath(
          Path()
            ..moveTo(146, 84)
            ..lineTo(157, 72)
            ..lineTo(152, 71)
            ..lineTo(141, 81)
            ..close(),
          _fill(_black.withValues(alpha: 0.9)),
        );
    }
    // A knee recess, the shine along the top, the filler cap.
    final top = bounds.top;
    canvas
      ..save()
      ..clipPath(tank)
      ..drawOval(
        Rect.fromCenter(
          center: Offset(bounds.left + 14, bounds.bottom - 5),
          width: 22,
          height: 9,
        ),
        _fill(bodyDark.withValues(alpha: 0.22)),
      )
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(bounds.left + 10, top + 9)
          ..quadraticBezierTo(
            bounds.center.dx,
            top + 1.8,
            bounds.right - 8,
            top + 4.5,
          ),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(bounds.center.dx + 4, top + 1.4),
          width: 9,
          height: 2.6,
        ),
        _vertical(Rect.fromLTWH(0, top, 1, 3), const [
          Color(0xFFF2F4F6),
          Color(0xFF7D848B),
        ]),
      );
  }

  void _fork(Canvas canvas) {
    // Chrome stanchions into the lower legs, down to the axle.
    const head = Offset(164, 42);
    _tube(
      canvas,
      head,
      Offset.lerp(head, _front, 0.52)!,
      _sporty ? 5.4 : 4.6,
      _chrome,
    );
    _tube(
      canvas,
      Offset.lerp(head, _front, 0.46)!,
      _front,
      _sporty ? 7 : 6,
      _sporty ? _matteBlack : const [_alloy, Color(0xFF8D949B), _alloyDark],
    );
  }

  void _frontFender(Canvas canvas) {
    final start = _sporty ? 3.75 : 3.5;
    final sweep = _sporty ? 1.25 : 1.75;
    canvas
      ..drawArc(
        Rect.fromCircle(center: _front, radius: 32.5),
        start,
        sweep,
        false,
        _stroke(4.4, body),
      )
      ..drawArc(
        Rect.fromCircle(center: _front, radius: 34.2),
        start + 0.12,
        sweep - 0.24,
        false,
        _stroke(0.9, bodyLight),
      );
  }

  /// Handlebar, grip, lever, mirror and the instrument pod.
  void _cockpit(Canvas canvas) {
    _tube(canvas, const Offset(156, 41), const Offset(170, 34), 3, _matteBlack);
    _tube(
      canvas,
      const Offset(168, 35),
      const Offset(176, 31.5),
      4.2,
      _rubberGrip,
    );
    canvas.drawLine(
      const Offset(169, 37),
      const Offset(180, 38.5),
      _stroke(1.3, _alloy),
    );
    _tube(
      canvas,
      const Offset(163, 38),
      const Offset(158, 22),
      1.3,
      _matteBlack,
    );
    final mirror = Rect.fromCenter(
      center: const Offset(157, 18.5),
      width: 11,
      height: 6.5,
    );
    canvas
      ..drawOval(mirror, _vertical(mirror, const [Color(0xFF4A4F55), _black]))
      ..drawOval(mirror, _stroke(0.6, _blackEdge));
    // The instrument pod with its lit display.
    final pod = RRect.fromRectAndRadius(
      const Rect.fromLTWH(160, 32, 11, 7),
      const Radius.circular(2.5),
    );
    canvas
      ..drawRRect(pod, _fill(_black))
      ..drawRRect(pod, _stroke(0.6, _blackEdge))
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(162, 33.5, 7, 3.5),
          const Radius.circular(1),
        ),
        _fill(const Color(0xFF9FD8F0)),
      );
  }

  void _headlamp(Canvas canvas) {
    void lens(Path path) {
      canvas
        ..drawPath(
          path,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(0.3, -0.25),
              radius: 0.9,
              colors: [Color(0xFFFFFFFF), Color(0xFFE2EAF4), Color(0xFF94A2B2)],
              stops: [0, 0.5, 1],
            ).createShader(path.getBounds()),
        )
        ..drawPath(path, _stroke(0.6, const Color(0xFF59606A)));
    }

    void drl(Offset a, Offset b) {
      if (!look.drl) return;
      canvas
        ..drawLine(
          a,
          b,
          _stroke(3.2, Colors.white.withValues(alpha: 0.35))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
        )
        ..drawLine(a, b, _stroke(1.2, Colors.white));
    }

    void indicator(Offset at) {
      _tube(canvas, at, at + const Offset(-5, 1.5), 1.2, _matteBlack);
      _tube(
        canvas,
        at + const Offset(-1, 0),
        at + const Offset(4, -1),
        3,
        const [_amber, _amberDark],
      );
    }

    switch (look.headlamp) {
      case LampStyle.round:
        const c = Offset(180, 51);
        const lensCentre = Offset(181.2, 51);
        _glow(canvas, c + const Offset(6, 0), 11);
        canvas.drawCircle(
          c,
          10.5,
          _vertical(Rect.fromCircle(center: c, radius: 10.5), const [
            Color(0xFF3A3F45),
            _black,
          ]),
        );
        lens(Path()..addOval(Rect.fromCircle(center: lensCentre, radius: 8)));
        canvas
          ..drawCircle(lensCentre, 8.4, _stroke(1.8, const Color(0xFFDDE2E7)))
          ..drawCircle(lensCentre, 3.4, _stroke(0.5, const Color(0xFFB6C0CB)));
        if (look.drl) {
          canvas.drawArc(
            Rect.fromCircle(center: lensCentre, radius: 6),
            0.4,
            2.3,
            false,
            _stroke(1.2, Colors.white),
          );
        }
        indicator(const Offset(170, 63));
      case LampStyle.visor:
        _glow(canvas, const Offset(186, 52), 11);
        _panel(
          canvas,
          Path()
            ..moveTo(169, 41)
            ..lineTo(185, 43.5)
            ..quadraticBezierTo(190, 52, 186, 60)
            ..lineTo(171, 63)
            ..quadraticBezierTo(166, 52, 169, 41)
            ..close(),
        );
        lens(
          Path()
            ..moveTo(175, 46)
            ..lineTo(184, 47.2)
            ..quadraticBezierTo(187, 52, 184.5, 57.5)
            ..lineTo(176, 59)
            ..quadraticBezierTo(173, 52, 175, 46)
            ..close(),
        );
        // The black visor over it.
        _tube(
          canvas,
          const Offset(168, 40.5),
          const Offset(187, 43.2),
          2.4,
          _matteBlack,
        );
        drl(const Offset(176, 60.5), const Offset(184.5, 59));
        indicator(const Offset(169, 64));
      case LampStyle.cowl:
        _glow(canvas, const Offset(189, 53), 11);
        _panel(
          canvas,
          Path()
            ..moveTo(158, 36)
            ..cubicTo(172, 31, 187, 37, 191, 48)
            ..lineTo(189, 60)
            ..quadraticBezierTo(181, 67, 166, 67)
            ..lineTo(161, 50)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(175, 44)
            ..lineTo(190, 49)
            ..lineTo(189, 59)
            ..lineTo(175, 60)
            ..close(),
          _fill(_black),
        );
        lens(
          Path()
            ..moveTo(178, 46.5)
            ..lineTo(189, 50.5)
            ..lineTo(188.2, 57.5)
            ..lineTo(178, 57.5)
            ..close(),
        );
        // An indicator set into the cowl.
        canvas.drawPath(
          Path()
            ..moveTo(166, 62)
            ..lineTo(173, 61)
            ..lineTo(172, 64)
            ..lineTo(167, 64.5)
            ..close(),
          _fill(_amber),
        );
        drl(const Offset(170, 47), const Offset(184, 45.5));
      case LampStyle.sharp:
        _glow(canvas, const Offset(190, 52), 10);
        _part(
          canvas,
          Path()
            ..moveTo(165, 41)
            ..lineTo(184, 43)
            ..lineTo(195, 51.5)
            ..lineTo(185, 61)
            ..lineTo(168, 61)
            ..close(),
          _fill(_black),
        );
        // The upper cowl in the bike's colour.
        _panel(
          canvas,
          Path()
            ..moveTo(163, 40)
            ..lineTo(184, 42.5)
            ..lineTo(190, 47)
            ..lineTo(170, 46)
            ..close(),
        );
        lens(
          Path()
            ..moveTo(179, 49)
            ..lineTo(192.5, 52)
            ..lineTo(184, 57)
            ..close(),
        );
        drl(const Offset(172, 59.5), const Offset(185, 59.5));
        indicator(const Offset(168, 64));
      case LampStyle.fairing:
        _glow(canvas, const Offset(190, 50), 11);
        _panel(
          canvas,
          Path()
            ..moveTo(159, 33)
            ..lineTo(175, 27)
            ..lineTo(188, 36)
            ..lineTo(195, 52)
            ..lineTo(187, 66)
            ..lineTo(166, 65)
            ..lineTo(160, 47)
            ..close(),
        );
        // Smoked visor glass.
        canvas.drawPath(
          Path()
            ..moveTo(161, 32)
            ..lineTo(171, 20)
            ..lineTo(180, 26)
            ..lineTo(168, 33.5)
            ..close(),
          Paint()
            ..shader = LinearGradient(
              colors: [
                const Color(0xFF6B7A88).withValues(alpha: 0.8),
                const Color(0xFF1C2228).withValues(alpha: 0.9),
              ],
            ).createShader(const Rect.fromLTWH(161, 20, 19, 14)),
        );
        canvas.drawPath(
          Path()
            ..moveTo(176, 40)
            ..lineTo(192, 46)
            ..lineTo(192, 57)
            ..lineTo(177, 58)
            ..close(),
          _fill(_black),
        );
        lens(
          Path()
            ..moveTo(179, 42.5)
            ..lineTo(190.5, 47)
            ..lineTo(190.5, 55)
            ..lineTo(179.5, 55.5)
            ..close(),
        );
        // Twin pilot lamps.
        canvas
          ..drawLine(
            const Offset(178, 60.5),
            const Offset(188, 60),
            _stroke(1.4, Colors.white),
          )
          ..drawLine(
            const Offset(173, 37),
            const Offset(183, 39.5),
            _stroke(1.4, Colors.white),
          );
    }
  }

  @override
  bool shouldRepaint(_BikePainter old) => old.look != look || old.body != body;
}

/// The bike's drawing on a small graphite badge, for light and dark pages
/// alike: Home's top left and the bike picker.
class BikeBadge extends StatelessWidget {
  const BikeBadge({super.key, required this.look, this.paint, this.width = 96});

  final BikeLook look;

  /// The rider's own colour, if they chose one.
  final Color? paint;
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
        width * 0.06,
        width * 0.04,
        width * 0.06,
        width * 0.02,
      ),
      child: BikeArt(width: width * 0.88, look: look, paint: paint),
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
