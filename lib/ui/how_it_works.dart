import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'format.dart';

/// What to do, in five short points. What the rider does, never how the
/// numbers are worked out (owner, Dec 2026).
class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final level = AppScope.of(context).checkpointLevel;
    final theme = Theme.of(context);
    final sharpest = switch (level) {
      AnchorLevel(kind: AnchorKind.full) =>
        'Filling to the top gives the sharpest number.',
      AnchorLevel(bars: 0) =>
        'Refuelling just as the last bar goes gives the sharpest number.',
      _ =>
        'Refuelling just as it drops to ${levelLabel(level).toLowerCase()} '
            'gives the sharpest number.',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('How MeraBiKE works')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const _Point(
            icon: Icons.local_gas_station,
            title: 'Log every refuel',
            body: 'What you paid, any amount, any time. No full tank needed.',
          ),
          const _Point(
            icon: Icons.local_gas_station_outlined,
            title: 'The gauge before filling',
            body:
                'Tap the bars it shows, with the bike upright. Ran out? '
                'Say so: that helps too.',
          ),
          const _Point(
            icon: Icons.speed,
            title: 'The odometer, whenever you can',
            body:
                'From your second reading, MeraBiKE shows your real mileage '
                'and keeps it up to date.',
          ),
          _Point(
            icon: Icons.verified_outlined,
            title: 'A range first, then one number',
            body:
                'Fuel gauges are never exact, so you start with a range, '
                'like 32–35 km/L. It narrows as you log. $sharpest',
          ),
          const _Point(
            icon: Icons.build_outlined,
            title: 'Services',
            body:
                'Log your services. Mileage from before and after a service '
                'is kept apart.',
          ),
          const SizedBox(height: 8),
          Text(
            'Forgot to log a refuel? Add it from History: a missing refuel '
            'makes the mileage look better than it is.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
