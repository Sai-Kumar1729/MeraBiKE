/// Small true things worth knowing, found in the rider's own log. Home shows
/// one a day. Nothing here is estimated or invented: each is a fact from the
/// entries, and each appears only once there is enough data for it.
library;

import 'analysis.dart';
import 'chain.dart';
import 'models.dart';

sealed class Discovery {
  const Discovery();
}

/// The highest measurement that counts, among two or more.
final class BestResult extends Discovery {
  const BestResult(this.chain, this.ofCount);
  final Chain chain;
  final int ofCount;
}

/// Km between the first and the latest odometer reading.
final class DistanceTracked extends Discovery {
  const DistanceTracked(this.km, this.since);
  final int km;
  final DateTime since;
}

/// Spend this month so far, against the same days of last month.
final class MonthSoFar extends Discovery {
  const MonthSoFar({
    required this.rupees,
    required this.fills,
    required this.lastMonthSameDays,
  });
  final double rupees;
  final int fills;

  /// Null when nothing was bought last month.
  final double? lastMonthSameDays;
}

/// The price paid per litre moved by ₹1 or more since the first refuel.
final class PriceMoved extends Discovery {
  const PriceMoved({required this.from, required this.to, required this.since});
  final double from;
  final double to;
  final DateTime since;
}

/// The rider's usual refuel amount: the one used most, at least 3 times.
final class UsualAmount extends Discovery {
  const UsualAmount(this.rupees, this.times);
  final double rupees;
  final int times;
}

/// Every discovery the log supports today.
List<Discovery> discoveries(
  List<LogEntry> log,
  LogAnalysis analysis,
  DateTime today,
) {
  final refuels = log.whereType<RefuelEntry>().toList();
  final found = <Discovery>[];

  final results = analysis.chains.where((c) => c.countsTowardEstimate).toList();
  if (results.length >= 2) {
    final best = results.reduce((a, b) => b.kmpl! > a.kmpl! ? b : a);
    found.add(BestResult(best, results.length));
  }

  int? first;
  DateTime? since;
  int? latest;
  for (final entry in log) {
    final odo = analysis.correctedOdometer(entry);
    if (odo == null) continue;
    if (first == null) {
      first = odo;
      since = entry.date;
    }
    latest = odo;
  }
  if (first != null && latest != null && latest - first >= 100) {
    found.add(DistanceTracked(latest - first, since!));
  }

  final monthStart = DateTime(today.year, today.month);
  final thisMonth = refuels.where((r) => !r.date.isBefore(monthStart));
  if (thisMonth.isNotEmpty) {
    final lastStart = DateTime(today.year, today.month - 1);
    final lastSameDay = DateTime(today.year, today.month - 1, today.day + 1);
    final lastMonth = refuels.where(
      (r) =>
          !r.date.isBefore(lastStart) &&
          r.date.isBefore(lastSameDay) &&
          r.date.isBefore(monthStart),
    );
    final anyLastMonth = refuels.any(
      (r) => !r.date.isBefore(lastStart) && r.date.isBefore(monthStart),
    );
    found.add(
      MonthSoFar(
        rupees: thisMonth.fold(0, (sum, r) => sum + r.amount),
        fills: thisMonth.length,
        lastMonthSameDays: anyLastMonth
            ? lastMonth.fold<double>(0, (sum, r) => sum + r.amount)
            : null,
      ),
    );
  }

  if (refuels.length >= 2) {
    final from = refuels.first.pricePerLitre;
    final to = refuels.last.pricePerLitre;
    if ((to - from).abs() >= 1) {
      found.add(PriceMoved(from: from, to: to, since: refuels.first.date));
    }
  }

  final counts = <double, int>{};
  for (final r in refuels) {
    counts[r.amount] = (counts[r.amount] ?? 0) + 1;
  }
  final usual = counts.entries
      .where((e) => e.value >= 3)
      .fold<MapEntry<double, int>?>(
        null,
        (best, e) => best == null || e.value > best.value ? e : best,
      );
  if (usual != null) found.add(UsualAmount(usual.key, usual.value));

  return found;
}

/// One discovery for [today], changing day by day; null if there are none.
Discovery? discoveryOfTheDay(List<Discovery> all, DateTime today) {
  if (all.isEmpty) return null;
  final day = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(2026)).inDays;
  return all[day % all.length];
}

/// Amounts for the quick-pick chips: the rider's most used amounts first
/// (newest breaking ties), then the standard ones, four in all, sorted.
List<int> quickAmounts(List<LogEntry> log) {
  const standard = [100, 200, 300, 500];
  final counts = <int, int>{};
  final recency = <int, int>{};
  var i = 0;
  for (final r in log.whereType<RefuelEntry>()) {
    i++;
    final amount = r.amount;
    if (amount != amount.roundToDouble() || amount <= 0) continue;
    final key = amount.round();
    counts[key] = (counts[key] ?? 0) + 1;
    recency[key] = i;
  }
  final used = counts.keys.where((k) => counts[k]! >= 2).toList()
    ..sort(
      (a, b) => counts[b] != counts[a]
          ? counts[b]!.compareTo(counts[a]!)
          : recency[b]!.compareTo(recency[a]!),
    );
  final picked = <int>{...used.take(4)};
  for (final s in standard) {
    if (picked.length >= 4) break;
    picked.add(s);
  }
  return picked.toList()..sort();
}
