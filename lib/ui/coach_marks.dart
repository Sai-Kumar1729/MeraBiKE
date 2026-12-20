import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// One pointer: a spot on the screen and two short lines about it.
class CoachStep {
  const CoachStep({
    required this.target,
    required this.title,
    required this.body,
    this.part,
  });

  /// The widget to point at.
  final GlobalKey target;

  /// A part of the target's box (fractions of it, like the last quarter of
  /// the tab bar for Garage); the whole box when null.
  final Rect? part;

  final String title;
  final String body;
}

/// Pointers at Home's buttons, one after another, after the tour (owner,
/// v4.1.4: "coach marks"). The screen dims except for the spot; Skip ends
/// them on any step, and Back too. Completes when they are closed.
Future<void> showCoachMarks(BuildContext context, List<CoachStep> steps) {
  if (steps.isEmpty) return Future.value();
  return Navigator.push<void>(
    context,
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Motion.of(context, Motion.state),
      reverseTransitionDuration: Motion.of(context, Motion.state),
      pageBuilder: (_, _, _) => _CoachOverlay(steps: steps),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _CoachOverlay extends StatefulWidget {
  const _CoachOverlay({required this.steps});

  final List<CoachStep> steps;

  @override
  State<_CoachOverlay> createState() => _CoachOverlayState();
}

class _CoachOverlayState extends State<_CoachOverlay>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  Rect? _spot;
  Size? _size;

  /// Measures the target on every frame for a moment after each step, so
  /// the spot follows Home's entrance animation and any scrolling.
  late final _tracking = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addListener(_measure);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (_size != null && size != _size) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
    _size = size;
  }

  @override
  void dispose() {
    _tracking.dispose();
    super.dispose();
  }

  /// Scrolls the target into view if it's in a list, then tracks it.
  Future<void> _locate() async {
    if (!mounted) return;
    final target = widget.steps[_index].target.currentContext;
    if (target == null) return _next();
    if (Scrollable.maybeOf(target) != null) {
      await Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: Motion.of(context, Motion.state),
      );
    }
    if (!mounted) return;
    _measure();
    _tracking.forward(from: 0);
  }

  void _measure() {
    if (!mounted) return;
    final step = widget.steps[_index];
    final target = step.target.currentContext;
    final box = target?.findRenderObject() as RenderBox?;
    final overlay = context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null || !box.hasSize || !box.attached) {
      return;
    }
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    var rect = topLeft & box.size;
    if (step.part case final part?) {
      rect = Rect.fromLTWH(
        rect.left + part.left * rect.width,
        rect.top + part.top * rect.height,
        part.width * rect.width,
        part.height * rect.height,
      );
    }
    // A little room around it, kept on the screen (the Garage tab sits at
    // the corner).
    rect = rect.inflate(6).intersect((Offset.zero & overlay.size).deflate(3));
    if (rect != _spot) setState(() => _spot = rect);
  }

  void _next() {
    if (_index >= widget.steps.length - 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _index++;
      _spot = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final last = _index == widget.steps.length - 1;
    final spot = _spot;
    final size = MediaQuery.sizeOf(context);
    // The bubble goes below the spot when it's in the top half, else above.
    final below = spot == null || spot.center.dy < size.height / 2;
    final theme = clusterTheme;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: CustomPaint(painter: _DimPainter(spot)),
            ),
          ),
          if (spot != null)
            Positioned(
              left: 20,
              right: 20,
              top: below ? spot.bottom + 14 : null,
              bottom: below ? null : size.height - spot.top + 14,
              child: Theme(
                data: theme,
                child: Container(
                  key: const Key('coach-bubble'),
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
                  decoration: BoxDecoration(
                    color: Palette.clusterTop,
                    borderRadius: BorderRadius.circular(Radii.card),
                    border: Border.all(
                      color: Palette.lime.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        step.title,
                        style: figureStyle(
                          22,
                          weight: FontWeight.w700,
                          color: Palette.clusterText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          step.body,
                          style: const TextStyle(
                            color: Palette.clusterText,
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '${_index + 1} of ${widget.steps.length}',
                            style: const TextStyle(
                              color: Palette.clusterMuted,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          if (!last)
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Skip'),
                            ),
                          TextButton(
                            onPressed: _next,
                            child: Text(last ? 'Got it' : 'Next'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The screen dimmed, with a rounded hole and a lime ring around [spot].
class _DimPainter extends CustomPainter {
  const _DimPainter(this.spot);

  final Rect? spot;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xC0000000);
    final spot = this.spot;
    if (spot == null) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final hole = RRect.fromRectAndRadius(spot, const Radius.circular(18));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(hole),
      ),
      dim,
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Palette.lime,
    );
  }

  @override
  bool shouldRepaint(_DimPainter oldDelegate) => oldDelegate.spot != spot;
}
