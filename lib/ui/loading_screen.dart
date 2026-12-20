import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart' show EngineSize;
import 'bike_art.dart';
import 'components.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Tips for the loading screen (owner, v4.1.4: "add all these hidden
/// features as tips on the loading screen"). Each names where to find it.
List<String> loadingTips({required bool cloud}) => [
  'Long-press the MeraBiKE icon on your home screen to log a refuel '
      'straight away.',
  'Add the MeraBiKE widget to your home screen to see your mileage at a '
      'glance.',
  'Made a mistake? Tap any refuel in History to fix or delete it.',
  'Forgot to log a refuel? In History, open a measurement\'s ⋮ menu and '
      'choose "Missed a refuel?".',
  'No refuel today? Tap Odometer on Home to add today\'s reading. It keeps '
      'your range left right.',
  'In Insights, tap a month to see its weeks, then a week to see its days.',
  'Share your mileage card on WhatsApp from the share button on Home.',
  'Refuel just as a bar drops on the gauge for the sharpest number.',
  'Tap an earned badge in Garage to replay its celebration.',
  'Set insurance and PUC dates in Garage, and your phone reminds you before '
      'they run out.',
  'Prefer dark screens? Choose Dark under Appearance in Settings.',
  'Tap Petrol on Home to enter the price your pump charges.',
  if (cloud)
    'Sign in with your phone number in Settings to keep a copy of your '
        'data, safe if you change phones.',
];

/// The first 1.5 s of every launch: the rider's bike on graphite, a lime
/// bar filling, and one tip. A tap skips it (owner, v4.1.4).
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, required this.onDone, this.tipIndex});

  final VoidCallback onDone;

  /// Which tip; a random one when null.
  final int? tipIndex;

  static const duration = Duration(milliseconds: 1500);

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: LoadingScreen.duration,
  );
  Timer? _timer;
  bool _done = false;
  String? _tip;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tip != null) return;
    final tips = loadingTips(cloud: AppScope.read(context).cloudAvailable);
    _tip =
        tips[(widget.tipIndex ?? math.Random().nextInt(tips.length)) %
            tips.length];
    if (Motion.enabled(context)) {
      _progress.forward();
    } else {
      _progress.value = 1;
    }
    _timer = Timer(LoadingScreen.duration, _finish);
    // Both bike pictures decoded while this shows, so Home's appears at once.
    for (final size in EngineSize.values) {
      precacheImage(AssetImage(bikePicture(size)), context);
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _timer?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Theme(
      data: clusterTheme,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Scaffold(
          backgroundColor: Palette.clusterBottom,
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.25),
                radius: 0.85,
                colors: [
                  Palette.lime.withValues(alpha: 0.13),
                  Palette.clusterBottom.withValues(alpha: 0),
                ],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    Semantics(
                      label: 'MeraBiKE',
                      child: Text(
                        'MeraBiKE',
                        style: figureStyle(
                          34,
                          weight: FontWeight.w700,
                          color: Palette.clusterText,
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.xxl),
                    AnimatedBuilder(
                      animation: _progress,
                      builder: (context, child) => Transform.translate(
                        // The bike rolls in a little as the bar fills.
                        offset: Offset(
                          -24 * (1 - Curves.easeOut.transform(_progress.value)),
                          0,
                        ),
                        child: child,
                      ),
                      child: BikeArt(width: 260, size: state.engineSize),
                    ),
                    const SizedBox(height: Space.xxl),
                    SizedBox(
                      width: 180,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: AnimatedBuilder(
                          animation: _progress,
                          builder: (context, _) => LinearProgressIndicator(
                            value: _progress.value,
                            minHeight: 5,
                            color: Palette.lime,
                            backgroundColor: Palette.clusterTrack,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(flex: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lightbulb_outline_rounded,
                          color: Palette.lime,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Did you know?',
                                style: figureStyle(
                                  16,
                                  weight: FontWeight.w600,
                                  color: Palette.lime,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _tip ?? '',
                                key: const Key('loading-tip'),
                                style: const TextStyle(
                                  color: Palette.clusterText,
                                  fontSize: 15,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.lg),
                    const Text(
                      'Tap to skip',
                      style: TextStyle(
                        color: Palette.clusterMuted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
