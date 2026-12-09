/// Which reminders become phone notifications, and when. Only dates can be
/// scheduled: MeraBiKE has no GPS, so a km interval is known to be due only
/// when the rider logs a reading, and the app shows it then.
library;

import 'care.dart';
import 'reminders.dart';

enum NoticeKind { reminder, care, monthReport }

/// One notification to show at [at] (the phone's local time).
class PhoneNotice {
  const PhoneNotice({
    required this.id,
    required this.at,
    required this.kind,
    this.reminder,
    this.care,
    this.daysBefore = 0,
    this.month,
  });

  /// Stable per notice, so the same plan gives the same ids.
  final int id;
  final DateTime at;
  final NoticeKind kind;

  /// For [NoticeKind.reminder].
  final ReminderKind? reminder;

  /// For [NoticeKind.care].
  final CareItem? care;

  /// 0 on the due day; 15 for "insurance ends in 15 days".
  final int daysBefore;

  /// For [NoticeKind.monthReport]: the first day of the month reported.
  final DateTime? month;

  @override
  bool operator ==(Object other) =>
      other is PhoneNotice &&
      other.id == id &&
      other.at == at &&
      other.kind == kind &&
      other.reminder == reminder &&
      other.care == care &&
      other.daysBefore == daysBefore &&
      other.month == month;

  @override
  int get hashCode =>
      Object.hash(id, at, kind, reminder, care, daysBefore, month);
}

/// Reminders go out at this hour, local time...
const noticeHour = 9;

/// ...and the monthly report at this one.
const reportNoticeHour = 10;

/// The notifications to schedule from [now] on:
/// - insurance and PUC: 15 days before they end, and on the day;
/// - a service with a day interval: 7 days before, and on the day;
/// - care with a day interval: on the day it's due;
/// - the monthly report: on the 1st of next month, when [hasRefuelsThisMonth].
/// Times already past are left out: overdue things show in the app.
List<PhoneNotice> planNotices({
  required List<ReminderStatus> reminders,
  required List<CareStatus> care,
  required bool hasRefuelsThisMonth,
  required DateTime now,
}) {
  final notices = <PhoneNotice>[];
  void add(PhoneNotice n) {
    if (n.at.isAfter(now)) notices.add(n);
  }

  for (final r in reminders) {
    final due = r.dueDate;
    if (due == null) continue;
    final before = r.kind == ReminderKind.service
        ? serviceSoonDays
        : papersSoonDays;
    for (final (slot, daysBefore) in [(0, before), (1, 0)]) {
      add(
        PhoneNotice(
          id: 100 + r.kind.index * 10 + slot,
          at: _at(due.subtract(Duration(days: daysBefore)), noticeHour),
          kind: NoticeKind.reminder,
          reminder: r.kind,
          daysBefore: daysBefore,
        ),
      );
    }
  }

  for (final c in care) {
    final due = c.dueDate;
    if (due == null) continue;
    add(
      PhoneNotice(
        id: 200 + c.item.index,
        at: _at(due, noticeHour),
        kind: NoticeKind.care,
        care: c.item,
      ),
    );
  }

  if (hasRefuelsThisMonth) {
    add(
      PhoneNotice(
        id: 300,
        at: DateTime(now.year, now.month + 1, 1, reportNoticeHour),
        kind: NoticeKind.monthReport,
        month: DateTime(now.year, now.month),
      ),
    );
  }

  notices.sort((a, b) => a.at.compareTo(b.at));
  return notices;
}

DateTime _at(DateTime day, int hour) =>
    DateTime(day.year, day.month, day.day, hour);
