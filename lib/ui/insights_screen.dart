import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'charts.dart';
import 'components.dart';
import 'format.dart';
import 'rankings_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Evidence from the log, each with a plain sentence saying what it means:
/// money, the mileage trend and how steady it is, price, fuel comparison.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Space.screen,
        Space.md,
        Space.screen,
        120,
      ),
      children: [
        Text('Insights', style: theme.textTheme.headlineSmall),
        Text(
          'What your log says about your bike and your money.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Brand.of(context).muted,
          ),
        ),
        const SizedBox(height: Space.lg),
        if (state.refuelCount == 0)
          SurfaceCard(
            child: EmptyState(
              icon: Icons.insights_rounded,
              title: 'Your insights start here',
              body:
                  'Log a couple of refuels and this fills in: what you spend, '
                  'what a kilometre costs, and how your mileage moves.',
            ),
          )
        else ...[
          _MoneyCard(state: state),
          SectionHeader('Spend by month'),
          _MonthsCard(state: state),
          SectionHeader('Mileage trend'),
          _TrendCard(state: state),
          SectionHeader('Fuel comparison'),
          _GradeCard(comparison: state.gradeComparison),
        ],
        if (state.rankingsReady) ...[
          SectionHeader('Other riders'),
          AttentionRow(
            icon: Icons.leaderboard_outlined,
            tone: Tone.positive,
            title: 'Bike rankings',
            subtitle: 'Which bikes give the best real mileage.',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const RankingsScreen()),
            ),
          ),
        ],
      ],
    );
  }
}

/// A card with a short "what this means" line under its content.
class _Card extends StatelessWidget {
  const _Card({required this.children, this.note});

  final List<Widget> children;
  final String? note;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...children,
        if (note != null) ...[
          const SizedBox(height: 12),
          Text(
            note!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Brand.of(context).muted, height: 1.4),
          ),
        ],
      ],
    ),
  );
}

/// Fuel money: spend, cost per km, average price, and a clearly-labelled
/// "what if" (never presented as a forecast).
class _MoneyCard extends StatelessWidget {
  const _MoneyCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final cost = state.rupeesPerKm;
    final spend = state.spendLast30Days;
    final average = state.averagePrice;
    final current = state.analysis?.current;
    final whatIf = current == null
        ? null
        : bestResultWhatIf(
            analysis: state.analysis!,
            current: current,
            spend: spend,
          );
    return _Card(
      children: [
        const Eyebrow('Cost of riding'),
        const SizedBox(height: 14),
        // Spend lives in "Spend by month" below: one place per figure.
        _Figure(
          label: 'Fuel cost per km',
          value: cost == null ? '–' : costRange(cost),
          caption: cost == null
              ? 'Appears with your first result'
              : 'Your current range, at ${rupees(cost.pricePerLitre)}/L',
        ),
        if (average != null) ...[
          const SizedBox(height: 16),
          Divider(color: brand.hairline, height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.local_gas_station_outlined,
                size: 20,
                color: brand.accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Average price you paid',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              MoneyFigure(
                '${rupees(average)}/L',
                size: 20,
                weight: FontWeight.w600,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 30, top: 2),
            child: Text(
              'Last 90 days, weighted by litres.',
              style: theme.textTheme.bodySmall?.copyWith(color: brand.muted),
            ),
          ),
        ],
        if (whatIf != null && whatIf.atLeast >= 1) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: brand.limeTint,
              borderRadius: BorderRadius.circular(Radii.input),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: brand.onLimeTint),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'What if every ride went like your best measurement '
                    '(${chainMileage(whatIf.best)}, '
                    '${chainSpan(context, whatIf.best)})? Your last 30 days '
                    'of fuel would have cost at least '
                    '${rupeesWhole(whatIf.atLeast)} less. '
                    'Correct tyre pressure, a lubed drive chain and gentle '
                    'starts help.',
                    style: TextStyle(color: brand.onLimeTint, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Brand.of(context).muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: muted)),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyFigure(value, size: 30),
        ),
        const SizedBox(height: 2),
        Text(caption, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      ],
    );
  }
}

/// Spend by month; tap a month for its weeks, a week for its days
/// (owner, v4.1.4: "drillable down to days from months to week to days").
class _MonthsCard extends StatefulWidget {
  const _MonthsCard({required this.state});

  final AppState state;

  @override
  State<_MonthsCard> createState() => _MonthsCardState();
}

class _MonthsCardState extends State<_MonthsCard> {
  /// The month drilled into, then the week.
  DateTime? _month;
  SpendBucket? _week;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final muted = Brand.of(context).muted;
    final month = _month;
    final week = _week;

    final List<(String, double)> columns;
    final List<(String, SpendBucket)> rows;
    final String hint;
    void Function(int)? onTap;
    if (month != null && week != null) {
      final days = dailySpend(state.log, week.start, week.end);
      columns = [for (final d in days) ('${d.start.day}', d.rupees)];
      rows = [
        for (final d in days.reversed)
          if (d.fills > 0) (date(context, d.start), d),
      ];
      hint = 'Each day of the week.';
    } else if (month != null) {
      final weeks = weeklySpend(state.log, month.year, month.month);
      columns = [for (final w in weeks) (_span(w), w.rupees)];
      rows = [
        for (final w in weeks.reversed)
          if (w.fills > 0) (_span(w, withMonth: true), w),
      ];
      hint = 'Tap a week to see its days.';
      onTap = (i) => setState(() => _week = weeks[i]);
    } else {
      final byKey = {for (final m in state.spendByMonth) (m.year, m.month): m};
      final today = state.today;
      final months = [
        for (var back = 5; back >= 0; back--)
          DateTime(today.year, today.month - back),
      ];
      // Start the chart at the first month with a refuel, at most 6 back.
      final first = months.indexWhere((d) => byKey[(d.year, d.month)] != null);
      final shown = first < 0 ? months.sublist(5) : months.sublist(first);
      columns = [
        for (final d in shown)
          (_shortMonth(d.month), byKey[(d.year, d.month)]?.rupees ?? 0.0),
      ];
      rows = [
        for (final m in state.spendByMonth.take(6))
          (
            monthLabel(m.year, m.month),
            SpendBucket(
              start: DateTime(m.year, m.month),
              end: DateTime(m.year, m.month + 1, 0),
              rupees: m.rupees,
              litres: m.litres,
              fills: m.fills,
            ),
          ),
      ];
      hint = 'Tap a month to see its weeks.';
      onTap = (i) => setState(() => _month = shown[i]);
    }

    return _Card(
      note: 'Every refuel counts here, measured or not.',
      children: [
        if (month != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Crumb(
                label: 'All months',
                onTap: () => setState(() {
                  _month = null;
                  _week = null;
                }),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: muted),
              _Crumb(
                label: monthLabel(month.year, month.month),
                onTap: week == null ? null : () => setState(() => _week = null),
              ),
              if (week != null) ...[
                Icon(Icons.chevron_right_rounded, size: 18, color: muted),
                _Crumb(label: _span(week, withMonth: true)),
              ],
            ],
          ),
        Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        const SizedBox(height: 8),
        MonthColumns(
          // A fresh chart (and selection) per level.
          key: ValueKey((month, week?.start)),
          months: columns,
          onTap: onTap,
          description: week != null
              ? 'Fuel spend by day'
              : month != null
              ? 'Fuel spend by week'
              : 'Fuel spend by month',
          hint: hint,
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          Text(
            'No refuels here.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        for (final (label, bucket) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                Text(
                  '${bucket.fills} refuel${bucket.fills == 1 ? '' : 's'} · ',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                Text(
                  rupees(bucket.rupees),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "8–14" (or "8–14 Dec"): a week within its month.
String _span(SpendBucket week, {bool withMonth = false}) {
  final days = week.start.day == week.end.day
      ? '${week.start.day}'
      : '${week.start.day}–${week.end.day}';
  return withMonth ? '$days ${_shortMonth(week.start.month)}' : days;
}

/// One step of the drill-down path: tap to go back up to it.
class _Crumb extends StatelessWidget {
  const _Crumb({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => onTap == null
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        )
      : TextButton(onPressed: onTap, child: Text(label));
}

String _shortMonth(int month) => const [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
][month - 1];

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final series = state.trend;
    final points = series?.points ?? const <Chain>[];
    if (series == null || points.isEmpty) {
      return const _Card(
        children: [
          Text(
            'Each finished measurement adds a point here, with its range. '
            'Your trend starts after your first result.',
          ),
        ],
      );
    }
    return _Card(
      note: _steadiness(points),
      children: [
        TrendChart(series: series, current: state.analysis?.current),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Show all values'),
            children: [
              for (final chain in points.reversed)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    isSingleFigure(chain.confidence)
                        ? '${chainMileage(chain)} (range '
                              '${bandText(chain.band!)})'
                        : chainMileage(chain),
                  ),
                  subtitle: Text(
                    '${chainLabel(context, chain)} · ${km(chain.distanceKm!)} '
                    'on ${litres(chain.litres)}',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// How steady the results are, in words. Only results that count.
  static String? _steadiness(List<Chain> points) {
    final counted = [
      for (final c in points)
        if (c.countsTowardEstimate) c.kmpl!,
    ];
    if (counted.length < 3) {
      return counted.isEmpty
          ? null
          : 'With three or more results, this tells you how steady your '
                'mileage is.';
    }
    final recent = counted.sublist(math.max(0, counted.length - 5));
    final low = recent.reduce(math.min);
    final high = recent.reduce(math.max);
    final spread = high - low;
    final words = spread < 3
        ? 'Very steady'
        : spread < 6
        ? 'Fairly steady'
        : 'Up and down';
    return '$words: your last ${recent.length} results were between '
        '${kmpl(low)} and ${kmpl(high)} km/L. Traffic, load and how you '
        'ride all move it.';
  }
}

class _GradeCard extends StatelessWidget {
  const _GradeCard({required this.comparison});

  final GradeComparison? comparison;

  @override
  Widget build(BuildContext context) {
    final c = comparison;
    final rows = c?.byGrade ?? const <GradeEstimate>[];
    String measurements(int n) => n == 1 ? '1 measurement' : '$n measurements';
    final mixed = c?.mixedChains ?? 0;
    final untagged = c?.untaggedChains ?? 0;
    final leftOut = [
      if (mixed > 0) '${measurements(mixed)} with mixed fuel',
      if (untagged > 0) '${measurements(untagged)} without a fuel type',
    ];
    return _Card(
      note: [
        'Uses measurements since your last service only.',
        if (leftOut.isNotEmpty) 'Left out: ${leftOut.join(' and ')}.',
        'After switching fuel, the first measurement still burns a little of '
            'the old fuel.',
      ].join(' '),
      children: [
        if (rows.isEmpty)
          const Text(
            'Pick the fuel type when you log a refuel. A measurement counts '
            'for a fuel when every fill in it was that fuel.',
          )
        else ...[
          RangeRows(
            rows: [
              for (final row in rows) (gradeLabel(row.grade), row.estimate),
            ],
          ),
          const SizedBox(height: 4),
          Text(_verdict(rows), style: Theme.of(context).textTheme.titleSmall),
        ],
      ],
    );
  }

  /// Only claims a difference when the ranges don't overlap.
  String _verdict(List<GradeEstimate> rows) {
    if (rows.length < 2) {
      return 'Log some refuels on another fuel to compare.';
    }
    final sorted = [...rows]
      ..sort((a, b) => b.estimate.kmpl.compareTo(a.estimate.kmpl));
    final best = sorted.first;
    final next = sorted[1];
    final nextTop = next.estimate.band.high;
    if (nextTop != null && best.estimate.band.low > nextTop) {
      return '${gradeLabel(best.grade)} gives clearly more km/L than '
          '${gradeLabel(next.grade)} on your bike.';
    }
    return 'No clear difference yet: the ranges overlap. More litres of each '
        'will narrow them.';
  }
}
