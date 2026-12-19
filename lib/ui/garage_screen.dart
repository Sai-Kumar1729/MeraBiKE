import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'bike_art.dart';
import 'care_screen.dart';
import 'components.dart';
import 'form_fields.dart';
import 'format.dart';
import 'instruments.dart';
import 'service_form_screen.dart';
import 'settings_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// The bike's home: who it is, what it needs, its papers, and what the
/// rider has achieved with it.
class GarageScreen extends StatelessWidget {
  const GarageScreen({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    final papers = state.reminders;
    final care = state.careStatusList;
    final earned = state.milestoneList;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Space.screen,
        Space.md,
        Space.screen,
        Space.huge,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Garage', style: theme.textTheme.headlineSmall),
            ),
            IconButton.filledTonal(
              tooltip: 'Settings',
              onPressed: onOpenSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        Entrance(child: _BikeCard(state: state)),
        SectionHeader(
          'Bike care',
          action: 'Log a service',
          onAction: () => open(const ServiceFormScreen()),
        ),
        if (care.isEmpty)
          const SurfaceCard(child: Text('All care reminders are switched off.'))
        else
          SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final (i, status) in care.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 68,
                      color: Brand.of(context).hairline,
                    ),
                  _CareRow(
                    status: status,
                    onTap: () => open(CareScreen(item: status.item)),
                  ),
                ],
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            'Intervals are common starting points, not your manual. Tap an '
            'item to log it or change its interval.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Brand.of(context).muted,
            ),
          ),
        ),
        SectionHeader(
          'Papers and service',
          action: 'Edit',
          onAction: () => open(const RemindersScreen()),
        ),
        _Papers(
          state: state,
          papers: papers,
          onEdit: () => open(const RemindersScreen()),
        ),
        const SectionHeader('Your record'),
        _Lifetime(state: state),
        SectionHeader('Milestones', action: null),
        _Milestones(milestones: earned),
      ],
    );
  }
}

class _BikeCard extends StatelessWidget {
  const _BikeCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final bike = state.bike!;
    final odometer = state.currentOdometer;
    final since = state.bikeOwnedSince;
    final plate = state.bikeRegistration;
    return ClusterPanel(
      glow: const Alignment(0.6, -0.2),
      padding: const EdgeInsets.fromLTRB(22, 18, 14, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('My bike', color: Palette.lime),
                    const SizedBox(height: 4),
                    Text(
                      state.bikeName,
                      style: figureStyle(
                        30,
                        weight: FontWeight.w700,
                        color: Palette.clusterText,
                        height: 1.05,
                      ),
                    ),
                    if (state.bikeNickname != null)
                      Text(
                        bike.model,
                        style: const TextStyle(
                          color: Palette.clusterMuted,
                          fontSize: 14,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit bike details',
                color: Palette.clusterText,
                onPressed: () => _editDetails(context),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (plate != null) _Plate(text: plate),
              if (since != null)
                _Tag(
                  icon: Icons.cake_outlined,
                  text: 'Yours since ${monthLabel(since.year, since.month)}',
                ),
            ],
          ),
          Center(
            child: BikeArt(
              width: 250,
              look: state.bikeLook,
              paint: Color(state.bikeColour),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _BikeStat(
                  value: odometer == null ? '–' : groupedInt(odometer),
                  label: 'km on the odometer',
                ),
              ),
              // The mileage itself lives on Home (owner, Dec 2026: no
              // repeats).
              Expanded(
                child: _BikeStat(
                  value: '${_plain(bike.tankLitres)} L',
                  label: '${bike.gaugeBars}-bar gauge',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editDetails(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _DetailsSheet(),
  );
}

class _Plate extends StatelessWidget {
  const _Plate({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Palette.clusterText,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Palette.clusterMuted, width: 1.5),
    ),
    child: Text(
      text,
      style: figureStyle(
        14,
        weight: FontWeight.w700,
        color: Palette.lightText,
        letterSpacing: 1.2,
      ),
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Palette.clusterTrack,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Palette.clusterMuted),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(color: Palette.clusterText, fontSize: 12.5),
        ),
      ],
    ),
  );
}

class _BikeStat extends StatelessWidget {
  const _BikeStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          value,
          style: figureStyle(
            24,
            weight: FontWeight.w700,
            color: Palette.clusterText,
          ),
        ),
      ),
      Text(
        label,
        style: const TextStyle(color: Palette.clusterMuted, fontSize: 12),
      ),
    ],
  );
}

/// Nickname, registration and since when: the bike's own details.
class _DetailsSheet extends StatefulWidget {
  const _DetailsSheet();

  @override
  State<_DetailsSheet> createState() => _DetailsSheetState();
}

class _DetailsSheetState extends State<_DetailsSheet> {
  final _nickname = TextEditingController();
  final _plate = TextEditingController();
  DateTime? _since;

  /// The colour picked for the picture; null is the model's usual one.
  int? _paint;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = AppScope.read(context);
    _nickname.text = state.bikeNickname ?? '';
    _plate.text = state.bikeRegistration ?? '';
    _since = state.bikeOwnedSince;
    _paint = state.bikePaint;
  }

  @override
  void dispose() {
    _nickname.dispose();
    _plate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final since = _since;
    final state = AppScope.of(context);
    final look = state.bikeLook;
    final paintName = _paint == null
        ? 'Its usual colour'
        : bikePaints
                  .where((p) => p.$2.toARGB32() == _paint)
                  .map((p) => p.$1)
                  .firstOrNull ??
              'Your colour';
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.screen,
        0,
        Space.screen,
        Space.screen + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Bike details', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Only for you: none of this leaves the phone unless you sign in.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Brand.of(context).muted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nickname,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nickname',
              hintText: 'Optional',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _plate,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Registration number',
              hintText: 'Optional, e.g. TS09 AB 1234',
            ),
          ),
          const SizedBox(height: 12),
          DateField(
            label: 'Yours since',
            value: since ?? DateTime.now(),
            text: since == null ? 'Not set' : date(context, since),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: since ?? now,
                firstDate: DateTime(1980),
                lastDate: now,
              );
              if (picked != null) setState(() => _since = picked);
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              BikeBadge(
                look: look,
                paint: Color(_paint ?? look.paint),
                width: 96,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Colour',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      paintName,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: Brand.of(context).muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Swatch(
                colour: Color(look.paint),
                name: 'Its usual colour',
                usual: true,
                selected: _paint == null,
                onTap: () => setState(() => _paint = null),
              ),
              for (final (name, colour) in bikePaints)
                _Swatch(
                  colour: colour,
                  name: name,
                  selected: _paint == colour.toARGB32(),
                  onTap: () => setState(() => _paint = colour.toARGB32()),
                ),
            ],
          ),
          const SizedBox(height: 20),
          BrandButton(
            label: 'Save',
            onPressed: () async {
              final navigator = Navigator.of(context);
              await AppScope.read(context).saveBikeDetails(
                nickname: _nickname.text,
                registration: _plate.text,
                ownedSince: _since,
                paint: _paint,
              );
              navigator.pop();
            },
          ),
        ],
      ),
    );
  }
}

/// One colour to tap for the bike's picture.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.colour,
    required this.name,
    required this.selected,
    required this.onTap,
    this.usual = false,
  });

  final Color colour;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// The model's own colour: marked so it reads as "as it comes".
  final bool usual;

  @override
  Widget build(BuildContext context) {
    final ink = ThemeData.estimateBrightnessForColor(colour) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Tooltip(
      message: name,
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colour,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Brand.of(context).muted.withValues(alpha: 0.35),
                width: selected ? 3 : 1,
              ),
            ),
            child: selected
                ? Icon(Icons.check, size: 20, color: ink)
                : usual
                ? Icon(Icons.auto_awesome, size: 16, color: ink)
                : null,
          ),
        ),
      ),
    );
  }
}

class _CareRow extends StatelessWidget {
  const _CareRow({required this.status, required this.onTap});

  final CareStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final (tone, pill) = switch (status.state) {
      _ when status.needsFirstRecord => (Tone.neutral, 'Log it'),
      DueState.overdue => (Tone.attention, 'Overdue'),
      DueState.dueSoon => (Tone.caution, 'Due soon'),
      DueState.ok => (Tone.positive, 'OK'),
    };
    final (tint, ink) = toneColors(context, tone);
    final used = status.used;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(careIcon(status.item), color: ink, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          careTitle(status.item),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      StatusPill(pill, tone: tone),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    status.needsFirstRecord
                        ? intervalText(status.interval)
                        : careDetail(status),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: brand.muted,
                    ),
                  ),
                  if (used != null) ...[
                    const SizedBox(height: 8),
                    ThinProgress(
                      value: used,
                      height: 4,
                      color: switch (tone) {
                        Tone.attention => brand.attention,
                        Tone.caution => brand.caution,
                        _ => brand.accent,
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Papers extends StatelessWidget {
  const _Papers({
    required this.state,
    required this.papers,
    required this.onEdit,
  });

  final AppState state;
  final List<ReminderStatus> papers;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final byKind = {for (final p in papers) p.kind: p};
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    Widget row(ReminderKind kind, IconData icon) {
      final status = byKind[kind];
      final (tone, pill) = switch (status?.state) {
        null => (Tone.neutral, 'Not set'),
        _ when status!.needsLastService => (Tone.neutral, 'Log a service'),
        DueState.overdue => (Tone.attention, 'Overdue'),
        DueState.dueSoon => (Tone.caution, 'Due soon'),
        DueState.ok => (Tone.positive, 'OK'),
      };
      return ListTile(
        leading: Icon(icon, color: brand.accent),
        title: Text(reminderTitle(kind)),
        subtitle: status == null || status.needsLastService
            ? null
            : Text(
                reminderDetail(context, status),
                style: theme.textTheme.bodySmall?.copyWith(color: brand.muted),
              ),
        trailing: StatusPill(pill, tone: tone),
        onTap: onEdit,
      );
    }

    return SurfaceCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          row(ReminderKind.service, Icons.build_outlined),
          row(ReminderKind.insurance, Icons.shield_outlined),
          row(ReminderKind.puc, Icons.eco_outlined),
        ],
      ),
    );
  }
}

class _Lifetime extends StatelessWidget {
  const _Lifetime({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final refuels = state.log.whereType<RefuelEntry>().toList();
    final spend = refuels.fold(0.0, (s, r) => s + r.amount);
    final fuel = refuels.fold(0.0, (s, r) => s + r.litres);
    final first = refuels.isEmpty
        ? null
        : refuels.map((r) => r.date).reduce((a, b) => a.isBefore(b) ? a : b);
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'Spent on fuel',
            value: rupeesWhole(spend),
            caption: first == null
                ? 'Nothing logged yet'
                : 'Since ${date(context, first)}',
          ),
        ),
        const SizedBox(width: Space.md),
        Expanded(
          child: StatTile(
            label: 'Fuel logged',
            value: '${fuel.toStringAsFixed(1)} L',
            caption: refuels.length == 1
                ? '1 refuel'
                : '${refuels.length} refuels',
          ),
        ),
      ],
    );
  }
}

class _Milestones extends StatelessWidget {
  const _Milestones({required this.milestones});

  final List<Milestone> milestones;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = Space.sm;
      final width = (constraints.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final m in milestones)
            SizedBox(
              width: width,
              child: _Badge(milestone: m),
            ),
        ],
      );
    },
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.milestone});

  final Milestone milestone;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    final done = milestone.achieved;
    return Semantics(
      label:
          '${milestoneTitle(milestone.kind)}: '
          '${done ? 'earned' : '${(milestone.progress * 100).round()}% of the way'}',
      excludeSemantics: true,
      child: Tooltip(
        message: milestoneDetail(milestone.kind),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          decoration: BoxDecoration(
            color: done ? brand.limeTint : brand.card,
            borderRadius: BorderRadius.circular(Radii.card - 4),
            border: Border.all(
              color: done
                  ? brand.accent.withValues(alpha: 0.3)
                  : brand.hairline,
            ),
          ),
          child: Column(
            children: [
              Icon(
                milestoneIcon(milestone.kind),
                size: 28,
                color: done
                    ? brand.onLimeTint
                    : brand.muted.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 8),
              Text(
                milestoneTitle(milestone.kind),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: done ? brand.onLimeTint : brand.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              if (done)
                Text(
                  date(context, milestone.achievedOn!),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: brand.onLimeTint.withValues(alpha: 0.8),
                  ),
                )
              else
                ThinProgress(value: milestone.progress, height: 4),
            ],
          ),
        ),
      ),
    );
  }
}

String _plain(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toString();
