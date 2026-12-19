import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'form_fields.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Log a service, or edit one when [editing] is set. A service ends the open
/// measurement without a result and starts a new estimate period. Bike care
/// done at the service can be ticked off in the same step.
class ServiceFormScreen extends StatefulWidget {
  const ServiceFormScreen({super.key, this.editing});

  final ServiceEvent? editing;

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  final _form = GlobalKey<FormState>();
  final _odometer = TextEditingController();
  final _note = TextEditingController();
  final _done = <CareItem>{};
  late DateTime _date;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    final service = widget.editing;
    _date = service?.date ?? DateTime.now();
    _odometer.text = service?.odometer.toString() ?? '';
    _note.text = service?.note ?? '';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    if (widget.editing == null && _odometer.text.isEmpty) {
      _odometer.text = AppScope.read(context).lastOdometer?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _odometer.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final bike = state.bike!;
    final editing = widget.editing != null;
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit service' : 'Log service'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Delete service',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
            ),
        ],
      ),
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
            if (!editing && state.analysis?.openChain != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: AttentionRow(
                  icon: Icons.info_outline_rounded,
                  title: 'This stops your current measurement',
                  subtitle:
                      'Without a result. Results from before and after a '
                      'service are kept apart.',
                ),
              ),
            NumberField(
              controller: _odometer,
              label: 'Odometer at the service',
              unit: 'km',
              validator: (text) {
                final value = parseWhole(text ?? '');
                if (value == null) return 'Enter the odometer reading';
                if (value > bike.odometerMax) {
                  return 'Up to ${bike.odometerDigits} digits';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'What was done',
                hintText: 'Oil change, air filter, carburettor tuning…',
              ),
            ),
            const SizedBox(height: 16),
            DateField(
              label: 'Date',
              value: _date,
              text: date(context, _date),
              onTap: _pickDate,
            ),
            if (!editing) ...[
              const SizedBox(height: 20),
              Text(
                'Also done at this service',
                style: theme.textTheme.titleMedium,
              ),
              Text(
                'Ticked items restart their Bike care countdown.',
                style: theme.textTheme.bodySmall?.copyWith(color: brand.muted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in CareItem.values)
                    FilterChip(
                      avatar: Icon(careIcon(item), size: 18),
                      label: Text(careTitle(item)),
                      selected: _done.contains(item),
                      onSelected: (on) => setState(
                        () => on ? _done.add(item) : _done.remove(item),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 28),
            BrandButton(
              icon: Icons.check_rounded,
              label: editing ? 'Save changes' : 'Save service',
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
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    final odometer = parseWhole(_odometer.text)!;
    final service = ServiceEvent(
      id: widget.editing?.id ?? 'new',
      date: _date,
      odometer: odometer,
      note: _note.text.trim(),
    );
    if (widget.editing != null) {
      await state.updateEntry(service);
    } else {
      await state.addService(service);
      for (final item in _done) {
        await state.saveCare(
          CareRecord(
            id: 'new',
            item: item,
            date: _date,
            odometer: odometer,
            note: 'At the service',
          ),
        );
      }
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final go = await confirm(
      context,
      title: 'Delete this service?',
      message:
          'Your measurements are worked out again as if it never happened.',
      action: 'Delete',
    );
    if (!go || !mounted) return;
    await AppScope.read(context).deleteEntry(widget.editing!.id);
    if (mounted) Navigator.pop(context);
  }
}
