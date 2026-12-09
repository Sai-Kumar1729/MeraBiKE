import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'format.dart';
import 'instruments.dart';
import 'month_report_screen.dart';
import 'share_card.dart';
import 'sign_in_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// The cluster: where the rider is (just started, measuring, or a result)
/// on one graphite panel, then only what matters today: money, anything
/// due, one small discovery. No warnings on a first open.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onLogRefuel,
    required this.onOpenHistory,
    required this.onOpenGarage,
    required this.onOpenSettings,
  });

  final VoidCallback onLogRefuel;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenGarage;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final analysis = state.analysis!;
    final current = analysis.current;
    final open = analysis.openChain;
    final unusual = analysis.chains.any((c) => c.status == ChainStatus.flagged);
    final due = state.reminders
        .where((r) => r.state != DueState.ok && !r.needsLastService)
        .toList();
    final care = state.careStatusList
        .where((s) => !s.needsFirstRecord && s.state != DueState.ok)
        .toList();
    final kmLeft = open == null ? null : estimateKmLeft(analysis, state.bike!);
    final fresh = state.newMilestones.firstOrNull;
    final report = state.pendingReport;
    final discovery = state.discovery;
    final hasRefuels = state.refuelCount > 0;

    final lines = <Widget>[
      if (fresh != null) _MilestoneLine(milestone: fresh, state: state),
      if (unusual)
        AttentionRow(
          icon: Icons.help_outline_rounded,
          tone: Tone.caution,
          title: 'One measurement looks unusual',
          subtitle: 'Take a quick look; it may be a missed refuel.',
          onTap: onOpenHistory,
        ),
      if (state.syncConflict != null)
        AttentionRow(
          icon: Icons.sync_problem_rounded,
          tone: Tone.caution,
          title: 'Your account has different data',
          subtitle: 'Choose which to keep in Settings.',
          onTap: onOpenSettings,
        ),
      if (state.showSignInNudge) _SignInNudge(state: state),
      for (final reminder in due)
        AttentionRow(
          icon: Icons.event_rounded,
          tone: reminder.state == DueState.overdue
              ? Tone.attention
              : Tone.caution,
          title: reminderTitle(reminder.kind),
          subtitle: reminderDetail(context, reminder),
          onTap: onOpenGarage,
        ),
      for (final status in care)
        AttentionRow(
          icon: careIcon(status.item),
          tone: status.state == DueState.overdue
              ? Tone.attention
              : Tone.caution,
          title: careTitle(status.item),
          subtitle: careDetail(status),
          onTap: onOpenGarage,
        ),
      if (kmLeft != null)
        AttentionRow(
          icon: Icons.route_rounded,
          tone: Tone.positive,
          title: 'Range left: about ${(kmLeft.kmLeft / 10).round() * 10} km',
          subtitle: 'A rough guess. Tap to see how it is worked out.',
          onTap: () => _explainRange(context, kmLeft),
        ),
      if (report != null) _ReportLine(report: report, state: state),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Space.screen,
        Space.md,
        Space.screen,
        120,
      ),
      children: [
        _Header(state: state, onOpenSettings: onOpenSettings),
        const SizedBox(height: Space.lg),
        Entrance(
          child: current != null
              ? _ResultPanel(estimate: current, next: open, state: state)
              : open != null
              ? _MeasuringPanel(chain: open, level: state.checkpointLevel)
              : _StartPanel(
                  level: state.checkpointLevel,
                  gaugeBars: state.bike!.gaugeBars,
                  onLogRefuel: onLogRefuel,
                  afterService: analysis.periods.length > 1,
                ),
        ),
        if (hasRefuels) ...[
          const SizedBox(height: Space.md),
          Entrance(
            delay: const Duration(milliseconds: 80),
            child: _MoneyRow(state: state),
          ),
        ],
        if (lines.isNotEmpty) ...[const SizedBox(height: Space.md), ...lines],
        if (discovery != null) ...[
          const SizedBox(height: Space.xs),
          _DiscoveryCard(discovery: discovery),
        ],
      ],
    );
  }

  void _explainRange(
    BuildContext context,
    KmLeftEstimate e,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'About ${(e.kmLeft / 10).round() * 10} km left',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'From ${e.fuelLitres.toStringAsFixed(1)} L of fuel left at '
            '${kmpl(e.kmplUsed)} km/L'
            '${e.kmplIsModelGuess ? ' (typical for your bike until your own result arrives)' : ''}'
            ', as of your last odometer reading (${km(e.asOfOdometer)}). '
            'Fuel gauges aren\'t exact, so treat it as a guide, not a '
            'reason to skip the pump.',
          ),
        ],
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.onOpenSettings});

  final AppState state;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting(state.today),
                style: theme.textTheme.bodyMedium?.copyWith(color: brand.muted),
              ),
              Text(
                state.bikeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall,
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Settings',
          onPressed: onOpenSettings,
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }
}

/// Before the first checkpoint: what to do, on the bike's own gauge.
class _StartPanel extends StatelessWidget {
  const _StartPanel({
    required this.level,
    required this.gaugeBars,
    required this.onLogRefuel,
    required this.afterService,
  });

  final AnchorLevel level;
  final int gaugeBars;
  final VoidCallback onLogRefuel;

  /// Results from before a service no longer count: measure afresh.
  final bool afterService;

  @override
  Widget build(BuildContext context) {
    final when = level.kind == AnchorKind.full
        ? 'Fill the tank full'
        : 'Refuel when your gauge drops to ${levelLabel(level)}';
    final again = level.kind == AnchorKind.full
        ? 'Fill it full again'
        : 'Refuel at ${levelLabel(level)} again';
    return ClusterPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Your real mileage', color: Palette.lime),
          const SizedBox(height: 8),
          Text(
            afterService
                ? "Let's measure again after your service"
                : "Let's find your real mileage",
            style: figureStyle(
              30,
              weight: FontWeight.w700,
              color: Palette.clusterText,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 18),
          CheckpointGauge(level: level, gaugeBars: gaugeBars),
          const SizedBox(height: 18),
          _Step(number: 1, text: '$when. That is your first checkpoint.'),
          const _Step(
            number: 2,
            text: 'Ride as usual. Refuel any amount; just log what you paid.',
          ),
          _Step(number: 3, text: '$again. Your mileage appears!'),
          const SizedBox(height: 8),
          BrandButton(
            label: 'Log a refuel',
            icon: Icons.local_gas_station_rounded,
            onPressed: onLogRefuel,
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Palette.lime.withValues(alpha: 0.6)),
          ),
          child: Text('$number', style: figureStyle(13, color: Palette.lime)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              text,
              style: const TextStyle(
                color: Palette.clusterText,
                fontSize: 15,
                height: 1.35,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The first measurement in progress: litres logged, against the marks
/// where accuracy turns Good and Very good.
class _MeasuringPanel extends StatelessWidget {
  const _MeasuringPanel({required this.chain, required this.level});

  final Chain chain;
  final AnchorLevel level;

  @override
  Widget build(BuildContext context) {
    final distance = chain.distanceKm;
    return ClusterPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MeasureRing(
                litres: chain.litres,
                size: 124,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${chain.litres.toStringAsFixed(1)} L',
                      style: figureStyle(
                        26,
                        weight: FontWeight.w700,
                        color: Palette.clusterText,
                      ),
                    ),
                    const Text(
                      'logged',
                      style: TextStyle(
                        color: Palette.clusterMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('In progress', color: Palette.lime),
                    const SizedBox(height: 4),
                    Text(
                      'Measuring…',
                      style: figureStyle(
                        28,
                        weight: FontWeight.w700,
                        color: Palette.clusterText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Since your checkpoint on '
                      '${date(context, chain.start.date)}'
                      '${distance != null && distance > 0 ? ' · ${km(distance)} so far' : ''}',
                      style: const TextStyle(
                        color: Palette.clusterMuted,
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _AccuracyLadder(litres: chain.litres),
          const SizedBox(height: 14),
          Text(
            'Your mileage appears when you refuel at '
            '${levelLabel(level)} again.',
            style: const TextStyle(
              color: Palette.clusterText,
              fontSize: 14.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rough → Good at 4 L → Very good above 8 L, with where the rider is.
class _AccuracyLadder extends StatelessWidget {
  const _AccuracyLadder({required this.litres});

  final double litres;

  @override
  Widget build(BuildContext context) {
    final now = Confidence.forLitres(litres);
    final next = switch (now) {
      Confidence.low =>
        'Good from ${Confidence.mediumFromLitres.toStringAsFixed(0)} L',
      Confidence.medium =>
        'Very good above ${Confidence.highAboveLitres.toStringAsFixed(0)} L',
      Confidence.high => 'As good as it gets',
    };
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AccuracyMeter(confidence: now, prefix: 'Accuracy so far: '),
        Text(
          next,
          style: const TextStyle(color: Palette.clusterMuted, fontSize: 12.5),
        ),
      ],
    );
  }
}

/// The rider's mileage: a range coloured by how sure it is, or one number
/// once enough fuel is measured (Very good), and how far there is to go.
class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.estimate,
    required this.next,
    required this.state,
  });

  final OverallEstimate estimate;
  final Chain? next;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final next = this.next;
    final single = isSingleFigure(estimate.confidence);
    return ClusterPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Eyebrow('Your mileage', color: Palette.lime),
              ),
              IconButton(
                tooltip: 'Share your mileage',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.ios_share_rounded),
                color: Palette.clusterText,
                onPressed: () => showShareCard(context),
              ),
            ],
          ),
          MileageHeadline(
            value: estimate.kmpl,
            band: estimate.band,
            confidence: estimate.confidence,
          ),
          const SizedBox(height: 6),
          Text(
            single
                ? 'Range ${bandText(estimate.band)} · '
                      'Accuracy: ${accuracyLabel(estimate.confidence)}'
                : 'Your real mileage is in this range · '
                      'Accuracy: ${accuracyLabel(estimate.confidence)}',
            style: const TextStyle(
              color: Palette.clusterText,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          AccuracyScale(litres: estimate.litres),
          const SizedBox(height: 12),
          if (!single) ...[
            Text(
              singleFigureNote(estimate.litres),
              style: const TextStyle(
                color: Palette.clusterText,
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            '${km(estimate.distanceKm)} ridden · '
            '${estimate.litres.toStringAsFixed(1)} L measured',
            style: const TextStyle(color: Palette.clusterMuted, fontSize: 13),
          ),
          if (next != null) ...[
            const SizedBox(height: 16),
            const Divider(color: Palette.clusterTrack, height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.timelapse_rounded,
                  size: 18,
                  color: Palette.lime,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Next measurement: ${next.litres.toStringAsFixed(1)} L so far',
                    style: const TextStyle(
                      color: Palette.clusterText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ThinProgress(
              value: next.litres / Confidence.highAboveLitres,
              color: Palette.lime,
              track: Palette.clusterTrack,
            ),
            const SizedBox(height: 6),
            Text(
              'Completes at your next ${levelLabel(state.checkpointLevel)} refuel.',
              style: const TextStyle(
                color: Palette.clusterMuted,
                fontSize: 12.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Money at a glance: this month, and what a kilometre costs.
class _MoneyRow extends StatelessWidget {
  const _MoneyRow({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final cost = state.rupeesPerKm;
    final fills = [
      for (final r in state.log.whereType<RefuelEntry>())
        if (r.date.year == state.today.year &&
            r.date.month == state.today.month)
          r,
    ].length;
    final price = state.lastPricePerLitre;
    return Row(
      children: [
        Expanded(
          child: StatTile(
            icon: Icons.account_balance_wallet_outlined,
            label: 'This month',
            value: rupeesWhole(state.spendThisMonth),
            caption: fills == 1 ? '1 refuel' : '$fills refuels',
          ),
        ),
        const SizedBox(width: Space.md),
        Expanded(
          child: cost != null
              ? StatTile(
                  icon: Icons.route_outlined,
                  label: 'Fuel cost',
                  value: costRange(cost),
                  caption: 'per km',
                )
              : StatTile(
                  icon: Icons.local_gas_station_outlined,
                  label: 'Last price',
                  value: price == null ? '–' : rupees(price),
                  caption: 'per litre',
                ),
        ),
      ],
    );
  }
}

class _DiscoveryCard extends StatelessWidget {
  const _DiscoveryCard({required this.discovery});

  final Discovery discovery;

  @override
  Widget build(BuildContext context) {
    final (title, detail) = discoveryWords(context, discovery);
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_rounded, color: brand.accent, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('From your log'),
                const SizedBox(height: 6),
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: brand.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneLine extends StatelessWidget {
  const _MilestoneLine({required this.milestone, required this.state});

  final Milestone milestone;
  final AppState state;

  @override
  Widget build(BuildContext context) => AttentionRow(
    icon: milestoneIcon(milestone.kind),
    tone: Tone.positive,
    title: 'Milestone: ${milestoneTitle(milestone.kind)}',
    subtitle: milestoneDetail(milestone.kind),
    trailing: TextButton(
      onPressed: state.markMilestonesSeen,
      child: const Text('Nice'),
    ),
  );
}

class _ReportLine extends StatelessWidget {
  const _ReportLine({required this.report, required this.state});

  final MonthReport report;
  final AppState state;

  @override
  Widget build(BuildContext context) => AttentionRow(
    icon: Icons.calendar_month_rounded,
    tone: Tone.positive,
    title: 'Your ${monthLong(report.year, report.month)} report',
    subtitle:
        '${rupeesWhole(report.rupees)} on fuel · ${report.fills} '
        'refuel${report.fills == 1 ? '' : 's'}',
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MonthReportScreen(report: report),
      ),
    ),
    trailing: IconButton(
      tooltip: 'Close the report',
      icon: const Icon(Icons.close_rounded),
      onPressed: () => state.dismissReport(report),
    ),
  );
}

class _SignInNudge extends StatelessWidget {
  const _SignInNudge({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => AttentionRow(
    icon: Icons.cloud_done_outlined,
    tone: Tone.positive,
    title: 'Keep your data safe',
    subtitle:
        'Sign in with your phone number so your refuels come back on any '
        'phone.',
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) =>
            SignInScreen(onDone: () => Navigator.pop(context)),
      ),
    ),
    trailing: IconButton(
      tooltip: 'Not now',
      icon: const Icon(Icons.close_rounded),
      onPressed: state.dismissSignInNudge,
    ),
  );
}
