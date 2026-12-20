import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'bike_art.dart';
import 'components.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// History's little show (owner, v4.1.4: "bike comes from left… eats the
/// latest fuel entry, something funny"): the rider's bike rides in, gulps
/// the latest fill, and the fill's litres pop up. Replays on a tap and
/// whenever a new fill is logged. With "Remove animations" on, the bike is
/// simply parked with its meal.
class FeedStrip extends StatefulWidget {
  const FeedStrip({super.key, required this.latest});

  /// The newest fill, if any.
  final RefuelEntry? latest;

  @override
  State<FeedStrip> createState() => _FeedStripState();
}

class _FeedStripState extends State<FeedStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Motion.enabled(context)) {
      _play.value = 1;
    } else if (_play.value == 0) {
      _play.forward();
    }
  }

  @override
  void didUpdateWidget(FeedStrip old) {
    super.didUpdateWidget(old);
    if (old.latest?.id != widget.latest?.id) _replay();
  }

  void _replay() {
    if (Motion.enabled(context)) _play.forward(from: 0);
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final latest = widget.latest;
    final caption = latest == null
        ? 'Hungry! Log a refuel to feed your bike.'
        : 'Latest: ${rupees(latest.amount)} · ${litres(latest.litres)} · '
              '${date(context, latest.date)}';
    return Semantics(
      label: caption,
      button: latest != null,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _replay,
        child: ClusterPanel(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 96,
                child: LayoutBuilder(
                  builder: (context, box) => AnimatedBuilder(
                    animation: _play,
                    builder: (context, _) => _Scene(
                      t: _play.value,
                      width: box.maxWidth,
                      size: state.engineSize,
                      litres: latest?.litres,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                caption,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Palette.clusterText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One frame of the show at [t] (0…1):
/// 0–0.55 the bike rides in; 0.55–0.7 it gulps the drop (a bounce);
/// 0.7–1 the litres float up.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.t,
    required this.width,
    required this.size,
    required this.litres,
  });

  final double t;
  final double width;
  final EngineSize size;
  final double? litres;

  @override
  Widget build(BuildContext context) {
    const bikeWidth = 138.0;
    // Room on the right for the litres to float up where the drop was:
    // the photo fills the strip's height, so above the bike is taken.
    final dropX = width - 96;
    // Parked with its front wheel at the drop.
    final parked = dropX - bikeWidth + 20;
    final ride = Curves.easeOutCubic.transform((t / 0.55).clamp(0, 1));
    final x = -bikeWidth + (parked + bikeWidth) * ride;
    final gulp = ((t - 0.55) / 0.15).clamp(0.0, 1.0);
    final bounce = gulp == 0 || gulp == 1
        ? 0.0
        : -6 * (1 - (2 * gulp - 1).abs());
    final rise = ((t - 0.7) / 0.3).clamp(0.0, 1.0);
    final hungry = litres == null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The road.
        Positioned(
          left: 0,
          right: 0,
          bottom: 4,
          child: Container(
            height: 2,
            color: Palette.clusterMuted.withValues(alpha: 0.35),
          ),
        ),
        // The fill, until it's eaten.
        if (!hungry)
          Positioned(
            left: dropX - 14,
            bottom: 14,
            child: Transform.scale(
              scale: 1 - gulp,
              child: const Icon(
                Icons.water_drop_rounded,
                size: 30,
                color: Palette.lime,
              ),
            ),
          ),
        Positioned(
          left: x,
          bottom: 2 - bounce,
          child: BikeArt(width: bikeWidth, size: size),
        ),
        if (!hungry && rise > 0)
          Positioned(
            left: dropX + 26,
            bottom: 18 + 26 * rise,
            child: Opacity(
              opacity: rise < 0.8 ? 1 : (1 - rise) / 0.2 * 0.6 + 0.4,
              child: Text(
                '+${litres!.toStringAsFixed(1)} L',
                style: figureStyle(
                  20,
                  weight: FontWeight.w700,
                  color: Palette.lime,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
