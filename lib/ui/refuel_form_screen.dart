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
///
/// With [reading] (or when editing a reading) it is "Update odometer"
/// (owner, v4.1.4): the odometer whenever the rider sees it, and the gauge
/// if they like. No money, so no amount or price.
class RefuelFormScreen extends StatefulWidget {
  const RefuelFormScreen({super.key, this.editing, this.reading = false});

  final RefuelEntry? editing;
  final bool reading;

  @override
  State<RefuelFormScreen> createState() => _RefuelFormScreenState();
}

class _RefuelFormScreenState extends State<RefuelFormScreen> {
  final _form = GlobalKey<FormState>();
  final _odometer = TextEditingController();
  final _odometerFocus = FocusNode();
  final _amount = TextEditingController();
  final _price = TextEditingController();
  final _pumpLitres = TextEditingController();
  late DateTime _date;
  int? _bars;
  bool _full = false;
  bool _ranOut = false;

  /// The rider's own answer to "just dropped"; null means the default
  /// (ticked at their usual level).
  bool? _justDroppedChoice;
  FuelGrade? _grade;
  bool _saving = false;
  bool _prefilled = false;
  int? _prefilledOdometer;
  List<double> _recentPrices = const [];

  bool get _editing => widget.editing != null;

  /// An odometer reading, not a fill.
  bool get _reading => widget.reading || (widget.editing?.isReading ?? false);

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
      _amount.text = _plain(entry.amount);
      _price.text = _plain(entry.pricePerLitre);
      if (entry.pumpLitres case final litres?) {
        _pumpLitres.text = _plain(litres);
      }
      _bars = entry.gaugeBars;
      _full = entry.isFull;
      _ranOut = entry.ranOut;
      _justDroppedChoice = entry.gaugeBars == null ? null : entry.justDropped;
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
      ...{for (final r in state.log.fills.toList().reversed) r.pricePerLitre}
          .take(3),
    ];
    if (_editing) return;
    _prefilledOdometer = state.lastOdometer;
    // A reading starts empty: the rider types what they see now.
    _odometer.text = _reading ? '' : _prefilledOdometer?.toString() ?? '';
    final price = state.startingPrice;
    if (price != null) _price.text = _plain(price);
    _grade = state.lastFuelGrade;
  }

  @override
  void dispose() {
    _odometer.dispose();
    _odometerFocus.dispose();
    _amount.dispose();
    _price.dispose();
    _pumpLitres.dispose();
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

  /// "Just dropped": the rider's answer, or ticked at their usual level.
  bool _justDropped(AppState state) =>
      _bars != null &&
      (_justDroppedChoice ??
          isUsualLevel(usual: state.checkpointLevel, gaugeBars: _bars));

  /// The odometer as it will be saved: a pre-filled reading left as it was
  /// means "not read".
  int? get _odometerToSave {
    final typed = parseWhole(_odometer.text);
    if (_reading) return typed;
    if (!_editing && typed == _prefilledOdometer) return null;
    return typed;
  }

  /// With an odometer and a gauge reading, this refuel starts or completes
  /// a measurement.
  bool get _measures =>
      _odometerToSave != null && (_bars != null || _full || _ranOut);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final bike = state.bike!;
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final bars = _bars;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _reading
              ? (_editing ? 'Edit odometer reading' : 'Update odometer')
              : (_editing ? 'Edit refuel' : 'Log refuel'),
        ),
        actions: [
          if (_editing)
            IconButton(
              tooltip: _reading ? 'Delete reading' : 'Delete refuel',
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
                  if (_reading) ...[
                    _odometerCard(state, bike, theme),
                    const SizedBox(height: Space.md),
                  ] else
                    _Section(
                      title: 'How much did you pay?',
                      child: AmountField(
                        controller: _amount,
                        pricePerLitre: parseDecimal(_price.text),
                        pumpLitres: _pump,
                        quickAmounts: _editing
                            ? AmountField.defaultQuickAmounts
                            : state.quickPickAmounts,
                        onChanged: () => setState(_priceFromPump),
                      ),
                    ),
                  const SizedBox(height: Space.md),
                  _Section(
                    title: _reading
                        ? 'Fuel gauge now (if you like)'
                        : 'Fuel gauge before filling',
                    subtitle: _reading
                        ? 'With it, this reading can give your mileage.'
                        : 'Read it with the bike upright.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FuelGaugePicker(
                          gaugeBars: bike.gaugeBars,
                          bars: _bars,
                          full: _full,
                          ranOut: _ranOut,
                          checkpoint: state.checkpointLevel,
                          onChanged: (bars, full, ranOut) => setState(() {
                            if (bars != _bars) _justDroppedChoice = null;
                            _bars = bars;
                            _full = full;
                            _ranOut = ranOut;
                          }),
                        ),
                        _Grow(
                          child: bars == null
                              ? const SizedBox(width: double.infinity)
                              : CheckboxListTile(
                                  key: const ValueKey('just-dropped'),
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: _justDropped(state),
                                  onChanged: (value) => setState(
                                    () => _justDroppedChoice = value ?? false,
                                  ),
                                  title: Text(
                                    'Just dropped to '
                                    '${levelLabel(AnchorLevel.bars(bars)).toLowerCase()}',
                                  ),
                                  subtitle: const Text(
                                    "Untick if it's been showing for a while.",
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  if (!_reading) ...[_odometerCard(state, bike, theme)],
                  _Grow(
                    child: _measures && !_editing
                        ? Padding(
                            padding: const EdgeInsets.only(top: Space.md),
                            child: _MeasureNote(
                              closes: state.analysis?.openChain != null,
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: Space.md),
                  if (!_reading)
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
                          '${_pump == null ? '' : '${_plain(_pump!)} L · '}'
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
                          // Idea E: the pump's exact litres, when the rider
                          // has them. The price follows from them.
                          NumberField(
                            key: const ValueKey('pump-litres'),
                            controller: _pumpLitres,
                            label: 'Litres from the pump',
                            unit: 'litres',
                            decimal: true,
                            helper:
                                'If you noted it: the pump shows the exact '
                                'litres, which sharpens your mileage.',
                            onChanged: (_) => setState(_priceFromPump),
                            validator: (text) {
                              if ((text ?? '').trim().isEmpty) return null;
                              final value = parseDecimal(text!);
                              return value == null || value <= 0
                                  ? 'Enter the litres the pump showed'
                                  : null;
                            },
                          ),
                          const SizedBox(height: 16),
                          FuelGradeField(
                            value: _grade,
                            onChanged: (grade) =>
                                setState(() => _grade = grade),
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
              label: _editing
                  ? 'Save changes'
                  : _reading
                  ? 'Save reading'
                  : 'Save refuel',
              busy: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }

  /// The litres typed from the pump, if any (above 0).
  double? get _pump {
    final litres = parseDecimal(_pumpLitres.text);
    return litres != null && litres > 0 ? litres : null;
  }

  /// With the pump's litres, the price is what was paid per litre.
  void _priceFromPump() {
    final litres = _pump;
    final amount = parseDecimal(_amount.text);
    if (litres != null && amount != null && amount > 0) {
      _price.text = (amount / litres).toStringAsFixed(2);
    }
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

  /// Before the first measurement (or after a service), a refuel without
  /// the odometer and gauge can't start one: say so once, plainly (owner,
  /// v4.1.4: "even for my first entry it saved without odometer").
  /// True to save anyway.
  Future<bool> _saveWithoutStarting() async {
    final missing = [
      if (_odometerToSave == null) 'the odometer',
      if (!(_bars != null || _full || _ranOut)) 'the gauge',
    ].join(' and ');
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add the odometer and gauge?'),
        content: Text(
          'Your mileage is measured from one refuel with the odometer and '
          'gauge to the next one. This refuel is missing $missing, so it '
          "can't start a measurement.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save without'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Add them'),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Widget _odometerCard(AppState state, Bike bike, ThemeData theme) =>
      SurfaceCard(
        padding: const EdgeInsets.all(16),
        child: NumberField(
          controller: _odometer,
          focusNode: _odometerFocus,
          label: 'Odometer',
          unit: 'km',
          // Owner, v4.1.4: say why it matters, plainly.
          helper: _reading
              ? (_prefilledOdometer == null || _editing
                    ? 'What it shows now.'
                    : 'What it shows now. Last time: '
                          '${groupedInt(_prefilledOdometer!)} km.')
              : _editing
              ? 'Add it whenever you can.'
              : _prefilledOdometer == null
              ? 'Your mileage needs the odometer now and at a '
                    'later refuel.'
              : 'Shows your last reading: change it to '
                    "today's. Your mileage needs it.",
          onChanged: (_) => setState(() {}),
          style: figureStyle(
            24,
            weight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
          validator: (text) {
            if (text == null || text.trim().isEmpty) {
              return _reading ? 'Enter the odometer' : null;
            }
            final value = parseWhole(text);
            if (value == null || value > bike.odometerMax) {
              return 'Up to ${bike.odometerDigits} digits';
            }
            return null;
          },
        ),
      );

  Future<void> _save() async {
    if (!_reading && (parseDecimal(_price.text) ?? 0) <= 0) {
      _snack(
        'Enter the petrol price per litre (under "Price, fuel type and date").',
      );
      return;
    }
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    if (!_editing &&
        !_reading &&
        !_measures &&
        state.analysis?.openChain == null &&
        !await _saveWithoutStarting()) {
      _odometerFocus.requestFocus();
      return;
    }
    if (!mounted) return;

    final RefuelEntry entry;
    try {
      entry = RefuelEntry(
        id: widget.editing?.id ?? 'new',
        date: _date,
        odometer: _odometerToSave,
        // A reading puts in no petrol: ₹0, and any price (it buys nothing).
        amount: _reading ? 0 : parseDecimal(_amount.text)!,
        pricePerLitre: _reading
            ? (widget.editing?.pricePerLitre ?? state.lastPricePerLitre ?? 1)
            : parseDecimal(_price.text)!,
        pumpLitres: _reading ? null : _pump,
        gaugeBars: _full || _ranOut ? null : _bars,
        isFull: _full,
        ranOut: _ranOut,
        justDropped: _justDropped(state),
        grade: _reading ? null : _grade,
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
      tell(
        _reading ? 'Reading updated' : 'Refuel updated',
        Icons.check_circle_rounded,
      );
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
        tell('Saved. Measuring starts here!', Icons.flag_rounded);
      case RefuelSaved():
        navigator.pop();
        tell(
          _reading ? 'Odometer updated' : 'Refuel saved',
          Icons.check_circle_rounded,
        );
    }
  }

  Future<void> _delete() async {
    final go = await confirm(
      context,
      title: _reading ? 'Delete this reading?' : 'Delete this refuel?',
      message: _reading
          ? 'It comes out of the measurement it was part of.'
          : 'Its fuel comes out of the measurement it was part of.',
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

/// What saving this refuel does: it starts or completes a measurement.
class _MeasureNote extends StatelessWidget {
  const _MeasureNote({required this.closes});

  /// A measurement is running, so this refuel completes it.
  final bool closes;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final text = closes
        ? 'This completes your measurement: your mileage comes next.'
        : 'Your mileage measurement starts here.';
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
