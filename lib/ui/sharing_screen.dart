import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import 'components.dart';
import 'form_fields.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// "Sharing and privacy": what leaves the phone, only with the rider's yes.
/// Two separate choices (mileage for the rankings, with a name; app usage
/// stats), each explained in plain words, and a way to delete what was
/// shared. Opened from the offer on Home and from Settings.
class SharingScreen extends StatefulWidget {
  const SharingScreen({super.key});

  @override
  State<SharingScreen> createState() => _SharingScreenState();
}

class _SharingScreenState extends State<SharingScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  late bool _results;
  late bool _usage;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = AppScope.read(context);
    // Asked for the first time: both start off, the rider turns them on.
    _results = state.sharesResults;
    _usage = state.sharesUsage;
    _name.text = state.riderName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final state = AppScope.read(context);
    await state.saveSharing(
      results: _results,
      usageStats: _usage,
      name: _name.text,
    );
    if (!mounted) return;
    Navigator.pop(context);
    tell(
      context,
      _results || _usage ? 'Thanks for sharing' : 'Nothing is shared',
      icon: Icons.check_circle_rounded,
    );
  }

  Future<void> _delete() async {
    final go = await confirm(
      context,
      title: "Delete what you've shared?",
      message:
          'Your mileage record is removed from the rankings, and usage stats '
          'stop. Your refuels on this phone are not touched.',
      action: 'Delete',
    );
    if (!go || !mounted) return;
    final state = AppScope.read(context);
    await state.deleteSharedData();
    if (!mounted) return;
    setState(() {
      _results = false;
      _usage = false;
    });
    tell(
      context,
      'Deleted. Nothing is shared now.',
      icon: Icons.delete_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final sharedBefore =
        state.sharesResults || state.sharesUsage || state.sharesLogs;
    return Scaffold(
      appBar: AppBar(title: const Text('Sharing and privacy')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Space.screen,
            Space.sm,
            Space.screen,
            Space.huge,
          ),
          children: [
            Text(
              'Nothing leaves this phone unless you choose to share it. You '
              'can change your mind any time.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: Space.lg),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.leaderboard_outlined),
                    title: const Text('Share my mileage'),
                    subtitle: const Text(
                      'Puts your bike in the rankings. Shared: your name, '
                      'your bike model, your mileage range, fuel measured and '
                      'the month. Never your phone number, location or the '
                      'amounts you paid.',
                    ),
                    value: _results,
                    onChanged: (on) => setState(() => _results = on),
                  ),
                  if (_results)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: TextFormField(
                        controller: _name,
                        maxLength: 40,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Your name',
                          helperText:
                              'MeraBiKE may announce this name on its '
                              'leaderboards.',
                          helperMaxLines: 2,
                        ),
                        validator: (text) => (text ?? '').trim().isEmpty
                            ? 'Enter the name to be announced by'
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.md),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SwitchListTile(
                key: const Key('share-logs'),
                secondary: const Icon(Icons.volunteer_activism_outlined),
                title: const Text('Help improve MeraBiKE'),
                subtitle: const Text(
                  'Collects your logs: your name, city and bike, refuels, '
                  'odometer readings and mileage. Never your phone number, '
                  'number plate or location. Turning it off deletes them.',
                ),
                value: state.sharesLogs,
                onChanged: (on) async {
                  await state.saveLogsSharing(on);
                  if (mounted) setState(() => _usage = on);
                },
              ),
            ),
            const SizedBox(height: Space.md),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: SwitchListTile(
                secondary: const Icon(Icons.insights_outlined),
                title: const Text('Share how I use the app'),
                subtitle: const Text(
                  'Which screens you open and any app problems, so MeraBiKE '
                  'gets better. No names, numbers or readings.',
                ),
                value: _usage,
                onChanged: (on) => setState(() => _usage = on),
              ),
            ),
            if (state.sharingError case final error?) ...[
              const SizedBox(height: Space.md),
              AttentionRow(
                icon: Icons.cloud_off_rounded,
                tone: Tone.caution,
                title: 'Not shared yet',
                subtitle: error,
              ),
            ],
            const SizedBox(height: Space.xl),
            BrandButton(label: 'Save', busy: _saving, onPressed: _save),
            if (sharedBefore) ...[
              const SizedBox(height: Space.md),
              Center(
                child: TextButton.icon(
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text("Delete what I've shared"),
                ),
              ),
            ],
            const SizedBox(height: Space.lg),
            Text(
              'Usage stats go to Google Analytics for Firebase, without an '
              'advertising id. Shared mileage is stored on Firebase.',
              style: theme.textTheme.bodySmall?.copyWith(color: brand.muted),
            ),
          ],
        ),
      ),
    );
  }
}
