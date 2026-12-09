import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'celebration_screen.dart';
import 'components.dart';
import 'form_fields.dart';
import 'format.dart';
import 'instruments.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Log a refuel, or edit one when [editing] is set. The everyday path is
/// three taps: an amount, the gauge, Save. Checkpoints are recognised from
/// the gauge reading; the odometer is asked for only then.
class RefuelFormScreen extends StatefulWidget {
  const RefuelFormScreen({super.key, this.editing});

  final RefuelEntry? editing;

  @override
  State<RefuelFormScreen> createState() => _RefuelFormScreenState();
}

class _RefuelFormScreenState extends State<RefuelFormScreen> {
  final _form = GlobalKey<FormState>();
  final _odometer = TextEditingController();
  final _odometerFocus = FocusNode();
  final _amount = TextEditingController();
  final _price = TextEditingController();
  late DateTime _date;
  int? _bars;
  bool _full = false;
  FuelGrade? _grade;
  bool _showOdometer = false;
  bool _saving = false;
  bool _prefilled = false;
  int? _prefilledOdometer;
  List<double> _recentPrices = const [];

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    // A message left from the last save would cover the Save button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    _odometerFocus.addListener(_selectLastDigits);
    final entry = widget.editing;
    if (entry != null) {
      _date = entry.date;
      _odometer.text = entry.odometer?.toString() ?? '';
      _showOdometer = entry.odometer != null;
      _amount.text = _plain(entry.amount);
      _price.text = _plain(entry.pricePerLitre);
      _bars = entry.gaugeBars;
      _full = entry.isFull;
      _grade = entry.grade;
    } else {
      // Replaced by the app's clock (the same, on a phone) once in scope.
      _date = DateTime.now();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Once only: later app-state changes must not overwrite what's typed.
    if (_prefilled) return;
    _prefilled = true;
    final state = AppScope.read(context);
    if (widget.editing == null) _date = state.today;
    _recentPrices = [
      ...{
        for (final r in state.log.whereType<RefuelEntry>().toList().reversed)
          r.pricePerLitre,
      }.take(3),
    ];
    if (_editing) return;
    _prefilledOdometer = state.lastOdometer;
    _odometer.text = _prefilledOdometer?.toString() ?? '';
    final price = state.lastPricePerLitre;
    if (price != null) _price.text = _plain(price);
    _grade = state.lastFuelGrade;
  }

  @override
  void dispose() {
    _odometer.dispose();
    _odometerFocus.dispose();
    _amount.dispose();
    _price.dispose();
    super.dispose();
  }

  /// Selects the last three digits so only they need retyping.
  void _selectLastDigits() {
    if (!_odometerFocus.hasFocus) return;
    final length = _odometer.text.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _odometer.selection = TextSelection(
        baseOffset: length > 3 ? length - 3 : 0,
        extentOffset: length,
      );
    });
  }

  /// A new refuel is a checkpoint when its gauge matches the rider's level.
  /// An edited one keeps its own status while its gauge reading is
  /// unchanged: the rider's habit may have changed since, and fixing an
  /// amount must not undo a past measurement.
  bool _isCheckpoint(AppState state) {
    final entry = widget.editing;
    final bars = _full ? null : _bars;
    if (entry != null && entry.gaugeBars == bars && entry.isFull == _full) {
      return entry.isAnchor;
    }
    return isCheckpoint(
      checkpoint: state.checkpointLevel,
      gaugeBars: bars,
      isFull: _full,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final bike = state.bike!;
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final checkpoint = _isCheckpoint(state);

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit refuel' : 'Log refuel'),
        actions: [
          if (_editing)
            IconButton(
              tooltip: 'Delete refuel',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Space.screen,
                  Space.sm,
                  Space.screen,
                  Space.xxl,
                ),
                children: [
                  _Section(
                    title: 'How much did you pay?',
                    child: AmountField(
                      controller: _amount,
                      pricePerLitre: parseDecimal(_price.text),
                      quickAmounts: _editing
                          ? AmountField.defaultQuickAmounts
                          : state.quickPickAmounts,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  _Section(
                    title: 'Fuel gauge before filling',
                    subtitle: 'Read it with the bike upright.',
                    child: FuelGaugePicker(
                      gaugeBars: bike.gaugeBars,
                      bars: _bars,
                      full: _full,
                      checkpoint: state.checkpointLevel,
                      onChanged: (bars, full) => setState(() {
                        _bars = bars;
                        _full = full;
                      }),
                    ),
                  ),
                  _Grow(
                    child: checkpoint
                        ? Padding(
                            padding: const EdgeInsets.only(top: Space.md),
                            child: _CheckpointNote(
                              state: state,
                              editing: _editing,
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: Space.md),
                  _Grow(
                    child: checkpoint || _showOdometer
                        ? SurfaceCard(
                            padding: const EdgeInsets.all(16),
                            child: NumberField(
                              controller: _odometer,
                              focusNode: _odometerFocus,
                              label: 'Odometer',
                              unit: 'km',
                              helper: checkpoint
                                  ? 'Needed for a checkpoint: edit the last '
                                        'digits.'
                                  : 'Optional here. Needed only at your '
                                        'checkpoint '
                                        '(${levelLabel(state.checkpointLevel)}).',
                              style: figureStyle(
                                24,
                                weight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                              validator: (text) {
                                if (text == null || text.trim().isEmpty) {
                                  return checkpoint
                                      ? 'Enter the odometer reading'
                                      : null;
                                }
                                final value = parseWhole(text);
                                if (value == null || value > bike.odometerMax) {
                                  return 'Up to ${bike.odometerDigits} digits';
                                }
                                return null;
                              },
                            ),
                          )
                        // Not a checkpoint: the distance comes from the two
                        // checkpoint readings, so this one isn't needed.
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextButton.icon(
                                onPressed: () =>
                                    setState(() => _showOdometer = true),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Add odometer reading'),
                              ),
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 12,
                                ),
                                child: Text(
                                  'Needed only at your checkpoint '
                                  '(${levelLabel(state.checkpointLevel)}): '
                                  'the km between two checkpoints is what '
                                  'counts.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: brand.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: Space.md),
                  SurfaceCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      shape: const Border(),
                      collapsedShape: const Border(),
                      leading: Icon(Icons.tune_rounded, color: brand.accent),
                      // A first-time rider has no remembered price yet.
                      initiallyExpanded: _price.text.isEmpty,
                      maintainState: true,
                      title: const Text('Price, fuel type and date'),
                      subtitle: Text(
                        '₹${_price.text.isEmpty ? '?' : _price.text}/L · '
                        '${_grade == null ? 'Fuel type not sure' : gradeLabel(_grade!)} · '
                        '${_isToday(_date) ? 'Today' : date(context, _date)}',
                      ),
                      // Room above the first field's floating label.
                      childrenPadding: const EdgeInsets.only(
                        top: 8,
                        bottom: 16,
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PriceField(
                          controller: _price,
                          onChanged: () => setState(() {}),
                        ),
                        if (_recentPrices.length > 1) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final p in _recentPrices)
                                ActionChip(
                                  label: Text('${rupees(p)}/L'),
                                  onPressed: () =>
                                      setState(() => _price.text = _plain(p)),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        FuelGradeField(
                          value: _grade,
                          onChanged: (grade) => setState(() => _grade = grade),
                        ),
                        const SizedBox(height: 16),
                        DateField(
                          label: 'Date',
                          value: _date,
                          text: date(context, _date),
                          onTap: _pickDate,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _SaveBar(
              label: _editing ? 'Save changes' : 'Save refuel',
              busy: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(
        () => _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        ),
      );
    }
  }

  Future<void> _save() async {
    if ((parseDecimal(_price.text) ?? 0) <= 0) {
      _snack(
        'Enter the petrol price per litre (under "Price, fuel type and date").',
      );
      return;
    }
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    final checkpoint = _isCheckpoint(state);
    var odometer = (checkpoint || _showOdometer)
        ? parseWhole(_odometer.text)
        : null;
    final unchanged = !_editing && odometer == _prefilledOdometer;
    if (checkpoint && unchanged && _prefilledOdometer != null) {
      _snack('Update the odometer: a checkpoint needs today\'s reading.');
      return;
    }
    // A pre-filled reading left as it was means "not read".
    if (unchanged) odometer = null;

    final RefuelEntry entry;
    try {
      entry = RefuelEntry(
        id: widget.editing?.id ?? 'new',
        date: _date,
        odometer: odometer,
        amount: parseDecimal(_amount.text)!,
        pricePerLitre: parseDecimal(_price.text)!,
        gaugeBars: _full ? null : _bars,
        isFull: _full,
        isAnchor: checkpoint,
        grade: _grade,
        note: widget.editing?.note ?? '',
      );
    } on ArgumentError catch (e) {
      _snack('${e.message}');
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final fade = Motion.of(context, Motion.enter);
    // The newest message replaces any still showing.
    void tell(String text, IconData icon) => messenger
      ..clearSnackBars()
      ..showSnackBar(snack(text, icon: icon));

    if (_editing) {
      await state.updateEntry(entry);
      navigator.pop();
      tell('Refuel updated', Icons.check_circle_rounded);
      return;
    }
    final outcome = await state.addRefuel(entry);
    switch (outcome) {
      case NewResult(:final chain) when chain.status == ChainStatus.flagged:
        navigator.pop();
        tell(
          'Measurement done, but it looks unusual. Check it on Home.',
          Icons.help_outline_rounded,
        );
      case NewResult(:final chain, :final previous):
        messenger.clearSnackBars();
        navigator.pushReplacement(
          PageRouteBuilder<void>(
            transitionDuration: fade,
            pageBuilder: (_, _, _) =>
                CelebrationScreen(result: chain, previous: previous),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        );
      case MeasuringStarted():
        navigator.pop();
        tell('Checkpoint saved. Measuring from here!', Icons.flag_rounded);
      case RefuelSaved():
        navigator.pop();
        tell('Refuel saved', Icons.check_circle_rounded);
    }
  }

  Future<void> _delete() async {
    final go = await confirm(
      context,
      title: 'Delete this refuel?',
      message: 'Its fuel comes out of the measurement it was part of.',
      action: 'Delete',
    );
    if (!go || !mounted) return;
    await AppScope.read(context).deleteEntry(widget.editing!.id);
    if (mounted) Navigator.pop(context);
  }

  void _snack(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(snack(message, icon: Icons.info_outline_rounded));
}

/// Grows and shrinks smoothly as its child changes; with animations off it
/// just changes (AnimatedSize can't run with a zero duration).
class _Grow extends StatelessWidget {
  const _Grow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Motion.enabled(context)
      ? AnimatedSize(
          duration: Motion.state,
          curve: Motion.stateCurve,
          alignment: Alignment.topCenter,
          child: child,
        )
      : child;
}

/// A titled card on the form.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Brand.of(context).muted,
              ),
            ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Save, pinned above the keyboard.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: brand.page,
        border: Border(top: BorderSide(color: brand.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.screen,
            Space.md,
            Space.screen,
            Space.md,
          ),
          child: BrandButton(
            label: label,
            icon: Icons.check_rounded,
            busy: busy,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}

/// "Checkpoint: …": what this refuel does to the measurement.
class _CheckpointNote extends StatelessWidget {
  const _CheckpointNote({required this.state, required this.editing});

  final AppState state;
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final effect = editing
        ? null
        : anchorEffect(state.analysis?.openChain, state.checkpointLevel);
    final text = switch (effect) {
      AnchorEffect.closesChain =>
        'Checkpoint: this completes your measurement and shows your '
            'mileage.',
      AnchorEffect.startsChain =>
        'Checkpoint: your mileage measurement starts here.',
      AnchorEffect.breaksChain =>
        'Checkpoint: a new measurement starts here. The current one stops, '
            'because your checkpoint changed.',
      _ => 'Checkpoint: this refuel measures your mileage.',
    };
    final closes = effect == AnchorEffect.closesChain;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: BoxDecoration(
        color: brand.limeTint,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: brand.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            closes ? Icons.speed_rounded : Icons.flag_rounded,
            color: brand.onLimeTint,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: brand.onLimeTint,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _isToday(DateTime d) {
  final now = DateTime.now();
  return d.year == now.year && d.month == now.month && d.day == now.day;
}

/// 116.0 → "116", 116.5 → "116.5".
String _plain(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toString();
