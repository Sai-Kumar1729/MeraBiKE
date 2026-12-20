import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'bike_art.dart';
import 'components.dart';
import 'confetti.dart';
import 'format.dart';
import 'home_tiles.dart';
import 'instruments.dart';
import 'month_report_screen.dart';
import 'refuel_form_screen.dart';
import 'share_card.dart';
import 'sharing_screen.dart';
import 'sign_in_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// The cluster: where the rider is (just started, measuring, or a result)
/// on one graphite panel, then at most ONE line: the thing that matters
/// most today (owner, Dec 2026: no repeats, no clutter), then four tiles
/// (v4.1.4: this month's spend, the petrol price, the odometer, the range
/// left). The bike lives in Garage.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onLogRefuel,
    required this.onOpenHistory,
    required this.onOpenGarage,
    required this.onOpenSettings,
    required this.onOpenInsights,
    this.odometerKey,
  });

  final VoidCallback onLogRefuel;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenGarage;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenInsights;

  /// For the pointer at the odometer tile (v4.1.4).
  final Key? odometerKey;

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
    final reading = lastOdometerEntry(state.log);
    // Measuring, and the odometer not read for 3+ days: the range left
    // drifts (owner, v4.1.4: "a tip to add the latest odometer").
    final staleOdometer =
        open != null &&
        reading != null &&
        state.today.difference(reading.$2).inDays >= 3;
    final fresh = state.newMilestones.firstOrNull;
    final report = state.pendingReport;
    final discovery = state.discovery;
    final tip = state.nextStep;

    // In priority order; only the first is shown. Papers (insurance, PUC,
    // service) are urgent. Short-lived news (a milestone, last month's
    // report) closes with one tap, so it goes before what stays until the
    // rider acts (an unusual result, the offers, bike care), or it could
    // never be seen.
    final lines = <Widget>[
      if (state.syncConflict != null)
        AttentionRow(
          icon: Icons.sync_problem_rounded,
          tone: Tone.caution,
          title: 'Your account has different data',
          subtitle: 'Choose which to keep in Settings.',
          onTap: onOpenSettings,
        ),
      ?_dueLine(context, due, const []),
      if (fresh != null) _MilestoneLine(milestone: fresh, state: state),
      if (report != null) _ReportLine(report: report, state: state),
      if (unusual)
        AttentionRow(
          icon: Icons.help_outline_rounded,
          tone: Tone.caution,
          title: 'One measurement looks unusual',
          subtitle: 'Take a quick look; it may be a missed refuel.',
          onTap: onOpenHistory,
        ),
      if (state.shouldOfferSharing) _SharingOffer(state: state),
      if (state.showSignInNudge) _SignInNudge(state: state),
      ?_dueLine(context, const [], care),
      if (tip == NextStep.fillToFull)
        const AttentionRow(
          icon: Icons.lightbulb_outline_rounded,
          tone: Tone.positive,
          title: 'Tip: fill to the top next time',
          subtitle: 'A full tank gives a sharper number. Only if it suits you.',
        ),
      if (staleOdometer)
        AttentionRow(
          icon: Icons.speed_rounded,
          tone: Tone.positive,
          title: "Tip: add today's odometer",
          subtitle: 'It keeps your range left right. No refuel needed.',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const RefuelFormScreen(reading: true),
            ),
          ),
        ),
      if (discovery != null) _DiscoveryCard(discovery: discovery),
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
              ? _MeasuringPanel(
                  chain: open,
                  endUncertainty: usualReadingUncertainty(
                    state.checkpointLevel,
                    state.bike!,
                  ),
                )
              : _StartPanel(
                  level: state.checkpointLevel,
                  gaugeBars: state.bike!.gaugeBars,
                  onLogRefuel: onLogRefuel,
                  afterService: analysis.periods.length > 1,
                ),
        ),
        if (lines.isNotEmpty) ...[
          const SizedBox(height: Space.md),
          Entrance(delay: const Duration(milliseconds: 80), child: lines.first),
        ],
        const SizedBox(height: Space.md),
        Entrance(
          delay: const Duration(milliseconds: 140),
          child: HomeTiles(
            onOpenInsights: onOpenInsights,
            odometerKey: odometerKey,
          ),
        ),
      ],
    );
  }

  /// Everything due as one line: the item itself when there's one, else
  /// how many and which.
  AttentionRow? _dueLine(
    BuildContext context,
    List<ReminderStatus> due,
    List<CareStatus> care,
  ) {
    final count = due.length + care.length;
    if (count == 0) return null;
    final overdue = [
      ...due.map((r) => r.state),
      ...care.map((s) => s.state),
    ].contains(DueState.overdue);
    final tone = overdue ? Tone.attention : Tone.caution;
    if (count == 1) {
      if (due.firstOrNull case final reminder?) {
        return AttentionRow(
          icon: Icons.event_rounded,
          tone: tone,
          title: reminderTitle(reminder.kind),
          subtitle: reminderDetail(context, reminder),
          onTap: onOpenGarage,
        );
      }
      final status = care.single;
      return AttentionRow(
        icon: careIcon(status.item),
        tone: tone,
        title: careTitle(status.item),
        subtitle: careDetail(status),
        onTap: onOpenGarage,
      );
    }
    return AttentionRow(
      icon: Icons.event_rounded,
      tone: tone,
      title: '$count things due',
      subtitle: [
        for (final r in due) reminderTitle(r.kind),
        for (final s in care) careTitle(s.item),
      ].join(', '),
      onTap: onOpenGarage,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.onOpenSettings});

  final AppState state;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(context);
    final theme = Theme.of(context);
    // The bike's own picture at the top left (owner, Dec 2026), its name
    // beside it.
    return Row(
      children: [
        BikeBadge(size: state.engineSize, width: 92),
        const SizedBox(width: 12),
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
                style: theme.textTheme.titleLarge,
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

/// Before the first measurement: what to do, on the bike's own gauge.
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
    final tip = level.kind == AnchorKind.full
        ? 'Filling to full whenever you can gives the sharpest number.'
        : 'Refuelling just as it drops to '
              '${levelLabel(level).toLowerCase()} gives the sharpest number. '
              'Any other time works too.';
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
          const _Step(
            number: 1,
            text:
                'Log every refuel: what you paid and the gauge before '
                'filling.',
          ),
          const _Step(
            number: 2,
            text:
                'Add the odometer reading whenever you can. From the second '
                'one, your mileage appears!',
          ),
          _Step(number: 3, text: tip),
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

/// The first measurement in progress: how sure it would be if it ended now,
/// against the marks where accuracy turns Good and Very good.
class _MeasuringPanel extends StatelessWidget {
  const _MeasuringPanel({required this.chain, required this.endUncertainty});

  final Chain chain;

  /// The next reading is assumed to be at the rider's usual moment.
  final double endUncertainty;

  @override
  Widget build(BuildContext context) {
    final distance = chain.distanceKm;
    final spread = chain.projectedSpread(endUncertainty);
    return ClusterPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MeasureRing(
                spread: spread,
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
                      'Since ${date(context, chain.start.date)}'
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
          _AccuracyLadder(spread: spread),
          const SizedBox(height: 14),
          const Text(
            'Your mileage appears the next time you add the odometer and '
            'gauge.',
            style: TextStyle(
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

/// Rough → Good → Very good, with where the measurement would land now.
class _AccuracyLadder extends StatelessWidget {
  const _AccuracyLadder({required this.spread});

  final double? spread;

  @override
  Widget build(BuildContext context) {
    final now = Confidence.forSpread(spread);
    final next = switch (now) {
      Confidence.low => 'Keep logging to sharpen it',
      Confidence.medium => 'Nearly Very good',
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
          AccuracyScale(spread: estimate.spread),
          const SizedBox(height: 12),
          if (!single) ...[
            Text(
              singleFigureNote(estimate.confidence),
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
              value:
                  (Confidence.precision(
                            next.projectedSpread(
                              usualReadingUncertainty(
                                state.checkpointLevel,
                                state.bike!,
                              ),
                            ),
                          ) /
                          Confidence.precision(Confidence.veryGoodSpread))
                      .clamp(0.0, 1.0),
              color: Palette.lime,
              track: Palette.clusterTrack,
            ),
            const SizedBox(height: 6),
            const Text(
              'Completes the next time you add the odometer and gauge.',
              style: TextStyle(color: Palette.clusterMuted, fontSize: 12.5),
            ),
          ],
        ],
      ),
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
    onTap: () => _open(context),
    trailing: TextButton(
      onPressed: () => _open(context),
      child: const Text('Celebrate'),
    ),
  );

  /// The confetti blast (v4.1.4), then the milestone counts as seen.
  Future<void> _open(BuildContext context) async {
    await celebrate(context, milestone);
    await state.markMilestonesSeen();
  }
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

/// Asked once, after the first result: sharing is off until the rider says
/// yes on the next screen.
class _SharingOffer extends StatelessWidget {
  const _SharingOffer({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => AttentionRow(
    icon: Icons.leaderboard_outlined,
    tone: Tone.positive,
    title: 'How does your bike compare?',
    subtitle: 'Share your mileage to put your bike in the rankings.',
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SharingScreen()),
    ),
    trailing: IconButton(
      tooltip: 'Not now',
      icon: const Icon(Icons.close_rounded),
      onPressed: state.dismissSharingOffer,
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
