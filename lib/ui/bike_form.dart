import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'bike_art.dart';
import 'bike_picker_screen.dart';
import 'components.dart';
import 'form_fields.dart';
import 'theme/tokens.dart';

/// "Which bike, how many bars, when do you refuel": three answers a rider
/// knows without thinking. Used at first run and in Settings.
class BikeForm extends StatefulWidget {
  const BikeForm({
    super.key,
    required this.submitLabel,
    required this.onSubmit,
  });

  final String submitLabel;
  final Future<void> Function(Bike bike, AnchorLevel checkpoint) onSubmit;

  @override
  State<BikeForm> createState() => _BikeFormState();
}

/// A wide km/L range for bikes not in the catalog: only clear logging
/// mistakes get flagged.
const _otherBikeKmplMin = 25.0;
const _otherBikeKmplMax = 90.0;
const _other = unlistedBike;

class _BikeFormState extends State<BikeForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _tank = TextEditingController();
  String? _choice;
  int _bars = 5;
  AnchorLevel _level = const AnchorLevel.bars(1);

  /// An unlisted bike's engine size (v4.1.5): it picks the picture.
  EngineSize _engine = EngineSize.below150;
  bool _saving = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = AppScope.read(context);
    final bike = state.bike;
    if (bike == null) return;
    _choice = state.bikeModel?.model ?? _other;
    if (_choice == _other) {
      _name.text = bike.model;
      _engine = state.engineSize;
    }
    _bars = bike.gaugeBars;
    _tank.text = _plain(bike.tankLitres);
    _level = state.checkpointLevel;
  }

  @override
  void dispose() {
    _name.dispose();
    _tank.dispose();
    super.dispose();
  }

  void _pick(String? choice, List<BikeModel> catalog) => setState(() {
    _choice = choice;
    final model = catalog.where((m) => m.model == choice).firstOrNull;
    if (model != null) {
      _bars = model.gaugeBars;
      _tank.text = _plain(model.tankLitres);
    }
    if (_level.kind == AnchorKind.prefill && _level.bars! >= _bars) {
      _level = const AnchorLevel.bars(1);
    }
  });

  Future<void> _choose(List<BikeModel> catalog) async {
    final choice = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => BikePickerScreen(catalog: catalog, selected: _choice),
      ),
    );
    if (choice != null && mounted) _pick(choice, catalog);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    Widget question(String text, [String? hint]) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.titleMedium),
          if (hint != null) Text(hint, style: theme.textTheme.bodySmall),
        ],
      ),
    );

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          question('Which bike do you ride?'),
          // A full-screen picker: the list is too long for a menu.
          FormField<String>(
            validator: (_) => _choice == null ? 'Pick your bike' : null,
            builder: (field) => InkWell(
              key: const Key('bike-model'),
              borderRadius: BorderRadius.circular(Radii.input),
              onTap: () async {
                await _choose(state.catalog);
                field.didChange(_choice);
              },
              child: InputDecorator(
                isEmpty: _choice == null,
                decoration: InputDecoration(
                  labelText: 'Bike model',
                  errorText: field.errorText,
                  suffixIcon: const Icon(Icons.expand_more),
                ),
                child: Text(
                  _choice == _other ? "My bike isn't listed" : _choice ?? '',
                ),
              ),
            ),
          ),
          if (_choice != null) ...[
            const SizedBox(height: 14),
            Center(
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.state),
                child: BikeBadge(
                  key: ValueKey((_choice, _engine)),
                  size:
                      state.catalog
                          .where((m) => m.model == _choice)
                          .firstOrNull
                          ?.engineSize ??
                      _engine,
                  width: 220,
                ),
              ),
            ),
          ],
          if (_choice == _other) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Bike name',
                hintText: 'For example, Royal Enfield Hunter 350',
              ),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Type your bike\'s name'
                  : null,
            ),
            question('Engine size'),
            Wrap(
              spacing: 8,
              children: [
                for (final (size, label) in const [
                  (EngineSize.below150, 'Below 150 cc'),
                  (EngineSize.from150, '150 cc or more'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _engine == size,
                    onSelected: (_) => setState(() => _engine = size),
                  ),
              ],
            ),
          ],
          question('How many bars does your fuel gauge show when full?'),
          Wrap(
            spacing: 8,
            children: [
              for (var bars = 3; bars <= 8; bars++)
                ChoiceChip(
                  label: Text('$bars'),
                  selected: _bars == bars,
                  onSelected: (_) => setState(() => _bars = bars),
                ),
            ],
          ),
          question(
            'When do you usually refuel?',
            'Pick what you already do. Any other time works too.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final level in [
                // Riding until the last bar goes (owner, Dec 2026).
                const AnchorLevel.bars(0),
                const AnchorLevel.bars(1),
                if (_bars >= 4) const AnchorLevel.bars(2),
                const AnchorLevel.full(),
              ])
                ChoiceChip(
                  label: Text(switch (level.kind) {
                    AnchorKind.full => 'I fill the tank full',
                    AnchorKind.prefill when level.bars == 0 =>
                      'When the last bar goes',
                    AnchorKind.prefill =>
                      'When it drops to ${level.bars} bar'
                          '${level.bars == 1 ? '' : 's'}',
                  }),
                  selected: _level == level,
                  onSelected: (_) => setState(() => _level = level),
                ),
            ],
          ),
          // Listed bikes come with their tank size: a new rider isn't asked.
          // It can be corrected later in Settings.
          if (_choice == _other || state.bike != null) ...[
            question('Tank size'),
            NumberField(
              controller: _tank,
              label: 'Tank capacity',
              unit: 'litres',
              decimal: true,
              helper:
                  'From your owner\'s manual. It keeps your mileage '
                  'accurate.',
              validator: (text) => (parseDecimal(text ?? '') ?? 0) > 0
                  ? null
                  : 'Enter the tank size',
            ),
          ],
          const SizedBox(height: 28),
          BrandButton(
            label: widget.submitLabel,
            busy: _saving,
            onPressed: () => _submit(state),
          ),
        ],
      ),
    );
  }

  Future<void> _submit(AppState state) async {
    if (!_form.currentState!.validate()) return;
    final previous = state.bike;
    final tank = parseDecimal(_tank.text)!;
    final model = state.catalog.where((m) => m.model == _choice).firstOrNull;
    final u =
        previous?.prefillUncertaintyLitres ??
        Bike.defaultPrefillUncertaintyLitres;
    final digits = previous?.odometerDigits ?? Bike.defaultOdometerDigits;
    final bike = model != null
        ? model.toBike(
            tankLitres: tank,
            gaugeBars: _bars,
            prefillUncertaintyLitres: u,
            odometerDigits: digits,
          )
        : Bike(
            model: _name.text.trim(),
            tankLitres: tank,
            gaugeBars: _bars,
            expectedKmplMin: _otherBikeKmplMin,
            expectedKmplMax: _otherBikeKmplMax,
            prefillUncertaintyLitres: u,
            odometerDigits: digits,
          );
    setState(() => _saving = true);
    // Listed bikes take their engine size from the list.
    await state.saveEngineSize(model == null ? _engine : null);
    await widget.onSubmit(bike, _level);
    if (mounted) setState(() => _saving = false);
  }
}

String _plain(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toString();
