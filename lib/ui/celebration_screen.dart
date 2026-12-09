import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'format.dart';
import 'instruments.dart';
import 'share_card.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// The payoff for the habit, shown only when a refuel completes a
/// measurement the engine accepts. A lime ring closes around the result as
/// it counts up: the range, in the colour of its accuracy, or one number
/// once it rests on more than 8 L. Then how sure it is, how it was worked
/// out, what it costs, and how it compares. With animations off, all of it
/// is there at once.
class CelebrationScreen extends StatefulWidget {
  const CelebrationScreen({
    super.key,
    required this.result,
    required this.previous,
  });

  final Chain result;

  /// The previous result; null for the rider's very first result.
  final Chain? previous;

  @override
  State<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends State<CelebrationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  late final List<Milestone> _milestones;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _milestones = AppScope.read(context).newMilestones;
    _reveal.addStatusListener((status) {
      if (status == AnimationStatus.completed) HapticFeedback.mediumImpact();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.enabled(context)) {
      _reveal.forward();
    } else {
      _reveal.value = 1;
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  Animation<double> _phase(double from, double to) => CurvedAnimation(
    parent: _reveal,
    curve: Interval(from, to, curve: Curves.easeOutCubic),
  );

  void _done() {
    AppScope.read(context).markMilestonesSeen();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final result = widget.result;
    final value = result.kmpl!;
    final band = result.band!;
    final single = isSingleFigure(result.confidence);
    final price = state.lastPricePerLitre;
    final previous = widget.previous;
    final overall = state.analysis?.current;
    final ring = _phase(0, 0.6);
    final count = _phase(0.08, 0.62);
    final details = _phase(0.55, 0.85);
    final extras = _phase(0.7, 1);

    return Theme(
      data: clusterTheme,
      child: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) AppScope.read(context).markMilestonesSeen();
        },
        child: Scaffold(
          backgroundColor: Palette.clusterBottom,
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.45),
                radius: 0.9,
                colors: [
                  accuracyColor(result.confidence).withValues(alpha: 0.16),
                  Palette.clusterBottom.withValues(alpha: 0),
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                      children: [
                        Text(
                          previous == null
                              ? "Your bike's real mileage"
                              : 'New measurement',
                          textAlign: TextAlign.center,
                          style: eyebrowStyle(Palette.lime)
                              .copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: AnimatedBuilder(
                            animation: _reveal,
                            builder: (context, _) => CustomPaint(
                              painter: RingPainter(
                                value: ring.value,
                                stroke: 10,
                                color: accuracyColor(result.confidence),
                              ),
                              child: SizedBox.square(
                                dimension: 236,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 30,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          _figure(
                                            value,
                                            band,
                                            single,
                                            count.value,
                                          ),
                                          style: figureStyle(
                                            single ? 76 : 60,
                                            weight: FontWeight.w700,
                                            color: accuracyColor(
                                              result.confidence,
                                            ),
                                            height: 1,
                                            letterSpacing: single ? -1.5 : -1,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'km/L',
                                      style: figureStyle(
                                        22,
                                        color: Palette.clusterMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        _Reveal(
                          animation: details,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                single
                                    ? 'Range ${bandText(band)}'
                                    : 'Your real mileage is in this range',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Palette.clusterText,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 16),
                              AccuracyScale(
                                litres: result.litres,
                                animate: false,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        _Reveal(
                          animation: extras,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (overall != null) ...[
                                _OverallNote(
                                  overall: overall,
                                  // Only this result counts so far: no need
                                  // to repeat its range.
                                  alone:
                                      (overall.litres - result.litres).abs() <
                                      1e-9,
                                ),
                                const SizedBox(height: 12),
                              ],
                              _HowCard(result: result),
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (price != null)
                                    _Fact(
                                      icon: Icons.currency_rupee_rounded,
                                      text: _costText(
                                        price,
                                        value,
                                        band,
                                        single,
                                      ),
                                    ),
                                  if (previous != null)
                                    _Fact(
                                      icon: _trendIcon(result, previous),
                                      text: _comparison(result, previous),
                                    ),
                                ],
                              ),
                              for (final m in _milestones) ...[
                                const SizedBox(height: 12),
                                _MilestoneBadge(milestone: m),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.analysis?.current != null)
                          BrandButton(
                            label: 'Share',
                            icon: Icons.ios_share_rounded,
                            onPressed: () => showShareCard(context),
                          ),
                        const SizedBox(height: 6),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Palette.clusterText,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _done,
                          child: const Text('Done'),
                        ),
                      ],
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

/// "How it was worked out": distance ÷ fuel, in the rider's words.
class _HowCard extends StatelessWidget {
  const _HowCard({required this.result});

  final Chain result;

  @override
  Widget build(BuildContext context) {
    final fills = result.countedFills.length;
    final single = isSingleFigure(result.confidence);
    final muted = const TextStyle(color: Palette.clusterMuted, fontSize: 13);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Palette.clusterTop,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: Palette.clusterTrack),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('How it was worked out', color: Palette.clusterMuted),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _HowFigure(
                  value: km(result.distanceKm!),
                  label: 'ridden',
                ),
              ),
              Text('÷', style: figureStyle(24, color: Palette.clusterMuted)),
              Expanded(
                child: _HowFigure(
                  value: '${result.litres.toStringAsFixed(2)} L',
                  label: 'fuel used',
                ),
              ),
              Text('=', style: figureStyle(24, color: Palette.clusterMuted)),
              Expanded(
                child: _HowFigure(
                  value: kmpl(result.kmpl!),
                  label: single ? 'km/L' : 'km/L, middle',
                  lime: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Checkpoint to checkpoint, ${chainSpan(context, result)}. Fuel '
            'used is what you paid ÷ the price, over $fills '
            'refuel${fills == 1 ? '' : 's'}. A fuel gauge can\'t be read '
            'exactly, so the real figure can be anywhere in '
            '${bandText(result.band!)}. The more fuel measured, the less '
            'that matters.',
            style: muted.copyWith(height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _HowFigure extends StatelessWidget {
  const _HowFigure({
    required this.value,
    required this.label,
    this.lime = false,
  });

  final String value;
  final String label;
  final bool lime;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: figureStyle(
            20,
            weight: FontWeight.w700,
            color: lime ? Palette.lime : Palette.clusterText,
          ),
        ),
      ),
      Text(
        label,
        style: const TextStyle(color: Palette.clusterMuted, fontSize: 12),
      ),
    ],
  );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    decoration: BoxDecoration(
      color: Palette.clusterTop,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Palette.clusterTrack),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: Palette.lime),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              color: Palette.clusterText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _MilestoneBadge extends StatelessWidget {
  const _MilestoneBadge({required this.milestone});

  final Milestone milestone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: Palette.lime.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(Radii.card),
      border: Border.all(color: Palette.lime.withValues(alpha: 0.35)),
    ),
    child: Row(
      children: [
        Icon(milestoneIcon(milestone.kind), color: Palette.lime),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Milestone: ${milestoneTitle(milestone.kind)}',
                style: const TextStyle(
                  color: Palette.clusterText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                milestoneDetail(milestone.kind),
                style: const TextStyle(
                  color: Palette.clusterMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) => Opacity(
      opacity: animation.value,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - animation.value)),
        child: child,
      ),
    ),
  );
}

/// The figure inside the ring at count-up step [t]: one number, or the
/// range with both ends counting together.
String _figure(double value, KmplBand band, bool single, double t) {
  if (single) return kmpl(value * t);
  final high = band.high;
  return high == null
      ? '${kmpl(band.low * t)}+'
      : '${kmpl(band.low * t)}–${kmpl(high * t)}';
}

/// "About ₹2.27 per km" for one number, "₹2.06–2.79 per km" for a range.
String _costText(double price, double value, KmplBand band, bool single) {
  if (single) return 'About ₹${(price / value).toStringAsFixed(2)} per km';
  final high = band.high;
  final most = (price / band.low).toStringAsFixed(2);
  return high == null
      ? 'Up to ₹$most per km'
      : '₹${(price / high).toStringAsFixed(2)}–$most per km';
}

/// -1 lower, 0 the same, 1 higher: a difference is claimed only when the
/// two ranges don't overlap (as with the fuel comparison).
int _direction(Chain now, Chain before) {
  final a = now.band!;
  final b = before.band!;
  final bHigh = b.high;
  final aHigh = a.high;
  if (bHigh != null && a.low > bHigh) return 1;
  if (aHigh != null && aHigh < b.low) return -1;
  return 0;
}

String _comparison(Chain now, Chain before) =>
    switch (_direction(now, before)) {
      1 => 'Clearly higher than last time',
      -1 => 'Clearly lower than last time',
      _ => 'In the same range as last time',
    };

IconData _trendIcon(Chain now, Chain before) =>
    switch (_direction(now, before)) {
      1 => Icons.trending_up_rounded,
      -1 => Icons.trending_down_rounded,
      _ => Icons.trending_flat_rounded,
    };

/// Where the rider's overall mileage stands after this result: one number
/// already, or how much more fuel until it is.
class _OverallNote extends StatelessWidget {
  const _OverallNote({required this.overall, required this.alone});

  final OverallEstimate overall;

  /// The overall figure is this result alone.
  final bool alone;

  @override
  Widget build(BuildContext context) {
    final single = isSingleFigure(overall.confidence);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: accuracyColor(overall.confidence).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(
          color: accuracyColor(overall.confidence).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Icon(
            single ? Icons.verified_rounded : Icons.local_gas_station_rounded,
            color: accuracyColor(overall.confidence),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              switch ((alone, single)) {
                (true, true) =>
                  'Enough fuel measured for one number you can trust.',
                (true, false) => singleFigureNote(overall.litres),
                (false, true) =>
                  'Your measurements together: ${estimateMileage(overall)}, '
                      'one number you can trust.',
                (false, false) =>
                  'Your measurements together: ${bandText(overall.band)}. '
                      '${singleFigureNote(overall.litres)}',
              },
              style: const TextStyle(
                color: Palette.clusterText,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
