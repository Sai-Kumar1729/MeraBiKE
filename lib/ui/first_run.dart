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
        2 => AboutYouScreen(
          key: const ValueKey('about'),
          // The logs question only when they can be sent (a cloud build).
          onDone: () => setState(
            () => _step = state.logsAsked || !state.sharingAvailable ? 4 : 3,
          ),
        ),
        3 => _AskLogs(
          key: const ValueKey('logs'),
          onDone: () => setState(() => _step = 4),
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

/// "What should we call you?" and the city (owner, v4.1.4: ask the name at
/// the start; a city gives a starting petrol price).
/// Also Settings → About you, with [submitLabel] "Save".
class AboutYouScreen extends StatefulWidget {
  const AboutYouScreen({
    super.key,
    required this.onDone,
    this.submitLabel = 'Next',
  });

  final VoidCallback onDone;
  final String submitLabel;

  @override
  State<AboutYouScreen> createState() => _AboutYouState();
}

class _AboutYouState extends State<AboutYouScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  String? _city;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = AppScope.read(context);
    _name.text = state.riderName ?? '';
    _city = state.city;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final muted = Brand.of(context).muted;
    return Scaffold(
      appBar: AppBar(title: const Text('About you')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(Space.screen),
          children: [
            Text(
              'What should we call you?',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Your name'),
              validator: (text) => (text ?? '').trim().isEmpty
                  ? 'Enter your name'
                  : (text!.trim().length > 40 ? 'Up to 40 letters' : null),
            ),
            const SizedBox(height: 24),
            Text('Your city', style: theme.textTheme.titleMedium),
            Text(
              "For today's petrol price there. You can always enter your own.",
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _city,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'City'),
              items: [
                for (final c in state.prices.cities)
                  DropdownMenuItem(value: c.city, child: Text(c.city)),
                const DropdownMenuItem(
                  value: _otherCity,
                  child: Text('Another city'),
                ),
              ],
              onChanged: (city) => setState(() => _city = city),
            ),
            const SizedBox(height: 32),
            BrandButton(
              label: widget.submitLabel,
              onPressed: () async {
                if (!_form.currentState!.validate()) return;
                await AppScope.read(context).saveProfile(
                  name: _name.text,
                  city: _city == _otherCity ? null : _city,
                );
                widget.onDone();
              },
            ),
          ],
        ),
      ),
    );
  }
}

const _otherCity = '__other__';

/// The one ask at setup (owner, v4.1.4: "please grant permission to track
/// your logs for better improvements"), in plain words, with what is and
/// isn't collected. Nothing leaves the phone until "Allow".
class _AskLogs extends StatelessWidget {
  const _AskLogs({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Brand.of(context).muted;
    final brand = Brand.of(context);
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: brand.accent),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
    Future<void> answer(bool allow) async {
      await AppScope.read(context).saveLogsSharing(allow);
      onDone();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Help us improve')),
      body: ListView(
        padding: const EdgeInsets.all(Space.screen),
        children: [
          Text(
            'Please allow MeraBiKE to collect your logs',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'It helps us make the app better for every rider.',
            style: theme.textTheme.bodyLarge?.copyWith(color: muted),
          ),
          const SizedBox(height: 24),
          line(
            Icons.check_circle_outline_rounded,
            'Your name, city and bike, your refuels and odometer readings, '
            'your mileage, and how you use the app.',
          ),
          line(
            Icons.block_rounded,
            'Never your phone number, number plate or location.',
          ),
          line(
            Icons.toggle_on_outlined,
            'Change your mind any time in Settings, under Sharing and '
            'privacy. Turning it off deletes what was sent.',
          ),
          const SizedBox(height: 24),
          BrandButton(label: 'Allow', onPressed: () => answer(true)),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => answer(false),
            child: const Text('Not now'),
          ),
        ],
      ),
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
