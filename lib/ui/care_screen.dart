import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'form_fields.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// One Bike care item: log that it was done, change how often to do it,
/// and see when it was done before. Reminders count from the last record;
/// nothing here guesses at the bike's condition.
class CareScreen extends StatefulWidget {
  const CareScreen({super.key, required this.item});

  final CareItem item;

  @override
  State<CareScreen> createState() => _CareScreenState();
}

class _CareScreenState extends State<CareScreen> {
  final _logForm = GlobalKey<FormState>();
  final _intervalForm = GlobalKey<FormState>();
  final _odometer = TextEditingController();
  final _note = TextEditingController();
  final _everyKm = TextEditingController();
  final _everyDays = TextEditingController();
  DateTime _date = DateTime.now();
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = AppScope.read(context);
    _date = state.today;
    _odometer.text = state.currentOdometer?.toString() ?? '';
    final interval = state.careIntervals[widget.item]!;
    _everyKm.text = interval.everyKm?.toString() ?? '';
    _everyDays.text = interval.everyDays?.toString() ?? '';
  }

  @override
  void dispose() {
    _odometer.dispose();
    _note.dispose();
    _everyKm.dispose();
    _everyDays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final item = widget.item;
    final status = state.careStatusList
        .where((s) => s.item == item)
        .firstOrNull;
    final history = [
      for (final r in state.careRecords.reversed)
        if (r.item == item) r,
    ];
    final bike = state.bike!;

    return Scaffold(
      appBar: AppBar(title: Text(careTitle(item))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.screen,
          Space.sm,
          Space.screen,
          Space.huge,
        ),
        children: [
          AttentionRow(
            icon: careIcon(item),
            tone: switch (status?.state) {
              _ when status == null || status.needsFirstRecord => Tone.neutral,
              DueState.overdue => Tone.attention,
              DueState.dueSoon => Tone.caution,
              _ => Tone.positive,
            },
            title: status == null ? 'Reminder off' : careDetail(status),
            subtitle: status?.last == null
                ? _advice(item)
                : 'Last done ${date(context, status!.last!.date)}'
                      '${status.last!.odometer == null ? '' : ' at ${km(status.last!.odometer!)}'}',
          ),
          const SizedBox(height: Space.sm),
          SurfaceCard(
            child: Form(
              key: _logForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Log it', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  DateField(
                    label: 'Date done',
                    value: _date,
                    text: date(context, _date),
                    onTap: _pickDate,
                  ),
                  const SizedBox(height: 12),
                  NumberField(
                    controller: _odometer,
                    label: 'Odometer',
                    unit: 'km',
                    helper: 'Optional, but km reminders need it.',
                    validator: (text) {
                      if (text == null || text.trim().isEmpty) return null;
                      final value = parseWhole(text);
                      if (value == null || value > bike.odometerMax) {
                        return 'Up to ${bike.odometerDigits} digits';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _note,
                    decoration: const InputDecoration(
                      labelText: 'Note',
                      hintText: 'Optional: brand, shop, cost…',
                    ),
                  ),
                  const SizedBox(height: 16),
                  BrandButton(
                    icon: Icons.check_rounded,
                    label: 'Save',
                    onPressed: _log,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.md),
          SurfaceCard(
            child: Form(
              key: _intervalForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Remind me', style: theme.textTheme.titleMedium),
                  Text(
                    'Whichever comes first. Leave both empty to switch this '
                    'reminder off.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: brand.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: NumberField(
                          controller: _everyKm,
                          label: 'Every',
                          unit: 'km',
                          validator: _emptyOrPositive,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NumberField(
                          controller: _everyDays,
                          label: 'Every',
                          unit: 'days',
                          validator: _emptyOrPositive,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  for (final s in careSuggestions(state.bikeModel, item))
                    _SuggestionTile(
                      suggestion: s,
                      selected: _matches(s.interval),
                      onTap: () => setState(() {
                        _everyKm.text = s.interval.everyKm?.toString() ?? '';
                        _everyDays.text =
                            s.interval.everyDays?.toString() ?? '';
                      }),
                    ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: OutlinedButton(
                      onPressed: _saveInterval,
                      child: const Text('Save reminder'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (history.isNotEmpty) ...[
            const SectionHeader('Done before'),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final r in history)
                    ListTile(
                      leading: Icon(
                        Icons.check_circle_rounded,
                        color: brand.accent,
                      ),
                      title: Text(date(context, r.date)),
                      subtitle: Text(
                        [
                          if (r.odometer != null) km(r.odometer!),
                          if (r.note.isNotEmpty) r.note,
                        ].join(' · ').ifEmpty('No details'),
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => _delete(r),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _matches(CareInterval interval) =>
      parseWhole(_everyKm.text) == interval.everyKm &&
      parseWhole(_everyDays.text) == interval.everyDays;

  String? _emptyOrPositive(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    return (parseWhole(text) ?? 0) > 0 ? null : 'Above 0';
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _log() async {
    if (!_logForm.currentState!.validate()) return;
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await state.saveCare(
      CareRecord(
        id: 'new',
        item: widget.item,
        date: _date,
        odometer: parseWhole(_odometer.text),
        note: _note.text.trim(),
      ),
    );
    navigator.pop();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        snack(
          '${careTitle(widget.item)} logged',
          icon: Icons.check_circle_rounded,
        ),
      );
    // The countdown has started: a good moment to ask to notify.
    await state.askNotificationsOnce();
  }

  Future<void> _saveInterval() async {
    if (!_intervalForm.currentState!.validate()) return;
    final state = AppScope.read(context);
    await state.saveCareInterval(
      widget.item,
      CareInterval(
        everyKm: parseWhole(_everyKm.text),
        everyDays: parseWhole(_everyDays.text),
      ),
    );
    if (mounted) {
      tell(context, 'Reminder saved', icon: Icons.check_circle_rounded);
    }
    await state.askNotificationsOnce();
  }

  Future<void> _delete(CareRecord record) async {
    final go = await confirm(
      context,
      title: 'Delete this record?',
      message: 'The reminder counts from the one before it.',
      action: 'Delete',
    );
    if (!go || !mounted) return;
    await AppScope.read(context).deleteCare(record.id);
  }
}

/// One way to set the reminder, from the maker, from what riders do, or
/// typical for a commuter bike. Tapping it fills the fields.
class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.suggestion,
    required this.selected,
    required this.onTap,
  });

  final CareSuggestion suggestion;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? brand.limeTint : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.input),
          side: BorderSide(
            color: selected
                ? brand.accent
                : theme.colorScheme.outline.withValues(alpha: 0.6),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.input),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? brand.accent : brand.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(suggestion.title, style: theme.textTheme.labelLarge),
                      Text(
                        intervalText(suggestion.interval),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        suggestion.why,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: brand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A plain first step for each item; no diagnosis, only what to look at.
String _advice(CareItem item) => switch (item) {
  CareItem.engineOil => 'Log your last oil change so the countdown can start.',
  CareItem.chainLube =>
    'A clean, lubed drive chain lasts longer. Log the last time.',
  CareItem.airFilter =>
    'Usually replaced at a service; sooner if you ride in dust.',
  CareItem.brakes => 'Pads, cable or fluid: log when they were last checked.',
  CareItem.tyres =>
    'Check the pressure when the tyres are cold; the right values are on '
        'a sticker or in the manual.',
  CareItem.battery => 'Log when the battery was last checked or changed.',
};

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
