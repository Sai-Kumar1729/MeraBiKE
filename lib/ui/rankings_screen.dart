import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../data/community.dart';
import '../engine/engine.dart';
import 'components.dart';
import 'format.dart';
import 'sharing_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Bike models ranked by the real mileage their riders measure. Each rider
/// counts once, with the range they measured; no rider is named here.
class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key});

  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen> {
  late Future<ModelRanking> _ranking;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    state.track('rankings_opened');
    _ranking = state.loadRankings();
  }

  void _reload() =>
      setState(() => _ranking = AppScope.read(context).loadRankings());

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final mine = state.bike?.model;
    return Scaffold(
      appBar: AppBar(title: const Text('Bike rankings')),
      body: FutureBuilder<ModelRanking>(
        future: _ranking,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return EmptyState(
              icon: Icons.cloud_off_rounded,
              title: "Couldn't load the rankings",
              body: error is CommunityException
                  ? error.message
                  : 'Check your internet connection.',
              action: OutlinedButton(
                onPressed: _reload,
                child: const Text('Try again'),
              ),
            );
          }
          final ranking = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.sm,
                Space.screen,
                Space.huge,
              ),
              children: [
                Text(
                  'Real mileage measured by MeraBiKE riders. Each rider counts '
                  'once, with the range they measured (Good accuracy or '
                  'better).',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: brand.muted,
                  ),
                ),
                const SizedBox(height: Space.lg),
                if (!state.sharesResults)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.lg),
                    child: AttentionRow(
                      icon: Icons.add_chart_rounded,
                      tone: Tone.positive,
                      title: 'Add your bike',
                      subtitle: 'Share your mileage to count in the rankings.',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const SharingScreen(),
                        ),
                      ),
                    ),
                  ),
                if (ranking.ranked.isEmpty)
                  const EmptyState(
                    icon: Icons.leaderboard_outlined,
                    title: 'Not enough riders yet',
                    body:
                        'A bike is ranked once $rankMinRiders riders share '
                        'their mileage. Check back soon.',
                  )
                else
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final (i, stats) in ranking.ranked.indexed)
                          _RankRow(
                            place: i + 1,
                            stats: stats,
                            mine: stats.model == mine,
                          ),
                      ],
                    ),
                  ),
                if (ranking.waiting.isNotEmpty) ...[
                  const SizedBox(height: Space.xl),
                  const Eyebrow('Waiting for riders'),
                  const SizedBox(height: Space.sm),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final stats in ranking.waiting)
                          ListTile(
                            dense: true,
                            title: Text(
                              stats.model,
                              style: stats.model == mine
                                  ? const TextStyle(fontWeight: FontWeight.w700)
                                  : null,
                            ),
                            trailing: Text(
                              '${stats.riders} of $rankMinRiders riders',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: brand.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.place,
    required this.stats,
    required this.mine,
  });

  final int place;
  final ModelStats stats;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = Brand.of(context);
    final low = stats.averageLow!;
    final high = stats.averageHigh;
    final range = high == null ? '${kmpl(low)}+' : '${kmpl(low)}–${kmpl(high)}';
    return Container(
      color: mine ? brand.limeTint : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$place',
              style: figureStyle(
                22,
                weight: FontWeight.w700,
                color: place == 1 ? brand.accent : brand.muted,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stats.model, style: theme.textTheme.titleSmall),
                Text(
                  mine
                      ? 'Your bike · ${stats.riders} riders'
                      : '${stats.riders} riders',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: brand.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            range,
            style: figureStyle(
              20,
              weight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: 4),
          Text('km/L', style: figureStyle(12, color: brand.muted)),
        ],
      ),
    );
  }
}
