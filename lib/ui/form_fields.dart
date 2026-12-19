import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

double? parseDecimal(String text) => double.tryParse(text.trim());

/// "Fuel type" chips. Null means "Not sure", which leaves the refuel out of
/// fuel comparisons rather than guessing.
class FuelGradeField extends StatelessWidget {
  const FuelGradeField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final FuelGrade? value;
  final ValueChanged<FuelGrade?> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Fuel type', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final grade in FuelGrade.values)
            ChoiceChip(
              label: Text(gradeLabel(grade)),
              selected: value == grade,
              onSelected: (_) => onChanged(grade),
            ),
          ChoiceChip(
            label: const Text('Not sure'),
            selected: value == null,
            onSelected: (_) => onChanged(null),
          ),
        ],
      ),
    ],
  );
}

int? parseWhole(String text) => int.tryParse(text.trim());

/// A labelled number field. Every number in the app goes through one of
/// these, so nothing is ever entered without a label and a unit.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    this.unit,
    this.prefix,
    this.helper,
    this.decimal = false,
    this.validator,
    this.focusNode,
    this.onChanged,
    this.style,
  });

  final TextEditingController controller;
  final String label;
  final String? unit;
  final String? prefix;
  final String? helper;
  final bool decimal;
  final FormFieldValidator<String>? validator;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    focusNode: focusNode,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.]' : r'[0-9]')),
    ],
    style: style,
    decoration: InputDecoration(
      labelText: label,
      suffixText: unit,
      prefixText: prefix,
      helperText: helper,
      helperMaxLines: 3,
    ),
    validator: validator,
    onChanged: onChanged,
  );
}

/// Amount paid: a large field, with the rider's usual amounts as chips
/// that fill it in (₹100/200/300/500 until there is a history).
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.pricePerLitre,
    required this.onChanged,
    this.quickAmounts = defaultQuickAmounts,
    this.focusNode,
    this.pumpLitres,
  });

  static const defaultQuickAmounts = [100, 200, 300, 500];

  final TextEditingController controller;
  final double? pricePerLitre;

  /// The litres the pump showed, when typed: shown instead of the estimate.
  final double? pumpLitres;
  final VoidCallback onChanged;
  final List<int> quickAmounts;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final amount = parseDecimal(controller.text);
    final price = pricePerLitre;
    final pump = pumpLitres;
    final litres = pump != null
        ? '${pump.toStringAsFixed(2)} L, from the pump'
        : amount != null && price != null && price > 0
        ? '≈ ${(amount / price).toStringAsFixed(2)} L at ${rupees(price)}/L'
        : 'Tap an amount or type any amount.';
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NumberField(
          controller: controller,
          focusNode: focusNode,
          label: 'Amount paid',
          prefix: '₹ ',
          decimal: true,
          helper: litres,
          style: figureStyle(
            34,
            weight: FontWeight.w700,
            color: scheme.onSurface,
            height: 1.15,
          ),
          onChanged: (_) => onChanged(),
          validator: (text) {
            final value = parseDecimal(text ?? '');
            if (value == null || value <= 0) return 'Enter the amount paid';
            return null;
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (i, value) in quickAmounts.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _AmountChip(
                  label: '₹$value',
                  selected: amount == value,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    controller.text = '$value';
                    controller.selection = TextSelection.collapsed(
                      offset: controller.text.length,
                    );
                    onChanged();
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Palette.lime : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: selected ? Palette.onLime : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The price field, shared by the refuel forms.
class PriceField extends StatelessWidget {
  const PriceField({super.key, required this.controller, this.onChanged});

  final TextEditingController controller;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => NumberField(
    controller: controller,
    label: 'Petrol price',
    prefix: '₹ ',
    unit: 'per litre',
    decimal: true,
    helper: 'Remembers the last price you entered.',
    onChanged: (_) => onChanged?.call(),
    validator: (text) {
      final value = parseDecimal(text ?? '');
      if (value == null || value <= 0) return 'Enter the price per litre';
      return null;
    },
  );
}

/// A row for picking a date, labelled like a field.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.text,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.calendar_today_rounded),
      ),
      child: Text(text),
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
