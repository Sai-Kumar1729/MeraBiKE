import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'form_fields.dart';
import 'format.dart';
import 'refuel_form_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Below Home's main card (owner, v4.1.4: "fill the empty space with
/// things for the rider"): this month's spend, the petrol price, the
/// odometer with "Update", and the range left while measuring (else the
/// last refuel). Four facts, each in one place only.
class HomeTiles extends StatelessWidget {
  const HomeTiles({super.key, required this.onOpenInsights, this.odometerKey});

  final VoidCallback onOpenInsights;

  /// For the pointer at the odometer tile.
  final Key? odometerKey;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final analysis = state.analysis!;
    final today = state.today;
    final monthFills = state.log.fills
        .where((r) => r.date.year == today.year && r.date.month == today.month)
        .length;
    final kmLeft = analysis.openChain == null
        ? null
        : estimateKmLeft(analysis, state.bike!);
    final reading = lastOdometerEntry(state.log);
    final last = state.lastRefuel;

    final spend = _Tile(
      key: const Key('tile-spend'),
      icon: Icons.account_balance_wallet_outlined,
      label: 'This month',
      value: rupeesWhole(state.spendThisMonth),
      detail: switch (monthFills) {
        0 => 'No refuels yet',
        1 => '1 refuel',
        _ => '$monthFills refuels',
      },
      onTap: onOpenInsights,
    );
    final price = _PriceTile(state: state);
    final odometer = _Tile(
      key: const Key('tile-odometer'),
      icon: Icons.speed_rounded,
      label: 'Odometer',
      value: reading == null ? 'Not yet' : '${groupedInt(reading.$1)} km',
      detail: reading == null
          ? 'Tap to add it'
          : 'Read ${daysAgo(context, reading.$2, today)} · Update',
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const RefuelFormScreen(reading: true),
        ),
      ),
    );
    final fourth = kmLeft != null
        ? _Tile(
            key: const Key('tile-range'),
            icon: Icons.route_rounded,
            label: 'Range left',
            value: 'about ${(kmLeft.kmLeft / 10).round() * 10} km',
            detail: 'A rough guide, as of your last odometer reading',
          )
        : _Tile(
            key: const Key('tile-last'),
            icon: Icons.local_gas_station_outlined,
            label: 'Last refuel',
            value: last == null ? 'None yet' : rupees(last.amount),
            detail: last == null
                ? 'Log one with the button below'
                : daysAgo(context, last.date, today),
          );

    Widget row(Widget a, Widget b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: Space.sm),
          Expanded(child: b),
        ],
      ),
    );
    return Column(
      children: [
        row(spend, price),
        const SizedBox(height: Space.sm),
        row(KeyedSubtree(key: odometerKey, child: odometer), fourth),
      ],
    );
  }
}

/// The latest odometer reading in [log] and its date, if any.
(int, DateTime)? lastOdometerEntry(List<LogEntry> log) {
  for (final entry in log.reversed) {
    final reading = entry.odometer;
    if (reading != null) return (reading, entry.date);
  }
  return null;
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: brand.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: brand.muted,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right_rounded, size: 18, color: brand.muted),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: figureStyle(
                26,
                weight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(color: brand.muted),
          ),
        ],
      ),
    );
  }
}

/// The petrol price: the rider's own last price, else their city's listed
/// price "as of" its day, with a tap to enter their own (owner, v4.1.4).
class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final own = state.lastPricePerLitre;
    final city = state.cityPrice;
    final value = own ?? city?.petrol;
    return _Tile(
      key: const Key('tile-price'),
      icon: Icons.local_offer_outlined,
      label: 'Petrol',
      value: value == null ? 'Add yours' : '${rupees(value)}/L',
      detail: own != null
          ? 'Your price · tap to change'
          : city != null
          ? '${city.city}, ${dayMonth(state.prices.asOf)} · tap for yours'
          : 'Tap to add the price you pay',
      onTap: () => _editPrice(context, value),
    );
  }

  Future<void> _editPrice(BuildContext context, double? current) async {
    final price = await showDialog<double>(
      context: context,
      builder: (_) => PriceDialog(current: current),
    );
    if (price != null) await state.savePrice(price);
  }
}

/// "Your petrol price": one labelled field. It owns its controller, so the
/// field outlives the dialog's closing animation.
class PriceDialog extends StatefulWidget {
  const PriceDialog({super.key, this.current});

  final double? current;

  @override
  State<PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<PriceDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: switch (widget.current) {
      null => '',
      final p when p == p.roundToDouble() => '${p.round()}',
      final p => '$p',
    },
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your petrol price'),
    content: Form(
      key: _form,
      child: NumberField(
        controller: _controller,
        label: 'Price per litre',
        prefix: '₹',
        decimal: true,
        helper: 'What your pump charges today.',
        validator: (text) {
          final value = double.tryParse((text ?? '').trim());
          return value == null || value < 50 || value > 200
              ? 'Enter a price between ₹50 and ₹200'
              : null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(context, double.parse(_controller.text.trim()));
        },
        child: const Text('Save'),
      ),
    ],
  );
}
