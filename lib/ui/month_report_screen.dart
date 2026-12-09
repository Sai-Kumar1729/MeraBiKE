import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'format.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// A month in one page: what fuel cost, how far the bike went between
/// readings, the results that finished that month, and the change from the
/// month before. Only facts from the log; no forecasts.
class MonthReportScreen extends StatelessWidget {
  const MonthReportScreen({super.key, required this.report});

  final MonthReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final previous = report.previous;
    final best = report.bestResult;
    final distance = report.kmBetweenReadings;
    final change = previous == null ? null : report.rupees - previous.rupees;
    return Scaffold(
      appBar: AppBar(title: Text(monthLong(report.year, report.month))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.screen,
          Space.sm,
          Space.screen,
          Space.huge,
        ),
        children: [
          ClusterPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Your month', color: Palette.lime),
                const SizedBox(height: 8),
                MoneyFigure(
                  rupeesWhole(report.rupees),
                  size: 56,
                  color: Palette.clusterText,
                ),
                const Text(
                  'on fuel',
                  style: TextStyle(color: Palette.clusterMuted, fontSize: 15),
                ),
                if (change != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    change.abs() < 1
                        ? 'The same as ${monthLabel(previous!.year, previous.month)}'
                        : '${rupeesWhole(change.abs())} '
                              '${change > 0 ? 'more' : 'less'} than '
                              '${monthLabel(previous!.year, previous.month)}',
                    style: const TextStyle(
                      color: Palette.clusterText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Space.md),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Refuels',
                  value: '${report.fills}',
                  caption: '${report.litres.toStringAsFixed(1)} L in all',
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: StatTile(
                  label: 'Average price',
                  value: rupees(report.averagePrice),
                  caption: 'per litre',
                ),
              ),
            ],
          ),
          if (distance != null) ...[
            const SizedBox(height: Space.md),
            StatTile(
              label: 'Ridden, between your odometer readings',
              value: km(distance),
              caption: 'Only readings you entered count.',
            ),
          ],
          const SectionHeader('Mileage this month'),
          SurfaceCard(
            child: best == null
                ? Text(
                    'No measurement finished this month. A measurement '
                    'finishes when you refuel at your checkpoint again.',
                    style: theme.textTheme.bodyMedium,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final c in report.results)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Icon(
                                c == best
                                    ? Icons.emoji_events_outlined
                                    : Icons.speed_rounded,
                                color: brand.accent,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${chainMileage(c)} · '
                                  '${chainSpan(context, c)}',
                                ),
                              ),
                              StatusPill(statusLabel(c)),
                            ],
                          ),
                        ),
                      if (report.results.length > 1)
                        Text(
                          'Your best this month: ${chainMileage(best)}.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: brand.muted,
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: Space.xl),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () {
              final state = AppScope.read(context);
              final navigator = Navigator.of(context);
              state.dismissReport(report);
              navigator.pop();
            },
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}
