import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'bike_form.dart';
import 'components.dart';
import 'feedback_screen.dart';
import 'first_run.dart' show AboutYouScreen;
import 'form_fields.dart';
import 'format.dart';
import 'sign_in_screen.dart';
import 'theme/app_theme.dart';
import 'sharing_screen.dart';
import 'theme/tokens.dart';
import 'tour_screen.dart';

/// Account, bike, reminders, appearance; technical options folded under
/// Advanced. Opened from the gear on Home and Garage.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final bike = state.bike!;
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.screen,
          0,
          Space.screen,
          Space.huge,
        ),
        children: [
          const _GroupTitle('Account'),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _AccountTile(state: state),
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('About you'),
                  subtitle: Text(
                    [
                      state.riderName ?? 'Your name',
                      state.city ?? 'your city',
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => AboutYouScreen(
                        submitLabel: 'Save',
                        onDone: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const _GroupTitle('My bike'),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.two_wheeler_rounded),
                  title: Text(bike.model),
                  subtitle: Text(
                    '${bike.gaugeBars}-bar gauge · usually refuel at '
                    '${levelLabel(state.checkpointLevel).toLowerCase()} · '
                    '${_plain(bike.tankLitres)} L tank',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => open(const BikeEditScreen()),
                ),
                ListTile(
                  leading: const Icon(Icons.event_rounded),
                  title: const Text('Service, insurance and PUC'),
                  subtitle: Text(_reminderSummary(state.reminderSettings)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => open(const RemindersScreen()),
                ),
                if (state.notifier.available) _PhoneRemindersTile(state: state),
              ],
            ),
          ),
          const _GroupTitle('Appearance'),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: Text('Phone'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: Text('Dark'),
                    ),
                  ],
                  selected: {state.themeMode},
                  onSelectionChanged: (s) => state.setThemeMode(s.single),
                ),
                const SizedBox(height: 8),
                Text(
                  '"Phone" follows your phone\'s dark mode setting.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Brand.of(context).muted),
                ),
              ],
            ),
          ),
          const _GroupTitle('More'),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.tour_outlined),
                  title: const Text('Take the tour'),
                  subtitle: const Text('Four quick pages on how it works'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      fullscreenDialog: true,
                      builder: (_) => const TourScreen(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.tune_rounded),
                  title: const Text('Advanced'),
                  subtitle: const Text(
                    'Measurement precision, odometer, backup file',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => open(const _AdvancedScreen()),
                ),
                // Builds with a cloud: the rider's sharing choices. Without
                // one, nothing can leave the phone but a sign-in copy.
                if (state.sharingAvailable)
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('Sharing and privacy'),
                    subtitle: Text(_sharingSummary(state)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => open(const SharingScreen()),
                  )
                else
                  const ListTile(
                    leading: Icon(Icons.privacy_tip_outlined),
                    title: Text('Privacy'),
                    subtitle: Text(
                      'No ads, no tracking, no location. Your data stays on '
                      'this phone.',
                    ),
                  ),
                if (state.sharingAvailable)
                  ListTile(
                    leading: const Icon(Icons.feedback_outlined),
                    title: const Text('Send feedback'),
                    subtitle: const Text('Tell us what to make better'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => open(const FeedbackScreen()),
                  ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About and licences'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'MeraBiKE',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _sharingSummary(AppState state) => state.sharesLogs
      ? (state.sharesResults
            ? 'Helping improve the app, and sharing your mileage'
            : 'Helping improve the app with your logs')
      : switch ((state.sharesResults, state.sharesUsage)) {
          (true, true) => 'Sharing your mileage and app usage',
          (true, false) => 'Sharing your mileage for the rankings',
          (false, true) => 'Sharing app usage stats',
          (false, false) => 'No ads, no location. Nothing shared.',
        };

  String _reminderSummary(ReminderSettings r) {
    final parts = [
      if (r.serviceEveryKm != null) 'service every ${km(r.serviceEveryKm!)}',
      if (r.serviceEveryDays != null)
        'service every ${r.serviceEveryDays} days',
      if (r.insuranceExpiry != null) 'insurance',
      if (r.pucExpiry != null) 'PUC',
    ];
    return parts.isEmpty ? 'None set' : parts.join(', ');
  }
}

/// "Remind me on my phone": papers, service and care on the notification
/// shade. While Android doesn't allow them yet, one calm button: "Allow
/// notifications" (Android's question, or the phone's settings once the
/// rider has declined).
class _PhoneRemindersTile extends StatefulWidget {
  const _PhoneRemindersTile({required this.state});

  final AppState state;

  @override
  State<_PhoneRemindersTile> createState() => _PhoneRemindersTileState();
}

class _PhoneRemindersTileState extends State<_PhoneRemindersTile> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the phone's settings: notifications may be allowed now.
    _lifecycle = AppLifecycleListener(
      onResume: widget.state.refreshNotifyAllowed,
    );
    widget.state.refreshNotifyAllowed();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final on = state.phoneRemindersOn;
    final needsAllowing = on && !state.notifyAllowed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: const Text('Remind me on my phone'),
          subtitle: Text(
            !on
                ? 'Off: reminders show only inside the app.'
                : needsAllowing && state.notificationsAsked
                ? "Notifications are off for MeraBiKE in your phone's "
                      'settings.'
                : 'Papers, service and bike care on the day they are due, '
                      'and your monthly report.',
          ),
          value: on,
          onChanged: state.setPhoneReminders,
        ),
        if (needsAllowing)
          Padding(
            padding: const EdgeInsets.fromLTRB(60, 0, 16, 8),
            child: TextButton.icon(
              onPressed: state.allowNotifications,
              icon: const Icon(Icons.notifications_rounded),
              label: Text(
                state.notificationsAsked
                    ? 'Open phone settings'
                    : 'Allow notifications',
              ),
            ),
          ),
      ],
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, Space.xl, 4, Space.sm),
    child: Eyebrow(text),
  );
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    if (!state.cloudAvailable) {
      return const ListTile(
        leading: Icon(Icons.phone_android),
        title: Text('Your data is on this phone'),
        subtitle: Text('Sign-in is not available in this version.'),
      );
    }
    final conflict = state.syncConflict;
    if (conflict != null) {
      return ListTile(
        leading: const Icon(Icons.sync_problem),
        title: const Text('Your account has different data'),
        subtitle: Text(
          'This phone: ${conflict.phoneRefuels} refuels. Your account: '
          '${conflict.cloud.refuels}.',
        ),
        trailing: TextButton(
          onPressed: () => _choose(context),
          child: const Text('Choose'),
        ),
      );
    }
    final phone = state.phoneNumber;
    if (phone == null) {
      return ListTile(
        leading: const Icon(Icons.phone_android),
        title: const Text('Not signed in'),
        subtitle: const Text('Sign in so your refuels come back on any phone.'),
        trailing: FilledButton.tonal(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (context) =>
                  SignInScreen(onDone: () => Navigator.pop(context)),
            ),
          ),
          child: const Text('Sign in'),
        ),
      );
    }
    final saved = state.lastCloudSave;
    final error = state.cloudError;
    final localizations = MaterialLocalizations.of(context);
    if (!state.cloudInSync && error != null) {
      return ListTile(
        leading: const Icon(Icons.cloud_off),
        title: Text(phone),
        subtitle: Text(error),
        trailing: TextButton(
          onPressed: state.retrySync,
          child: const Text('Try again'),
        ),
      );
    }
    return ListTile(
      leading: const Icon(Icons.verified_user_outlined),
      title: Text(phone),
      subtitle: Text(
        error ??
            (saved == null
                ? 'Your data is saved to your account.'
                : 'Saved to your account · ${localizations.formatMediumDate(saved)}, '
                      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(saved))}'),
      ),
      trailing: TextButton(
        onPressed: () => _signOut(context),
        child: const Text('Sign out'),
      ),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final useAccount = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Which data should we keep?'),
        content: const Text('The one you choose replaces the other.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Keep this phone's"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Use my account's"),
          ),
        ],
      ),
    );
    if (useAccount != null) {
      await state.resolveConflict(useAccount: useAccount);
    }
  }

  Future<void> _signOut(BuildContext context) async {
    final go = await confirm(
      context,
      title: 'Sign out?',
      message:
          'Your data stays on this phone. Sign in again to keep it backed '
          'up.',
      action: 'Sign out',
    );
    if (go) await state.signOut();
  }
}

class BikeEditScreen extends StatelessWidget {
  const BikeEditScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My bike')),
    body: BikeForm(
      submitLabel: 'Save',
      onSubmit: (bike, checkpoint) async {
        await AppScope.read(context).saveBike(bike, checkpoint: checkpoint);
        if (context.mounted) Navigator.pop(context);
      },
    ),
  );
}

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  final _form = GlobalKey<FormState>();
  final _serviceKm = TextEditingController();
  final _serviceDays = TextEditingController();
  DateTime? _insurance;
  DateTime? _puc;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final r = AppScope.read(context).reminderSettings;
    _serviceKm.text = r.serviceEveryKm?.toString() ?? '';
    _serviceDays.text = r.serviceEveryDays?.toString() ?? '';
    _insurance = r.insuranceExpiry;
    _puc = r.pucExpiry;
  }

  @override
  void dispose() {
    _serviceKm.dispose();
    _serviceDays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reminders')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Shown on Home when something is due. Leave a field empty to skip '
            'it.',
          ),
          const SizedBox(height: 16),
          NumberField(
            controller: _serviceKm,
            label: 'Service every',
            unit: 'km',
            helper: 'Counted from your last logged service.',
            validator: _emptyOrPositive,
          ),
          const SizedBox(height: 16),
          NumberField(
            controller: _serviceDays,
            label: 'Service every',
            unit: 'days',
            validator: _emptyOrPositive,
          ),
          if (!AppScope.of(context).log.any((e) => e is ServiceEvent))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                "You haven't logged a service yet. Log your last one from "
                'History so the countdown can start.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          _OptionalDateField(
            label: 'Insurance expires on',
            value: _insurance,
            onChanged: (d) => setState(() => _insurance = d),
          ),
          const SizedBox(height: 16),
          _OptionalDateField(
            label: 'PUC certificate expires on',
            value: _puc,
            onChanged: (d) => setState(() => _puc = d),
          ),
          const SizedBox(height: 24),
          BrandButton(label: 'Save reminders', onPressed: _save),
        ],
      ),
    ),
  );

  String? _emptyOrPositive(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    return (parseWhole(text) ?? 0) > 0 ? null : 'A whole number above 0';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    await state.saveReminders(
      ReminderSettings(
        serviceEveryKm: parseWhole(_serviceKm.text),
        serviceEveryDays: parseWhole(_serviceDays.text),
        insuranceExpiry: _insurance,
        pucExpiry: _puc,
      ),
    );
    if (mounted) Navigator.pop(context);
    await state.askNotificationsOnce();
  }
}

class _AdvancedScreen extends StatefulWidget {
  const _AdvancedScreen();

  @override
  State<_AdvancedScreen> createState() => _AdvancedScreenState();
}

class _AdvancedScreenState extends State<_AdvancedScreen> {
  final _form = GlobalKey<FormState>();
  final _u = TextEditingController();
  final _digits = TextEditingController();
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final bike = AppScope.read(context).bike!;
    _u.text = '${bike.prefillUncertaintyLitres}';
    _digits.text = '${bike.odometerDigits}';
  }

  @override
  void dispose() {
    _u.dispose();
    _digits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Advanced')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          NumberField(
            controller: _u,
            label: 'Gauge reading precision',
            prefix: '± ',
            unit: 'litres',
            decimal: true,
            helper:
                'How far off a gauge reading taken just as a bar drops can be. '
                'Bigger means wider, '
                'safer ranges. Default 0.5.',
            validator: (text) {
              final value = parseDecimal(text ?? '');
              return value == null || value < 0 ? 'Enter 0 or more' : null;
            },
          ),
          const SizedBox(height: 16),
          NumberField(
            controller: _digits,
            label: 'Odometer digits',
            unit: 'digits',
            helper:
                'A 5-digit odometer rolls over after 99,999 km; the app '
                'handles that.',
            validator: (text) {
              final value = parseWhole(text ?? '');
              return value == null || value < 4 || value > 7
                  ? 'Between 4 and 7'
                  : null;
            },
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(onPressed: _save, child: const Text('Save')),
          const Divider(height: 48),
          Text('Backup file', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'A copy you keep yourself, for example on Google Drive. Signed-in '
            'riders are backed up automatically.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.upload_file),
                label: const Text('Export'),
              ),
              OutlinedButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.download),
                label: const Text('Import'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    final bike = state.bike!;
    try {
      await state.saveBike(
        Bike(
          model: bike.model,
          tankLitres: bike.tankLitres,
          gaugeBars: bike.gaugeBars,
          expectedKmplMin: bike.expectedKmplMin,
          expectedKmplMax: bike.expectedKmplMax,
          prefillUncertaintyLitres: parseDecimal(_u.text)!,
          fullUncertaintyLitres: bike.fullUncertaintyLitres,
          odometerDigits: parseWhole(_digits.text)!,
        ),
      );
      _snack('Saved');
    } on ArgumentError catch (e) {
      _snack('${e.message}');
    }
  }

  Future<void> _export() async {
    final state = AppScope.read(context);
    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    try {
      final saved = await state.bridge.saveAs(
        'merabike-backup-$stamp.json',
        state.exportJson(now),
      );
      if (saved) _snack('Backup saved');
    } on PlatformException catch (e) {
      _snack('Could not save: ${e.message ?? e.code}');
    }
  }

  Future<void> _import() async {
    final state = AppScope.read(context);
    final String? text;
    try {
      text = await state.bridge.open();
    } on PlatformException catch (e) {
      _snack('Could not open: ${e.message ?? e.code}');
      return;
    }
    if (text == null || !mounted) return;
    final go = await confirm(
      context,
      title: 'Replace all data?',
      message:
          'Everything in the app is replaced by the backup file. Export first '
          'if you want to keep the current data.',
      action: 'Replace',
    );
    if (!go) return;
    try {
      await state.importJson(text);
      _snack('Backup imported');
    } on FormatException catch (e) {
      _snack(e.message);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// A labelled date that may be empty, with a clear button.
class _OptionalDateField extends StatelessWidget {
  const _OptionalDateField({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    final picked = value;
    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final chosen = await showDatePicker(
          context: context,
          initialDate: picked ?? now,
          firstDate: DateTime(now.year - 2),
          lastDate: DateTime(now.year + 5),
        );
        if (chosen != null) onChanged(chosen);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: picked == null
              ? const Icon(Icons.calendar_today)
              : IconButton(
                  tooltip: 'Clear $label',
                  icon: const Icon(Icons.clear),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(picked == null ? 'Not set' : date(context, picked)),
      ),
    );
  }
}

String _plain(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toString();
