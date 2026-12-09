import 'package:material_ui/material_ui.dart';

import '../engine/engine.dart';

/// Indian digit grouping: 83,336 and 1,00,125.
String groupedInt(int value) {
  final digits = value.abs().toString();
  if (digits.length <= 3) return value < 0 ? '-$digits' : digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  parts.insert(0, rest);
  return '${value < 0 ? '-' : ''}${parts.join(',')},$last3';
}

String km(int value) => '${groupedInt(value)} km';

String litres(double value) => '${value.toStringAsFixed(2)} L';

String rupees(double value) => value == value.roundToDouble()
    ? '₹${groupedInt(value.round())}'
    : '₹${value.toStringAsFixed(2)}';

String kmpl(double value) => value.toStringAsFixed(1);

/// "29.5–35.2 km/L", or "29.5+ km/L" when the top is unbounded.
String bandText(KmplBand band) => '${bandFigure(band)} km/L';

/// "29.5–35.2", or "29.5+": the range without its unit.
String bandFigure(KmplBand band) {
  final high = band.high;
  return high == null
      ? '${kmpl(band.low)}+'
      : '${kmpl(band.low)}–${kmpl(high)}';
}

// One number, or a range. The owner's rule (Phase 5 review): never give an
// exact figure the data can't back. Below Very good accuracy the rider sees
// the range and is asked for more refuels; at Very good (more than 8 L
// measured) the middle of the range is shown as their number, with the
// range under it.

/// True when a result rests on enough fuel to be shown as one number.
bool isSingleFigure(Confidence confidence) => confidence == Confidence.high;

/// "32.1" at Very good accuracy, otherwise "29.5–35.2".
String mileageFigure(double value, KmplBand band, Confidence confidence) =>
    isSingleFigure(confidence) ? kmpl(value) : bandFigure(band);

/// "32.1 km/L" at Very good accuracy, otherwise "29.5–35.2 km/L".
String mileageText(double value, KmplBand band, Confidence confidence) =>
    '${mileageFigure(value, band, confidence)} km/L';

/// A measurement's mileage in the rider's words; it must have a result.
String chainMileage(Chain chain) =>
    mileageText(chain.kmpl!, chain.band!, chain.confidence);

/// The current mileage in the rider's words.
String estimateMileage(OverallEstimate e) =>
    mileageText(e.kmpl, e.band, e.confidence);

/// Litres still to measure before the result can be one number: a little
/// over the Very good mark, never less than 0.1 L while it is short.
double litresToSingleFigure(double measured) {
  final short = Confidence.highAboveLitres - measured;
  if (measured > Confidence.highAboveLitres) return 0;
  return short < 0.1 ? 0.1 : (short * 10).ceil() / 10;
}

/// "Log about 3.2 L more for one exact number", or the Very good note.
String singleFigureNote(double measured) {
  final more = litresToSingleFigure(measured);
  return more == 0
      ? 'Very good accuracy: enough fuel measured for one number.'
      : 'Keep logging: about ${more.toStringAsFixed(1)} L more fuel to a '
            'checkpoint gives one exact number.';
}

// Riders never see engine words (anchor, chain, band, confidence). The
// plain vocabulary: a checkpoint is a refuel at the rider's gauge level; a
// measurement runs from one checkpoint to the next; accuracy grows with the
// litres measured.

/// "Rough", "Good", "Very good": how much fuel a result rests on.
String accuracyLabel(Confidence c) => switch (c) {
  Confidence.low => 'Rough',
  Confidence.medium => 'Good',
  Confidence.high => 'Very good',
};

/// "1 bar", "Full tank".
String levelLabel(AnchorLevel level) => switch (level.kind) {
  AnchorKind.full => 'Full tank',
  AnchorKind.prefill => level.bars == 1 ? '1 bar' : '${level.bars} bars',
};

/// When the rider refuels: "when the gauge drops to 1 bar".
String checkpointHabit(AnchorLevel level) => level.kind == AnchorKind.full
    ? 'when you fill the tank full'
    : 'when your gauge drops to ${levelLabel(level)}';

String date(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatMediumDate(value);

String statusLabel(Chain chain) => switch (chain.status) {
  ChainStatus.open => 'Measuring',
  ChainStatus.closed => 'Done',
  ChainStatus.flagged => 'Unusual',
  ChainStatus.discarded => 'Ignored',
  ChainStatus.broken => 'Interrupted',
};

String breakReasonText(BreakReason reason) => switch (reason) {
  BreakReason.service => 'Stopped by a service.',
  BreakReason.levelChanged => 'Stopped when your checkpoint level changed.',
  BreakReason.odometerNotIncreasing =>
    "The odometer didn't go up between the checkpoints: check the readings.",
  BreakReason.noFuelCounted => 'No fuel was logged in between.',
};

/// "1 Nov – 12 Nov", or "1 Nov – now" while measuring.
String chainSpan(BuildContext context, Chain chain) {
  final endEntry = chain.end ?? chain.brokenBy;
  if (endEntry == null) return '${date(context, chain.start.date)} – now';
  final start = chain.start.date;
  final end = endEntry.date;
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  return sameDay
      ? date(context, start)
      : '${date(context, start)} – ${date(context, end)}';
}

/// "1 Nov – 12 Nov · Done", for picking a measurement.
String chainLabel(BuildContext context, Chain chain) =>
    '${chainSpan(context, chain)} · ${statusLabel(chain)}';

String gradeLabel(FuelGrade grade) => switch (grade) {
  FuelGrade.regular => 'Regular',
  FuelGrade.premium => 'Premium',
  FuelGrade.lowEthanol => 'E10 / ethanol-free',
};

/// "₹3.29–3.93", or "up to ₹3.93" when the band has no top.
String costRange(CostPerKm cost) {
  final low = cost.low;
  final high = cost.high.toStringAsFixed(2);
  return low == null ? 'up to ₹$high' : '₹${low.toStringAsFixed(2)}–$high';
}

/// "₹3.29–3.93 per km".
String costPerKmText(CostPerKm cost) => '${costRange(cost)} per km';

const _months = [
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
];

/// "Nov 2026".
String monthLabel(int year, int month) => '${_months[month - 1]} $year';

String reminderTitle(ReminderKind kind) => switch (kind) {
  ReminderKind.service => 'Service',
  ReminderKind.insurance => 'Insurance',
  ReminderKind.puc => 'PUC certificate',
};

/// "Due in 200 km or 12 days (6 Dec)", "Overdue by 4 days (1 Apr)",
/// "Expires in 10 days (4 Dec)", "Expired 1 day ago (23 Nov)".
String reminderDetail(BuildContext context, ReminderStatus status) {
  if (status.needsLastService) {
    return 'Log your last service so the countdown can start';
  }
  final on = status.dueDate == null
      ? ''
      : ' (${date(context, status.dueDate!)})';
  final kmLeft = status.kmLeft;
  final daysLeft = status.daysLeft;

  if (status.kind != ReminderKind.service) {
    final left = daysLeft!;
    if (left < 0) return 'Expired ${_days(-left)} ago$on';
    if (left == 0) return 'Expires today$on';
    return 'Expires in ${_days(left)}$on';
  }
  if (status.state == DueState.overdue) {
    final by = [
      if (kmLeft != null && kmLeft < 0) km(-kmLeft),
      if (daysLeft != null && daysLeft < 0) _days(-daysLeft),
    ];
    return 'Overdue by ${by.join(' and ')}$on';
  }
  if (daysLeft == 0) return 'Due today$on';
  final within = [
    if (kmLeft != null) km(kmLeft),
    if (daysLeft != null) _days(daysLeft),
  ];
  return 'Due in ${within.join(' or ')}$on';
}

String _days(int n) => n == 1 ? '1 day' : '$n days';

/// "₹1,208": whole rupees, Indian grouping.
String rupeesWhole(double value) => '₹${groupedInt(value.round())}';

/// "today", "yesterday", "3 days ago", or the date after a week.
String daysAgo(BuildContext context, DateTime when, DateTime today) {
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(when.year, when.month, when.day)).inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 7) return '$days days ago';
  return date(context, when);
}

/// "Good morning" until noon, "Good afternoon" until 5 pm, then evening.
String greeting(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 17
    ? 'Good afternoon'
    : 'Good evening';

/// "November 2026".
String monthLong(int year, int month) => '${_monthsLong[month - 1]} $year';

const _monthsLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

// Bike care.

/// A phone notification's title: "Insurance ends in 15 days",
/// "Engine oil is due today", "Your November report is ready".
String noticeTitle(PhoneNotice n) => switch (n.kind) {
  NoticeKind.reminder => switch ((n.reminder!, n.daysBefore)) {
    (ReminderKind.service, 0) => 'Service is due today',
    (ReminderKind.service, final d) => 'Service due in $d days',
    (final kind, 0) => '${reminderTitle(kind)} ends today',
    (final kind, final d) => '${reminderTitle(kind)} ends in $d days',
  },
  NoticeKind.care => '${careTitle(n.care!)} is due today',
  NoticeKind.monthReport =>
    'Your ${_monthsLong[n.month!.month - 1]} report is ready',
};

/// The line under the title, naming the rider's bike.
String noticeBody(PhoneNotice n, String bikeName) => switch (n.kind) {
  NoticeKind.reminder => switch (n.reminder!) {
    ReminderKind.service =>
      'Book a service for your $bikeName, then log it in MeraBiKE.',
    ReminderKind.insurance => 'Renew the insurance for your $bikeName in time.',
    ReminderKind.puc => 'Get a fresh PUC certificate for your $bikeName.',
  },
  NoticeKind.care => switch (n.care!) {
    CareItem.tyres =>
      'Check the pressure with the tyres cold. Log it when done.',
    CareItem.chainLube =>
      'Clean and lube the drive chain of your $bikeName. Log it when done.',
    _ => 'For your $bikeName. Log it in MeraBiKE when done.',
  },
  NoticeKind.monthReport =>
    'Spend, fuel and mileage for your $bikeName last month.',
};

String careTitle(CareItem item) => switch (item) {
  CareItem.engineOil => 'Engine oil',
  // "Drive chain": the bike's chain, never the engine's word.
  CareItem.chainLube => 'Drive chain lube',
  CareItem.airFilter => 'Air filter',
  CareItem.brakes => 'Brakes check',
  CareItem.tyres => 'Tyre pressure',
  CareItem.battery => 'Battery check',
};

IconData careIcon(CareItem item) => switch (item) {
  CareItem.engineOil => Icons.oil_barrel_rounded,
  CareItem.chainLube => Icons.link_rounded,
  CareItem.airFilter => Icons.air_rounded,
  CareItem.brakes => Icons.album_rounded,
  CareItem.tyres => Icons.tire_repair_rounded,
  CareItem.battery => Icons.battery_charging_full_rounded,
};

/// "Every 3,000 km or 180 days", "Every 14 days", "Off".
String intervalText(CareInterval interval) {
  final parts = [
    if (interval.everyKm case final k?) km(k),
    if (interval.everyDays case final d?) _days(d),
  ];
  return parts.isEmpty ? 'Off' : 'Every ${parts.join(' or ')}';
}

/// One way to set a care reminder, offered on the item's screen.
class CareSuggestion {
  const CareSuggestion({
    required this.title,
    required this.interval,
    required this.why,
  });

  final String title;
  final CareInterval interval;
  final String why;
}

/// The maker's schedule for the rider's bike (or a typical interval when
/// there is none), then what many riders do, when that differs.
List<CareSuggestion> careSuggestions(BikeModel? model, CareItem item) {
  final schedule = model?.care[item];
  final first = model != null && schedule != null
      ? CareSuggestion(
          title: "${model.maker}'s schedule",
          interval: schedule,
          why: model.careFromManual
              ? "From ${model.maker}'s maintenance schedule for the "
                    "${model.model}. Your owner's manual has your year's."
              : "From published summaries of ${model.maker}'s schedule, not "
                    "the manual itself: check your owner's manual.",
        )
      : CareSuggestion(
          title: 'Typical for a commuter bike',
          interval: defaultCareIntervals[item]!,
          why: model == null
              ? "A starting point. Your owner's manual has your bike's own "
                    'schedule.'
              : "${model.maker}'s schedule doesn't list this; a common "
                    'starting point.',
        );
  final practice = commonCarePractice[item];
  return [
    first,
    if (practice != null && practice != first.interval)
      CareSuggestion(
        title: 'What many riders do',
        interval: practice,
        why: switch (item) {
          CareItem.engineOil =>
            'Many riders and mechanics change it sooner: city traffic, '
                'dust, heat and short trips are hard on oil.',
          CareItem.chainLube =>
            'Many riders lube it every few hundred km, and after rain or '
                'a wash.',
          CareItem.tyres =>
            'Many riders check weekly, with the tyres cold. Low pressure '
                'costs mileage.',
          _ => 'A common habit among riders.',
        },
      ),
  ];
}

/// "Due in 450 km or 27 days", "Overdue by 100 km", "Not logged yet".
String careDetail(CareStatus status) {
  if (status.needsFirstRecord) return 'Not logged yet';
  final kmLeft = status.kmLeft;
  final daysLeft = status.daysLeft;
  if (status.state == DueState.overdue) {
    final by = [
      if (kmLeft != null && kmLeft < 0) km(-kmLeft),
      if (daysLeft != null && daysLeft < 0) _days(-daysLeft),
    ];
    return 'Overdue by ${by.join(' and ')}';
  }
  if (daysLeft == 0) return 'Due today';
  final within = [
    if (kmLeft != null) km(kmLeft),
    if (daysLeft != null) _days(daysLeft),
  ];
  return within.isEmpty ? 'Logged' : 'Due in ${within.join(' or ')}';
}

// Milestones.

String milestoneTitle(MilestoneKind kind) => switch (kind) {
  MilestoneKind.firstRefuel => 'First refuel',
  MilestoneKind.firstCheckpoint => 'First checkpoint',
  MilestoneKind.firstResult => 'Real mileage',
  MilestoneKind.fiveRefuels => 'Five refuels',
  MilestoneKind.firstCare => 'Caring owner',
  MilestoneKind.firstMonth => 'First month',
  MilestoneKind.veryGoodAccuracy => 'Very good accuracy',
  MilestoneKind.thousandKm => '1,000 km',
  MilestoneKind.twentyFiveRefuels => '25 refuels',
  MilestoneKind.sixMonths => 'Six months',
};

String milestoneDetail(MilestoneKind kind) => switch (kind) {
  MilestoneKind.firstRefuel => 'You logged your first refuel.',
  MilestoneKind.firstCheckpoint => 'Your first measurement started.',
  MilestoneKind.firstResult => 'Your first measurement finished.',
  MilestoneKind.fiveRefuels => 'Five refuels in your history.',
  MilestoneKind.firstCare => 'You logged a service or some care.',
  MilestoneKind.firstMonth => 'A whole month: your first report is ready.',
  MilestoneKind.veryGoodAccuracy =>
    'More than 8 litres measured since your last service.',
  MilestoneKind.thousandKm => '1,000 km between your odometer readings.',
  MilestoneKind.twentyFiveRefuels => '25 refuels in your history.',
  MilestoneKind.sixMonths => 'Six months of your bike\'s history.',
};

IconData milestoneIcon(MilestoneKind kind) => switch (kind) {
  MilestoneKind.firstRefuel => Icons.local_gas_station_rounded,
  MilestoneKind.firstCheckpoint => Icons.flag_rounded,
  MilestoneKind.firstResult => Icons.speed_rounded,
  MilestoneKind.fiveRefuels => Icons.filter_5_rounded,
  MilestoneKind.firstCare => Icons.build_rounded,
  MilestoneKind.firstMonth => Icons.calendar_month_rounded,
  MilestoneKind.veryGoodAccuracy => Icons.verified_rounded,
  MilestoneKind.thousandKm => Icons.route_rounded,
  MilestoneKind.twentyFiveRefuels => Icons.workspace_premium_rounded,
  MilestoneKind.sixMonths => Icons.cake_rounded,
};

// Discoveries: (title, detail).

(String, String) discoveryWords(BuildContext context, Discovery d) =>
    switch (d) {
      BestResult(:final chain, :final ofCount) => (
        'Your best: ${chainMileage(chain)}',
        'The highest of your $ofCount measurements, '
            '${chainSpan(context, chain)}.',
      ),
      DistanceTracked(:final km, :final since) => (
        '${groupedInt(km)} km in your history',
        'Between your odometer readings since ${date(context, since)}.',
      ),
      MonthSoFar(:final rupees, :final fills, :final lastMonthSameDays) => (
        '${rupeesWhole(rupees)} on fuel this month',
        lastMonthSameDays == null
            ? '$fills refuel${fills == 1 ? '' : 's'} so far.'
            : '$fills refuel${fills == 1 ? '' : 's'} so far. By this day last '
                  'month: ${rupeesWhole(lastMonthSameDays)}.',
      ),
      PriceMoved(:final from, :final to, :final since) => (
        'Petrol ${to > from ? 'up' : 'down'} '
            '${rupees((to - from).abs())}/L',
        'You paid ${rupees(from)}/L on ${date(context, since)}; '
            'now ${rupees(to)}/L.',
      ),
      UsualAmount(:final rupees, :final times) => (
        'Your usual: ${rupeesWhole(rupees)}',
        'You have paid exactly that $times times. It is first in the quick '
            'amounts.',
      ),
    };
