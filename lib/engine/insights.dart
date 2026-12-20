/// What the owner can learn beyond the current estimate: cost, trend and
/// comparisons by fuel grade. Pure functions of the log and its analysis.
library;

import 'analysis.dart';
import 'chain.dart';
import 'estimate.dart';
import 'models.dart';

/// ₹ per km at the latest price, from the current km/L band.
class CostPerKm {
  const CostPerKm({
    required this.pricePerLitre,
    required this.estimate,
    required this.low,
    required this.high,
  });

  final double pricePerLitre;

  /// price ÷ km/L.
  final double estimate;

  /// price ÷ the band's high km/L; null when the band has no top.
  final double? low;

  /// price ÷ the band's low km/L.
  final double high;
}

/// The cost of riding one km at the last price paid, as an honest range.
/// Null until there is an estimate.
CostPerKm? costPerKm(List<LogEntry> log, OverallEstimate? current) {
  final last = log.fills.lastOrNull;
  if (current == null || last == null) return null;
  final price = last.pricePerLitre;
  final bandHigh = current.band.high;
  return CostPerKm(
    pricePerLitre: price,
    estimate: price / current.kmpl,
    low: bandHigh == null ? null : price / bandHigh,
    high: price / current.band.low,
  );
}

/// Fuel bought in one calendar month.
class MonthSpend {
  const MonthSpend({
    required this.year,
    required this.month,
    required this.rupees,
    required this.litres,
    required this.fills,
  });

  final int year;
  final int month;
  final double rupees;
  final double litres;
  final int fills;
}

/// Spend per calendar month, newest first. Every refuel counts, in a chain
/// or not: money spent is money spent.
List<MonthSpend> monthlySpend(List<LogEntry> log) {
  final byMonth = <int, MonthSpend>{};
  for (final refuel in log.fills) {
    final key = refuel.date.year * 12 + refuel.date.month - 1;
    final soFar = byMonth[key];
    byMonth[key] = MonthSpend(
      year: refuel.date.year,
      month: refuel.date.month,
      rupees: (soFar?.rupees ?? 0) + refuel.amount,
      litres: (soFar?.litres ?? 0) + refuel.litres,
      fills: (soFar?.fills ?? 0) + 1,
    );
  }
  final keys = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final key in keys) byMonth[key]!];
}

/// Money spent on fuel in the [days] days up to and including [today].
double spendInLastDays(List<LogEntry> log, DateTime today, {int days = 30}) {
  final end = _day(today);
  final start = end.subtract(Duration(days: days - 1));
  var total = 0.0;
  for (final refuel in log.fills) {
    final day = _day(refuel.date);
    if (!day.isBefore(start) && !day.isAfter(end)) total += refuel.amount;
  }
  return total;
}

/// The estimate for one fuel grade.
class GradeEstimate {
  const GradeEstimate({required this.grade, required this.estimate});

  final FuelGrade grade;
  final OverallEstimate estimate;
}

class GradeComparison {
  const GradeComparison({
    required this.byGrade,
    required this.mixedChains,
    required this.untaggedChains,
  });

  /// One entry per grade with at least one single-grade accepted chain, in
  /// [FuelGrade] order.
  final List<GradeEstimate> byGrade;

  /// Accepted chains whose counted fills mix grades: left out.
  final int mixedChains;

  /// Accepted chains with a counted fill whose grade wasn't recorded: left out.
  final int untaggedChains;
}

/// Compares fuel grades using the chains since the last service only, so a
/// service never mixes into a fuel comparison. A chain counts for a grade
/// only when every fill counted in it is that grade.
GradeComparison compareGrades(LogAnalysis analysis) {
  final chainsByGrade = <FuelGrade, List<Chain>>{};
  var mixed = 0;
  var untagged = 0;
  for (final chain in analysis.periods.last.chains) {
    if (!chain.countsTowardEstimate) continue;
    final grades = {for (final fill in chain.countedFills) fill.grade};
    if (grades.contains(null)) {
      untagged++;
    } else if (grades.length > 1) {
      mixed++;
    } else {
      chainsByGrade.putIfAbsent(grades.single!, () => []).add(chain);
    }
  }
  return GradeComparison(
    byGrade: [
      for (final grade in FuelGrade.values)
        if (chainsByGrade[grade] case final chains?)
          GradeEstimate(grade: grade, estimate: overallEstimate(chains)!),
    ],
    mixedChains: mixed,
    untaggedChains: untagged,
  );
}

/// Chains with a result, oldest first, and where services fall between them.
class TrendSeries {
  const TrendSeries({required this.points, required this.servicesBefore});

  /// Closed, flagged and discarded chains (anything with a km/L).
  final List<Chain> points;

  /// For each service, the index in [points] of the first result after it.
  /// Equal to `points.length` when no result has come after it yet.
  final List<int> servicesBefore;
}

TrendSeries trendSeries(LogAnalysis analysis) {
  final points = <Chain>[];
  final servicesBefore = <int>[];
  for (final period in analysis.periods) {
    if (period.startedBy != null) servicesBefore.add(points.length);
    points.addAll(period.chains.where((c) => c.kmpl != null));
  }
  return TrendSeries(points: points, servicesBefore: servicesBefore);
}

/// Litres-weighted average price paid (Σ₹ ÷ ΣL) over the [days] days up to
/// and including [today]; null if nothing was bought then.
double? averagePricePaid(List<LogEntry> log, DateTime today, {int days = 90}) {
  final end = _day(today);
  final start = end.subtract(Duration(days: days - 1));
  var rupees = 0.0;
  var litres = 0.0;
  for (final refuel in log.fills) {
    final day = _day(refuel.date);
    if (day.isBefore(start) || day.isAfter(end)) continue;
    rupees += refuel.amount;
    litres += refuel.litres;
  }
  return litres > 0 ? rupees / litres : null;
}

/// A what-if built from the rider's own log, never a promise: their best
/// measurement since the last service, and the least [spend] would have
/// dropped had all the riding gone like that.
class BestWhatIf {
  const BestWhatIf({required this.best, required this.atLeast});

  /// The best result that counts since the last service.
  final Chain best;

  /// The smallest saving the two ranges allow: the same km at the best's
  /// low end instead of the current high end.
  final double atLeast;
}

/// Null unless the best result since the last service is clearly better
/// than the current estimate (its range lies wholly above the current
/// range, as with the fuel comparison) and something was spent. The same
/// km need current ÷ best of the fuel, so the least saving is
/// spend × (1 − current high ÷ best low).
BestWhatIf? bestResultWhatIf({
  required LogAnalysis analysis,
  required OverallEstimate current,
  required double spend,
}) {
  if (spend <= 0) return null;
  final results = [
    for (final chain in analysis.periods.last.chains)
      if (chain.countsTowardEstimate) chain,
  ];
  if (results.length < 2) return null;
  final best = results.reduce((a, b) => b.kmpl! > a.kmpl! ? b : a);
  final currentHigh = current.band.high;
  final bestLow = best.band!.low;
  if (currentHigh == null || bestLow <= currentHigh) return null;
  return BestWhatIf(best: best, atLeast: spend * (1 - currentHigh / bestLow));
}

/// One calendar month, from the log.
class MonthReport {
  const MonthReport({
    required this.year,
    required this.month,
    required this.rupees,
    required this.litres,
    required this.fills,
    required this.kmBetweenReadings,
    required this.results,
    required this.previous,
  });

  final int year;
  final int month;
  final double rupees;
  final double litres;
  final int fills;

  /// From the first to the last odometer reading in the month (rollovers
  /// corrected): a floor on the km ridden. Null with fewer than two
  /// readings.
  final int? kmBetweenReadings;

  /// Measurements that finished in the month and count, oldest first.
  final List<Chain> results;

  /// The month before, if anything was bought then.
  final MonthSpend? previous;

  /// Σ₹ ÷ ΣL.
  double get averagePrice => rupees / litres;

  Chain? get bestResult => results.isEmpty
      ? null
      : results.reduce((a, b) => b.kmpl! > a.kmpl! ? b : a);
}

/// The report for [year]/[month]; null if no fuel was bought that month.
MonthReport? monthReport(
  List<LogEntry> log,
  LogAnalysis analysis,
  int year,
  int month,
) {
  bool inMonth(DateTime d) => d.year == year && d.month == month;
  final spends = monthlySpend(log);
  final spend = spends
      .where((s) => s.year == year && s.month == month)
      .firstOrNull;
  if (spend == null) return null;
  final before = DateTime(year, month - 1);
  int? first;
  int? last;
  for (final entry in log) {
    if (!inMonth(entry.date)) continue;
    final odo = analysis.correctedOdometer(entry);
    if (odo == null) continue;
    first ??= odo;
    last = odo;
  }
  return MonthReport(
    year: year,
    month: month,
    rupees: spend.rupees,
    litres: spend.litres,
    fills: spend.fills,
    kmBetweenReadings: first != null && last != null && last > first
        ? last - first
        : null,
    results: [
      for (final chain in analysis.chains)
        if (chain.countsTowardEstimate && inMonth(chain.end!.date)) chain,
    ],
    previous: spends
        .where((s) => s.year == before.year && s.month == before.month)
        .firstOrNull,
  );
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Spend over a span of days, for drilling down from months (v4.1.4).
class SpendBucket {
  const SpendBucket({
    required this.start,
    required this.end,
    required this.rupees,
    required this.litres,
    required this.fills,
  });

  /// First and last day, inclusive (midnight, local).
  final DateTime start;
  final DateTime end;
  final double rupees;
  final double litres;
  final int fills;
}

SpendBucket _bucket(List<LogEntry> log, DateTime start, DateTime end) {
  var rupees = 0.0;
  var litres = 0.0;
  var fills = 0;
  for (final refuel in log.fills) {
    final day = _day(refuel.date);
    if (day.isBefore(start) || day.isAfter(end)) continue;
    rupees += refuel.amount;
    litres += refuel.litres;
    fills++;
  }
  return SpendBucket(
    start: start,
    end: end,
    rupees: rupees,
    litres: litres,
    fills: fills,
  );
}

/// A month's spend in weeks a rider can name: days 1–7, 8–14, 15–21,
/// 22–28, then 29 to the month's end (none in a 28-day February).
List<SpendBucket> weeklySpend(List<LogEntry> log, int year, int month) {
  final last = DateTime(year, month + 1, 0).day;
  return [
    for (var first = 1; first <= last; first += 7)
      _bucket(
        log,
        DateTime(year, month, first),
        DateTime(year, month, first + 6 > last ? last : first + 6),
      ),
  ];
}

/// One bucket per day from [start] to [end], inclusive.
List<SpendBucket> dailySpend(List<LogEntry> log, DateTime start, DateTime end) {
  final days = <SpendBucket>[];
  // Stepped by date, not by adding hours: safe across clock changes.
  for (
    var day = _day(start);
    !day.isAfter(_day(end));
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    days.add(_bucket(log, day, day));
  }
  return days;
}
