import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import 'format.dart';

/// The whole method in five short points, for anyone curious.
class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final level = AppScope.of(context).checkpointLevel;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('How MeraBiKE works')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _Point(
            icon: Icons.flag,
            title: 'Checkpoints',
            body:
                'Refuel ${checkpointHabit(level)}. That moment is a '
                'checkpoint: your tank is at the same level every time.',
          ),
          const _Point(
            icon: Icons.local_gas_station,
            title: 'Refuel as usual',
            body:
                'Between checkpoints, refuel any amount, any time. Just log '
                'what you paid.',
          ),
          const _Point(
            icon: Icons.speed,
            title: 'Your real mileage',
            body:
                'At the next checkpoint the tank is back at the same level, '
                'so the fuel you added is the fuel you used. MeraBiKE divides '
                'the km you rode by it.',
          ),
          const _Point(
            icon: Icons.verified_outlined,
            title: 'Honest accuracy',
            body:
                'Fuel gauges are never exact, so you get a range, like 32–35 '
                'km/L. The more fuel a measurement covers, the tighter the '
                'range gets.',
          ),
          const _Point(
            icon: Icons.build_outlined,
            title: 'Services',
            body:
                'Log your services. Results from before and after a service '
                'are kept apart.',
          ),
          const SizedBox(height: 8),
          Text(
            'Tip: read the gauge with the bike upright, right as the bar '
            'disappears.',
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
