import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import 'bike_art.dart';
import 'bike_form.dart';
import 'components.dart';
import 'sign_in_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// A new rider's first minute: what the app does, an optional sign-in, and
/// three questions about their bike. Nothing else.
class FirstRunFlow extends StatefulWidget {
  const FirstRunFlow({super.key});

  @override
  State<FirstRunFlow> createState() => _FirstRunFlowState();
}

class _FirstRunFlowState extends State<FirstRunFlow> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnimatedSwitcher(
      duration: Motion.of(context, Motion.state),
      child: switch (_step) {
        0 => _Welcome(
          key: const ValueKey('welcome'),
          onStart: () => setState(() => _step = state.cloudAvailable ? 1 : 2),
        ),
        1 => SignInScreen(
          key: const ValueKey('sign-in'),
          firstRun: true,
          onDone: () => setState(() => _step = 2),
        ),
        _ => Scaffold(
          key: const ValueKey('bike'),
          appBar: AppBar(title: const Text('Your bike')),
          body: BikeForm(
            submitLabel: 'Start measuring',
            onSubmit: (bike, checkpoint) =>
                AppScope.read(context).saveBike(bike, checkpoint: checkpoint),
          ),
        ),
      },
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Theme(
    data: clusterTheme,
    child: Scaffold(
      backgroundColor: Palette.clusterBottom,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.2, -0.35),
            radius: 0.9,
            colors: [
              Palette.lime.withValues(alpha: 0.14),
              Palette.clusterBottom.withValues(alpha: 0),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandMark(),
                const Spacer(),
                const Entrance(
                  offset: 24,
                  child: Center(child: BikeArt(width: 300)),
                ),
                const SizedBox(height: 32),
                Entrance(
                  delay: const Duration(milliseconds: 120),
                  child: Text(
                    "Know your bike's real mileage",
                    style: figureStyle(
                      40,
                      weight: FontWeight.w700,
                      color: Palette.clusterText,
                      height: 1.05,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Entrance(
                  delay: Duration(milliseconds: 200),
                  child: Text(
                    'From the ₹100–₹500 refuels you already do. No full tank, '
                    'no running dry.',
                    style: TextStyle(
                      color: Palette.clusterText,
                      fontSize: 17,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Entrance(
                  delay: Duration(milliseconds: 280),
                  child: Column(
                    children: [
                      _Promise(
                        icon: Icons.straighten_rounded,
                        text: 'An honest range, not a made-up number',
                      ),
                      _Promise(
                        icon: Icons.bolt_rounded,
                        text: 'A refuel takes seconds to log',
                      ),
                      _Promise(
                        icon: Icons.lock_outline_rounded,
                        text: 'Works offline. No ads. You choose what to share',
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                BrandButton(label: 'Get started', onPressed: onStart),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(icon, size: 20, color: Palette.lime),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Palette.clusterMuted, fontSize: 15),
          ),
        ),
      ],
    ),
  );
}
