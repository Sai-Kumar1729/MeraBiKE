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
/// measurement the engine accepts. A ring closes around the rider's overall
/// mileage since the last service as it counts up: the range, in the colour
/// of its accuracy, or one number once it is Very good (owner, Dec 2026).
/// Then how sure it is, this measurement's own range, what a km costs, and
/// how it compares. With animations off, all of it is there at once.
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
    // The headline: everything since the last service, this result included.
    final overall = state.analysis?.current;
    final value = overall?.kmpl ?? result.kmpl!;
    final band = overall?.band ?? result.band!;
    final confidence = overall?.confidence ?? result.confidence;
    final single = isSingleFigure(confidence);
    final price = state.lastPricePerLitre;
    final previous = widget.previous;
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
                  accuracyColor(confidence).withValues(alpha: 0.16),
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
                              : 'Your mileage now',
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
                                color: accuracyColor(confidence),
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
                                            color: accuracyColor(confidence),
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
                                spread: overall?.spread ?? result.spread,
                                animate: false,
                              ),
                              if (!single) ...[
                                const SizedBox(height: 12),
                                Text(
                                  singleFigureNote(confidence),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Palette.clusterMuted,
                                    fontSize: 13.5,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        _Reveal(
                          animation: extras,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _ThisMeasurement(result: result),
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

/// This measurement on its own: its range, when, and how far. No maths
/// (owner, Dec 2026).
class _ThisMeasurement extends StatelessWidget {
  const _ThisMeasurement({required this.result});

  final Chain result;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
    decoration: BoxDecoration(
      color: Palette.clusterTop,
      borderRadius: BorderRadius.circular(Radii.card),
      border: Border.all(color: Palette.clusterTrack),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('This measurement', color: Palette.clusterMuted),
        const SizedBox(height: 6),
        Text(
          chainMileage(result),
          style: figureStyle(
            22,
            weight: FontWeight.w700,
            color: Palette.clusterText,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${chainSpan(context, result)} · ${km(result.distanceKm!)} ridden',
          style: const TextStyle(color: Palette.clusterMuted, fontSize: 13),
        ),
      ],
    ),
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
