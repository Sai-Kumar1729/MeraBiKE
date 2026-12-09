import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'charts.dart';
import 'components.dart';
import 'format.dart';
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
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Brand.of(context).muted,
              height: 1.4,
            ),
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
        const Eyebrow('Fuel money'),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Figure(
                label: 'Spent on fuel, last 30 days',
                value: rupeesWhole(spend),
                caption: 'About ${rupees((spend / 30).roundToDouble())} a day',
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _Figure(
                label: 'Fuel cost per km',
                value: cost == null ? '–' : costRange(cost),
                caption: cost == null
                    ? 'Appears with your first result'
                    : 'Your current range, at ${rupees(cost.pricePerLitre)}/L',
              ),
            ),
          ],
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
                    '${chainSpan(context, whatIf.best)})? These 30 days would '
                    'have cost at least ${rupeesWhole(whatIf.atLeast)} less. '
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

class _MonthsCard extends StatelessWidget {
  const _MonthsCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byKey = {
      for (final m in state.spendByMonth) (m.year, m.month): m,
    };
    final today = state.today;
    final months = [
      for (var back = 5; back >= 0; back--)
        DateTime(today.year, today.month - back),
    ];
    // Start the chart at the first month with a refuel, at most 6 back.
    final first = months.indexWhere((d) => byKey[(d.year, d.month)] != null);
    final shown = first < 0 ? months.sublist(5) : months.sublist(first);
    final listed = state.spendByMonth.take(6).toList();
    return _Card(
      note: 'Every refuel counts here, measured or not.',
      children: [
        MonthColumns(
          months: [
            for (final d in shown)
              (
                _shortMonth(d.month),
                byKey[(d.year, d.month)]?.rupees ?? 0.0,
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final month in listed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    monthLabel(month.year, month.month),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Text(
                  '${month.fills} refuel${month.fills == 1 ? '' : 's'} · ',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Brand.of(context).muted,
                  ),
                ),
                Text(
                  rupees(month.rupees),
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
          Text(
            _verdict(rows),
            style: Theme.of(context).textTheme.titleSmall,
          ),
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
