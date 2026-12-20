import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'charts.dart';
import 'components.dart';
import 'feed_strip.dart';
import 'format.dart';
import 'missed_refuel_screen.dart';
import 'refuel_form_screen.dart';
import 'service_form_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// One block in the history: a measurement, refuels before the first
/// checkpoint, or a service.
sealed class _Block {}

class _MeasurementBlock extends _Block {
  _MeasurementBlock(this.chain);
  final Chain chain;
}

class _LooseBlock extends _Block {
  final List<RefuelEntry> refuels = [];
}

class _ServiceBlock extends _Block {
  _ServiceBlock(this.service);
  final ServiceEvent service;
}

/// Groups the log in order. Each refuel appears once: a checkpoint that
/// completes one measurement is shown as the start of the next.
List<_Block> _blocks(List<LogEntry> log, LogAnalysis analysis) {
  final measurementOf = <String, Chain>{};
  for (final chain in analysis.chains) {
    for (final refuel in chain.refuels) {
      if (refuel != chain.end) measurementOf[refuel.id] = chain;
    }
  }
  final blocks = <_Block>[];
  for (final entry in log) {
    switch (entry) {
      case final ServiceEvent service:
        blocks.add(_ServiceBlock(service));
      case final RefuelEntry refuel:
        final chain = measurementOf[refuel.id];
        if (chain == null) {
          final last = blocks.lastOrNull;
          final group = last is _LooseBlock ? last : _LooseBlock();
          if (group != last) blocks.add(group);
          group.refuels.add(refuel);
        } else if (chain.start == refuel) {
          blocks.add(_MeasurementBlock(chain));
        }
    }
  }
  return blocks;
}

/// History (owner, v4.1.4): the actions on top, a little show with the
/// latest fill, the log in its own scrolling box (so it can't swallow the
/// page), and the recent refuels as a chart.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.onLogRefuel});

  final VoidCallback onLogRefuel;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final analysis = state.analysis!;
    final blocks = _blocks(state.log, analysis).reversed.toList();
    final theme = Theme.of(context);
    final muted = Brand.of(context).muted;
    final recent = state.log.fills.toList().reversed.take(8).toList().reversed;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Space.screen,
        Space.md,
        Space.screen,
        120,
      ),
      children: [
        Text('History', style: theme.textTheme.headlineSmall),
        const SizedBox(height: Space.md),
        Row(
          children: [
            Expanded(
              child: BrandButton(
                label: 'Log refuel',
                icon: Icons.local_gas_station_rounded,
                onPressed: onLogRefuel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ServiceFormScreen(),
                  ),
                ),
                icon: const Icon(Icons.build_outlined),
                label: const Text('Log a service'),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.md),
        FeedStrip(latest: state.lastRefuel),
        SectionHeader('Your log'),
        Text(
          'Newest first, grouped by measurement. Tap a refuel to fix it.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 8),
        if (blocks.isEmpty)
          const SurfaceCard(
            child: EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'No refuels yet',
              body:
                  'Every refuel you log appears here, grouped into '
                  'measurements. Tap one to change or delete it.',
            ),
          )
        else
          // The log scrolls inside its own box.
          Container(
            constraints: const BoxConstraints(maxHeight: 460),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            clipBehavior: Clip.antiAlias,
            child: Scrollbar(
              child: SingleChildScrollView(
                key: const Key('history-log'),
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, block) in blocks.indexed)
                      Entrance(
                        delay: Duration(milliseconds: 40 * i.clamp(0, 6)),
                        child: switch (block) {
                          _MeasurementBlock(:final chain) => _MeasurementCard(
                            chain: chain,
                          ),
                          _LooseBlock(:final refuels) => _LooseCard(
                            refuels: refuels,
                          ),
                          _ServiceBlock(:final service) => _ServiceTile(
                            service: service,
                          ),
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (analysis.issues.isNotEmpty) ...[
          const SizedBox(height: Space.md),
          _ChecksCard(issues: analysis.issues),
        ],
        if (recent.length >= 2) ...[
          SectionHeader('Your recent refuels'),
          SurfaceCard(
            child: MonthColumns(
              months: [
                for (final r in recent)
                  ('${r.date.day}/${r.date.month}', r.amount),
              ],
              description: 'Your last ${recent.length} refuels',
              hint: 'Tap one to read it.',
            ),
          ),
        ],
      ],
    );
  }
}

class _MeasurementCard extends StatelessWidget {
  const _MeasurementCard({required this.chain});

  final Chain chain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Brand.of(context).muted;
    final band = chain.band;
    final value = chain.kmpl;
    final shown = chain.refuels.where((r) => r != chain.end).toList().reversed;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: SurfaceCard(
        padding: const EdgeInsets.fromLTRB(18, 14, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatusChip(chain: chain),
                const Spacer(),
                _MeasurementMenu(chain: chain),
              ],
            ),
            if (value != null && band != null)
              // One number at Very good accuracy, the range before that.
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        mileageFigure(value, band, chain.confidence),
                        style: figureStyle(
                          isSingleFigure(chain.confidence) ? 34 : 30,
                          weight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('km/L', style: figureStyle(16, color: muted)),
                  if (isSingleFigure(chain.confidence)) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Range ${bandFigure(band)}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ],
              )
            else
              Text(
                '${chain.litres.toStringAsFixed(1)} L so far',
                style: figureStyle(
                  26,
                  weight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            const SizedBox(height: 2),
            Text(
              [
                chainSpan(context, chain),
                if (band != null)
                  'Accuracy: ${accuracyLabel(chain.confidence)}',
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            if (chain.breakReason case final reason?)
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 12),
                child: Text(
                  breakReasonText(reason),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            if (chain.status == ChainStatus.flagged)
              _UnusualPanel(chain: chain),
            const SizedBox(height: 4),
            for (final refuel in shown) _RefuelTile(refuel: refuel),
          ],
        ),
      ),
    );
  }
}

/// Plain questions for an unusual measurement, by direction.
class _UnusualPanel extends StatelessWidget {
  const _UnusualPanel({required this.chain});

  final Chain chain;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final high = chain.plausibility == Plausibility.aboveRange;
    final brand = Brand.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(0, 10, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: brand.cautionTint,
        borderRadius: BorderRadius.circular(Radii.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline_rounded, color: brand.caution, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  switch ((chain.flagBasis, high)) {
                    (FlagBasis.ownMileage, true) =>
                      'Much higher than your bike usually does.',
                    (FlagBasis.ownMileage, false) =>
                      'Much lower than your bike usually does.',
                    (_, true) =>
                      'Higher than usual for a ${state.bike!.model}.',
                    (_, false) =>
                      'Lower than usual for a ${state.bike!.model}.',
                  },
                  style: TextStyle(
                    color: brand.caution,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (high)
                FilledButton.tonal(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MissedRefuelScreen(chainId: chain.id),
                    ),
                  ),
                  child: const Text('Missed a refuel?'),
                )
              else
                FilledButton.tonal(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Tap a refuel below to fix its amount, or delete it '
                        'if it was logged twice.',
                      ),
                    ),
                  ),
                  child: const Text('Logged a fill twice or a wrong amount?'),
                ),
              OutlinedButton(
                onPressed: () => state.decide(chain, ChainDecisionKind.accept),
                child: const Text('My bike may need attention'),
              ),
              TextButton(
                onPressed: () => state.decide(chain, ChainDecisionKind.discard),
                child: const Text('Ignore it'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MeasurementMenu extends StatelessWidget {
  const _MeasurementMenu({required this.chain});

  final Chain chain;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final hasResult = chain.kmpl != null;
    return PopupMenuButton<String>(
      tooltip: 'More',
      onSelected: (action) => switch (action) {
        'missed' => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => MissedRefuelScreen(chainId: chain.id),
          ),
        ),
        'ignore' => state.decide(chain, ChainDecisionKind.discard),
        'undo' => state.undoDecision(chain),
        _ => null,
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'missed',
          child: Text('Add a refuel I forgot'),
        ),
        if (hasResult && chain.decision != null)
          const PopupMenuItem(value: 'undo', child: Text('Undo my choice')),
        if (hasResult && chain.status == ChainStatus.closed)
          const PopupMenuItem(value: 'ignore', child: Text('Ignore this one')),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.chain});

  final Chain chain;

  @override
  Widget build(BuildContext context) => StatusPill(
    statusLabel(chain),
    tone: switch (chain.status) {
      ChainStatus.open => Tone.neutral,
      ChainStatus.closed => Tone.positive,
      ChainStatus.flagged => Tone.caution,
      ChainStatus.discarded || ChainStatus.broken => Tone.neutral,
    },
    icon: switch (chain.status) {
      ChainStatus.open => Icons.timelapse_rounded,
      ChainStatus.closed => Icons.check_rounded,
      ChainStatus.flagged => Icons.help_outline_rounded,
      ChainStatus.discarded => Icons.visibility_off_outlined,
      ChainStatus.broken => Icons.link_off_rounded,
    },
  );
}

class _RefuelTile extends StatelessWidget {
  const _RefuelTile({required this.refuel});

  final RefuelEntry refuel;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: const EdgeInsets.only(right: 12),
    leading: Icon(
      refuel.isReading
          ? Icons.speed_rounded
          : refuel.isAnchor
          ? Icons.flag_rounded
          : Icons.local_gas_station_outlined,
      color: refuel.isAnchor
          ? Brand.of(context).accent
          : Brand.of(context).muted,
    ),
    title: Text(
      refuel.isReading
          ? 'Odometer reading'
          : '${rupees(refuel.amount)} · ${litres(refuel.litres)}',
    ),
    subtitle: Text(
      [
        date(context, refuel.date),
        ?gaugeReadingLabel(refuel),
        if (refuel.odometer != null) km(refuel.odometer!),
      ].join(' · '),
    ),
    // A visible pencil: riders didn't find that a tap edits (Dec 2026).
    trailing: Icon(
      Icons.edit_outlined,
      size: 20,
      semanticLabel: 'Edit',
      color: Brand.of(context).muted,
    ),
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RefuelFormScreen(editing: refuel),
      ),
    ),
  );
}

class _LooseCard extends StatelessWidget {
  const _LooseCard({required this.refuels});

  final List<RefuelEntry> refuels;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.md),
    child: SurfaceCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Not in a measurement',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'Counted in your spend.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Brand.of(context).muted),
          ),
          for (final refuel in refuels.reversed) _RefuelTile(refuel: refuel),
        ],
      ),
    ),
  );
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.service});

  final ServiceEvent service;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.md),
    child: SurfaceCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Icon(Icons.build_rounded, color: Brand.of(context).accent),
        title: Text('Service at ${km(service.odometer)}'),
        subtitle: Text(
          [
            date(context, service.date),
            if (service.note.isNotEmpty) service.note,
          ].join(' · '),
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ServiceFormScreen(editing: service),
          ),
        ),
      ),
    ),
  );
}

class _ChecksCard extends StatelessWidget {
  const _ChecksCard({required this.issues});

  final List<LogIssue> issues;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      leading: const Icon(Icons.info_outline_rounded),
      title: Text(
        '${issues.length} thing${issues.length == 1 ? '' : 's'} to check',
      ),
      children: [
        for (final issue in issues)
          ListTile(dense: true, title: Text(issue.message)),
      ],
    ),
  );
}
