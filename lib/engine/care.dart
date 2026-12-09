/// Bike care between services: oil, chain, air filter, brakes, tyres and
/// battery, each on a km and/or day interval the rider can change.
///
/// Care records never touch measurements: only a logged service (a
/// [ServiceEvent] in the log) ends a measurement. The service itself, and
/// insurance and PUC, stay in reminders.dart.
library;

import 'models.dart';
import 'reminders.dart';

enum CareItem { engineOil, chainLube, airFilter, brakes, tyres, battery }

/// How often an item needs looking after. Either part may be off.
class CareInterval {
  const CareInterval({this.everyKm, this.everyDays});

  final int? everyKm;
  final int? everyDays;

  bool get isOff => everyKm == null && everyDays == null;

  @override
  bool operator ==(Object other) =>
      other is CareInterval &&
      other.everyKm == everyKm &&
      other.everyDays == everyDays;

  @override
  int get hashCode => Object.hash(everyKm, everyDays);
}

/// Typical starting points for an Indian commuter bike, used when the
/// bike isn't in the catalog (or its maker's schedule leaves an item out).
/// Not a maker's schedule.
const defaultCareIntervals = <CareItem, CareInterval>{
  CareItem.engineOil: CareInterval(everyKm: 3000, everyDays: 180),
  CareItem.chainLube: CareInterval(everyKm: 600, everyDays: 30),
  CareItem.airFilter: CareInterval(everyKm: 6000, everyDays: 365),
  CareItem.brakes: CareInterval(everyKm: 3000, everyDays: 90),
  CareItem.tyres: CareInterval(everyDays: 14),
  CareItem.battery: CareInterval(everyDays: 180),
};

/// What many riders do, where it differs from the makers: oil changed
/// sooner in city traffic, dust and short trips (mineral and semi-synthetic
/// oils, 2,000–4,000 km in oil makers' and service guides); the drive
/// chain lubed often and after rain; tyres checked weekly (as TVS's manuals
/// ask). Offered beside the maker's schedule, never forced.
const commonCarePractice = <CareItem, CareInterval>{
  CareItem.engineOil: CareInterval(everyKm: 3000, everyDays: 180),
  CareItem.chainLube: CareInterval(everyKm: 500, everyDays: 30),
  CareItem.tyres: CareInterval(everyDays: 7),
};

/// The starting intervals for a bike: its maker's schedule where the
/// catalog has one ([makerSchedule]), the typical ones for the rest.
Map<CareItem, CareInterval> careDefaults(
  Map<CareItem, CareInterval> makerSchedule,
) => {...defaultCareIntervals, ...makerSchedule};

/// One time the rider looked after [item].
class CareRecord {
  CareRecord({
    required this.id,
    required this.item,
    required this.date,
    this.odometer,
    this.note = '',
  }) {
    if (odometer case final odo? when odo < 0) {
      throw ArgumentError('odometer (km) must be >= 0');
    }
  }

  /// Assigned by storage.
  final String id;
  final CareItem item;
  final DateTime date;
  final int? odometer;
  final String note;
}

/// An item is due soon in the last 15% of its interval (at least 2 days).
const careSoonFraction = 0.15;

class CareStatus {
  const CareStatus({
    required this.item,
    required this.interval,
    required this.last,
    required this.state,
    this.kmLeft,
    this.daysLeft,
    this.dueDate,
    this.used,
  });

  final CareItem item;
  final CareInterval interval;

  /// The latest record; null when the rider hasn't logged this item yet.
  final CareRecord? last;

  /// [DueState.ok] while there is nothing to count from.
  final DueState state;

  /// Negative once overdue. Null when not counted in km.
  final int? kmLeft;

  /// Negative once overdue. Null when not counted in days.
  final int? daysLeft;
  final DateTime? dueDate;

  /// How much of the interval has gone: 0 just done, 1 due, above 1 overdue.
  /// The larger of the km and day shares. Null with nothing to count from.
  final double? used;

  bool get needsFirstRecord => last == null;
}

/// The status of every care item that isn't switched off, in [CareItem]
/// order. [odometer] is the bike's latest reading; a drop of more than 90%
/// of [bike]'s odometer maximum since a record is a rollover.
List<CareStatus> careStatuses({
  required List<CareRecord> records,
  required Map<CareItem, CareInterval> intervals,
  required int? odometer,
  required Bike bike,
  required DateTime today,
}) {
  final statuses = <CareStatus>[];
  for (final item in CareItem.values) {
    final interval = intervals[item] ?? defaultCareIntervals[item]!;
    if (interval.isOff) continue;
    CareRecord? last;
    for (final record in records) {
      if (record.item != item) continue;
      if (last == null || !record.date.isBefore(last.date)) last = record;
    }
    statuses.add(_status(item, interval, last, odometer, bike, today));
  }
  return statuses;
}

CareStatus _status(
  CareItem item,
  CareInterval interval,
  CareRecord? last,
  int? odometer,
  Bike bike,
  DateTime today,
) {
  if (last == null) {
    return CareStatus(
      item: item,
      interval: interval,
      last: null,
      state: DueState.ok,
    );
  }
  int? kmLeft;
  double? kmShare;
  final everyKm = interval.everyKm;
  final from = last.odometer;
  if (everyKm != null && from != null && odometer != null) {
    final since = kmBetween(from, odometer, bike);
    kmLeft = everyKm - since;
    kmShare = since / everyKm;
  }
  int? daysLeft;
  double? dayShare;
  DateTime? dueDate;
  final everyDays = interval.everyDays;
  if (everyDays != null) {
    dueDate = _day(last.date).add(Duration(days: everyDays));
    daysLeft = daysBetween(today, dueDate);
    dayShare = (everyDays - daysLeft) / everyDays;
  }
  final shares = [?kmShare, ?dayShare];
  final used = shares.isEmpty ? null : shares.reduce((a, b) => a > b ? a : b);

  final overdue =
      (kmLeft != null && kmLeft < 0) || (daysLeft != null && daysLeft < 0);
  final soon =
      (kmLeft != null && kmLeft <= everyKm! * careSoonFraction) ||
      (daysLeft != null &&
          daysLeft <= _max(2, (everyDays! * careSoonFraction).round()));
  return CareStatus(
    item: item,
    interval: interval,
    last: last,
    state: overdue
        ? DueState.overdue
        : soon
        ? DueState.dueSoon
        : DueState.ok,
    kmLeft: kmLeft,
    daysLeft: daysLeft,
    dueDate: dueDate,
    used: used,
  );
}

/// Km ridden from reading [from] to reading [to], allowing for one rollover
/// (a drop of more than 90% of the odometer's maximum). A smaller drop is a
/// mistyped reading: 0.
int kmBetween(int from, int to, Bike bike) {
  final diff = to - from;
  if (diff >= 0) return diff;
  if (-diff > bike.odometerMax * 0.9) return diff + bike.odometerModulus;
  return 0;
}

/// The bike's most recent odometer reading: the latest-dated one among the
/// log and the care records (the log wins a tie). Null if there is none.
int? latestOdometerReading(List<LogEntry> log, List<CareRecord> records) {
  int? reading;
  DateTime? when;
  for (final entry in log) {
    final odo = entry.odometer;
    if (odo == null) continue;
    if (when == null || !entry.date.isBefore(when)) {
      reading = odo;
      when = entry.date;
    }
  }
  for (final record in records) {
    final odo = record.odometer;
    if (odo == null) continue;
    if (when == null || record.date.isAfter(when)) {
      reading = odo;
      when = record.date;
    }
  }
  return reading;
}

/// Whole calendar days from [from] to [to] (negative if [to] is earlier).
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

int _max(int a, int b) => a > b ? a : b;
