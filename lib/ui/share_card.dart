import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../data/android_bridge.dart';
import 'bike_art.dart';
import 'components.dart';
import 'format.dart';
import 'instruments.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Shows the rider's mileage card and shares it as an image: the number,
/// the honest range, how much fuel it rests on, and the cost per km. No
/// location, no log, no phone number.
Future<void> showShareCard(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _ShareSheet(),
);

class _ShareSheet extends StatefulWidget {
  const _ShareSheet();

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _card = GlobalKey();
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final current = state.analysis?.current;
    final theme = Theme.of(context);
    if (current == null) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: EmptyState(
          icon: Icons.ios_share_rounded,
          title: 'Nothing to share yet',
          body: 'Your card appears with your first result.',
        ),
      );
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.screen, 0, Space.screen, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share your mileage', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'The card shows your mileage and fuel cost only: no location, '
              'no log, no phone number.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Brand.of(context).muted,
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: RepaintBoundary(
                key: _card,
                child: _MileageCard(state: state),
              ),
            ),
            const SizedBox(height: 20),
            BrandButton(
              label: 'Share on WhatsApp',
              icon: Icons.chat_rounded,
              busy: _sharing,
              onPressed: () => _share(state, AndroidBridge.whatsApp),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _sharing ? null : () => _share(state, null),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Share'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _share(AppState state, String? target) async {
    setState(() => _sharing = true);
    final current = state.analysis!.current!;
    try {
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await state.bridge.shareImage(
        png!.buffer.asUint8List(),
        'My ${state.bike!.model} does ${estimateMileage(current)} '
        '(accuracy: ${accuracyLabel(current.confidence).toLowerCase()}), measured from '
        '${litres(current.litres)} of real fills. No full tank needed.',
        target: target,
      );
      state.track('card_shared', {
        'to': target == null ? 'share_sheet' : 'whatsapp',
      });
      if (mounted) Navigator.pop(context);
    } on PlatformException catch (e) {
      _failed(e.message ?? e.code);
    } on MissingPluginException {
      _failed('Sharing is not available here');
    }
  }

  void _failed(String why) {
    if (!mounted) return;
    setState(() => _sharing = false);
    tell(context, 'Could not share: $why');
  }
}

/// The card itself: graphite, lime, and only honest numbers.
class _MileageCard extends StatelessWidget {
  const _MileageCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final current = state.analysis!.current!;
    final cost = state.rupeesPerKm;
    return SizedBox(
      width: 320,
      child: ClusterPanel(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const BrandMark(size: 20),
                const Spacer(),
                Flexible(
                  child: Text(
                    state.bikeName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Palette.clusterMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            MileageHeadline(
              value: current.kmpl,
              band: current.band,
              confidence: current.confidence,
              size: 60,
              animate: false,
            ),
            const SizedBox(height: 6),
            Text(
              isSingleFigure(current.confidence)
                  ? 'Range ${bandText(current.band)}'
                  : 'Real mileage, as a range',
              style: const TextStyle(
                color: Palette.clusterText,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            AccuracyScale(spread: current.spread, animate: false),
            const SizedBox(height: 12),
            Text(
              'Measured from ${litres(current.litres)} of real fills',
              style: const TextStyle(color: Palette.clusterText, fontSize: 13),
            ),
            if (cost != null) ...[
              const SizedBox(height: 4),
              Text(
                costPerKmText(cost),
                style: const TextStyle(
                  color: Palette.clusterText,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Text(
              'Measured, not guessed · no full tank needed',
              style: TextStyle(color: Palette.clusterMuted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
