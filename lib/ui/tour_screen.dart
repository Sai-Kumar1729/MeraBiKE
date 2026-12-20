import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'bike_art.dart';
import 'components.dart';
import 'format.dart';
import 'instruments.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// A short tour for a new rider: four pages on how MeraBiKE works, each one
/// picture and two lines, with Skip on every page but the last. Shown once,
/// right after "Your bike"; Settings → "Take the tour" replays it.
class TourScreen extends StatefulWidget {
  const TourScreen({super.key});

  @override
  State<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends State<TourScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Skip, Start logging and Back all end the tour; PopScope marks it seen.
  void _close() => Navigator.pop(context);

  void _next(int count) {
    HapticFeedback.selectionClick();
    if (_page >= count - 1) return _close();
    if (Motion.enabled(context)) {
      _pages.nextPage(duration: Motion.enter, curve: Motion.stateCurve);
    } else {
      _pages.jumpToPage(_page + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final level = state.checkpointLevel;
    final pages = _tourPages(level, state.bike?.gaugeBars ?? 4);
    final last = _page == pages.length - 1;
    return Theme(
      data: clusterTheme,
      child: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) state.markTourSeen();
        },
        child: Scaffold(
          backgroundColor: Palette.clusterBottom,
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.4),
                radius: 0.9,
                colors: [
                  Palette.lime.withValues(alpha: 0.12),
                  Palette.clusterBottom.withValues(alpha: 0),
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 8, 0),
                    child: Row(
                      children: [
                        const BrandMark(size: 22),
                        const Spacer(),
                        Visibility(
                          visible: !last,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: TextButton(
                            onPressed: last ? null : _close,
                            child: const Text('Skip'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (page) => setState(() => _page = page),
                      children: pages,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Dots(count: pages.length, index: _page),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                    child: BrandButton(
                      label: last ? 'Start logging' : 'Next',
                      icon: last ? Icons.local_gas_station_rounded : null,
                      onPressed: () => _next(pages.length),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

List<Widget> _tourPages(AnchorLevel level, int gaugeBars) {
  final sharpest = switch (level) {
    AnchorLevel(kind: AnchorKind.full) =>
      'Filling to the top gives the sharpest number.',
    AnchorLevel(bars: 0) =>
      'Refuelling just as the last bar goes gives the sharpest number.',
    _ =>
      'Refuelling just as it drops to ${levelLabel(level).toLowerCase()} '
          'gives the sharpest number.',
  };
  return [
    const _TourPage(
      art: _AmountsArt(),
      title: 'Log every refuel',
      body:
          'Tap what you paid: ₹100, ₹200, any amount. No full tank needed, '
          'nothing to work out.',
    ),
    _TourPage(
      art: _ReadingsArt(level: level, gaugeBars: gaugeBars),
      title: 'The gauge and the odometer',
      body:
          'Before filling, tap the bars your gauge shows (bike upright), '
          'and add the odometer. Your mileage needs both: at one refuel, '
          'and again at a later one.',
    ),
    _TourPage(
      art: const _MeasureArt(),
      title: 'Refuel at any level',
      body: 'Any time, any amount. $sharpest',
    ),
    const _TourPage(
      art: _AccuracyArt(),
      title: 'A range first, then one number',
      body:
          "A fuel gauge can't be read exactly, so your first result is a "
          'range. Keep logging: it narrows to one number you can trust.',
    ),
  ];
}

/// One page: a picture above, a title and two lines below. Scrolls only
/// when the text is very large.
class _TourPage extends StatelessWidget {
  const _TourPage({required this.art, required this.title, required this.body});

  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: ConstrainedBox(
        // At least the page's height: the picture sits centred above the
        // words, which rest at the bottom.
        constraints: BoxConstraints(minHeight: box.maxHeight - 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox.shrink(),
            Center(
              child: Entrance(
                offset: 16,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: art,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                Text(
                  title,
                  style: figureStyle(
                    32,
                    weight: FontWeight.w700,
                    color: Palette.clusterText,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  body,
                  style: const TextStyle(
                    color: Palette.clusterText,
                    fontSize: 16.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// The quick amounts, one of them tapped.
class _AmountsArt extends StatelessWidget {
  const _AmountsArt();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Palette.lime.withValues(alpha: 0.12),
          border: Border.all(color: Palette.lime.withValues(alpha: 0.4)),
        ),
        child: const Icon(
          Icons.local_gas_station_rounded,
          size: 56,
          color: Palette.lime,
        ),
      ),
      const SizedBox(height: 28),
      const Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          _AmountChip('₹100'),
          _AmountChip('₹200', tapped: true),
          _AmountChip('₹500'),
        ],
      ),
    ],
  );
}

class _AmountChip extends StatelessWidget {
  const _AmountChip(this.text, {this.tapped = false});

  final String text;
  final bool tapped;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    decoration: BoxDecoration(
      color: tapped ? Palette.lime : Palette.clusterTop,
      borderRadius: BorderRadius.circular(Radii.chip),
      border: Border.all(color: tapped ? Palette.lime : Palette.clusterTrack),
    ),
    child: MoneyFigure(
      text,
      size: 22,
      color: tapped ? Palette.onLime : Palette.clusterText,
    ),
  );
}

/// The rider's gauge with their usual level flagged, and the odometer.
class _ReadingsArt extends StatelessWidget {
  const _ReadingsArt({required this.level, required this.gaugeBars});

  final AnchorLevel level;
  final int gaugeBars;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CheckpointGauge(level: level, gaugeBars: gaugeBars, barHeight: 18),
      const SizedBox(height: 28),
      Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 20, 14),
        decoration: BoxDecoration(
          color: Palette.clusterTop,
          borderRadius: BorderRadius.circular(Radii.input),
          border: Border.all(color: Palette.lime.withValues(alpha: 0.5)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Icon(Icons.speed_rounded, color: Palette.lime, size: 24),
              const SizedBox(width: 12),
              Text(
                '12,000',
                style: figureStyle(
                  32,
                  weight: FontWeight.w700,
                  color: Palette.clusterText,
                  tabular: true,
                ),
              ),
              const SizedBox(width: 6),
              Text('km', style: figureStyle(16, color: Palette.clusterMuted)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Odometer: now and at a later refuel',
        style: TextStyle(color: Palette.clusterMuted, fontSize: 13),
      ),
    ],
  );
}

/// Two readings at different levels with a top-up between: any level
/// works. No maths on screen (owner, Dec 2026).
class _MeasureArt extends StatelessWidget {
  const _MeasureArt();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stop(reading: '12,000 km', gauge: '1 bar'),
          Expanded(child: _TopUp()),
          _Stop(reading: '12,220 km', gauge: '3 bars'),
        ],
      ),
      const SizedBox(height: 28),
      Text(
        '220 km',
        style: figureStyle(
          40,
          weight: FontWeight.w700,
          color: Palette.clusterText,
        ),
      ),
      const SizedBox(height: 4),
      const Text(
        'ridden: MeraBiKE works out the rest',
        style: TextStyle(color: Palette.clusterMuted, fontSize: 14),
      ),
    ],
  );
}

class _Stop extends StatelessWidget {
  const _Stop({required this.reading, required this.gauge});

  final String reading;
  final String gauge;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Palette.lime,
        ),
        child: const Icon(Icons.flag_rounded, color: Palette.onLime),
      ),
      const SizedBox(height: 8),
      Text(
        reading,
        style: figureStyle(
          15,
          weight: FontWeight.w600,
          color: Palette.clusterText,
        ),
      ),
      Text(
        gauge,
        style: const TextStyle(color: Palette.clusterMuted, fontSize: 12),
      ),
    ],
  );
}

class _TopUp extends StatelessWidget {
  const _TopUp();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 21),
    child: Column(
      children: [
        Container(height: 3, color: Palette.clusterTrack),
        const SizedBox(height: 10),
        const Icon(
          Icons.local_gas_station_rounded,
          size: 18,
          color: Palette.clusterMuted,
        ),
        const SizedBox(height: 2),
        const Text(
          'top-up, ₹300',
          style: TextStyle(color: Palette.clusterMuted, fontSize: 12),
        ),
      ],
    ),
  );
}

/// The same bike's result at the three accuracies: the range narrowing to
/// one number. Illustrative figures, labelled by accuracy.
class _AccuracyArt extends StatelessWidget {
  const _AccuracyArt();

  static const _scaleLow = 30.0;
  static const _scaleHigh = 70.0;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
    decoration: BoxDecoration(
      color: Palette.clusterTop,
      borderRadius: BorderRadius.circular(Radii.card),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (confidence, low, high, figure) in const [
          (Confidence.low, 34.7, 64.0, '34.7–64.0'),
          (Confidence.medium, 40.6, 54.9, '40.6–54.9'),
          (Confidence.high, 44.1, 49.4, '46.6'),
        ])
          _AccuracyRow(
            confidence: confidence,
            low: (low - _scaleLow) / (_scaleHigh - _scaleLow),
            high: (high - _scaleLow) / (_scaleHigh - _scaleLow),
            figure: figure,
          ),
      ],
    ),
  );
}

class _AccuracyRow extends StatelessWidget {
  const _AccuracyRow({
    required this.confidence,
    required this.low,
    required this.high,
    required this.figure,
  });

  final Confidence confidence;

  /// The range's ends as shares of the scale.
  final double low;
  final double high;
  final String figure;

  @override
  Widget build(BuildContext context) {
    final color = accuracyColor(confidence);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                accuracyLabel(confidence),
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 12),
              // Shrinks rather than overflows with large phone text.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        figure,
                        style: figureStyle(
                          24,
                          weight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'km/L',
                        style: figureStyle(12, color: Palette.clusterMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          CustomPaint(
            size: const Size(double.infinity, 6),
            painter: _SpanPainter(low: low, high: high, color: color),
          ),
        ],
      ),
    );
  }
}

/// A track with the range drawn on it, [low] to [high] as shares.
class _SpanPainter extends CustomPainter {
  _SpanPainter({required this.low, required this.high, required this.color});

  final double low;
  final double high;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, radius),
        Paint()..color = Palette.clusterTrack,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(size.width * low, 0, size.width * high, size.height),
          radius,
        ),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_SpanPainter old) =>
      old.low != low || old.high != high || old.color != color;
}

/// Where the rider is in the tour.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Page ${index + 1} of $count',
    excludeSemantics: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: Motion.of(context, Motion.state),
            curve: Motion.stateCurve,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == index ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == index ? Palette.lime : Palette.clusterTrack,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
