import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

void main() {
  final now = DateTime(2026, 11, 24, 10, 30);

  ReminderStatus paper(ReminderKind kind, DateTime due) => ReminderStatus(
    kind: kind,
    state: DueState.ok,
    dueDate: due,
    daysLeft: daysBetween(now, due),
  );

  CareStatus care(CareItem item, DateTime? due) => CareStatus(
    item: item,
    interval: const CareInterval(everyDays: 30),
    last: CareRecord(id: '1', item: item, date: DateTime(2026, 11, 1)),
    state: DueState.ok,
    dueDate: due,
  );

  test('papers: 15 days before and on the day, at 9 in the morning', () {
    final plan = planNotices(
      reminders: [paper(ReminderKind.insurance, DateTime(2027, 1, 20))],
      care: const [],
      hasRefuelsThisMonth: false,
      now: now,
    );
    expect(plan.map((n) => (n.at, n.daysBefore)), [
      (DateTime(2027, 1, 5, 9), 15),
      (DateTime(2027, 1, 20, 9), 0),
    ]);
    expect(plan.every((n) => n.reminder == ReminderKind.insurance), isTrue);
    expect(plan.map((n) => n.id).toSet(), hasLength(2));
  });

  test('a service: 7 days before; times already past are left out', () {
    final plan = planNotices(
      reminders: [
        ReminderStatus(
          kind: ReminderKind.service,
          state: DueState.dueSoon,
          dueDate: DateTime(2026, 11, 28),
          daysLeft: 4,
        ),
        // PUC ended yesterday: the app shows it, the phone stays quiet.
        paper(ReminderKind.puc, DateTime(2026, 11, 23)),
      ],
      care: const [],
      hasRefuelsThisMonth: false,
      now: now,
    );
    expect(plan.single.at, DateTime(2026, 11, 28, 9));
    expect(plan.single.reminder, ReminderKind.service);
  });

  test('care on its due day; km-only and never-logged care has no date', () {
    final plan = planNotices(
      reminders: const [],
      care: [
        care(CareItem.chainLube, DateTime(2026, 12, 1)),
        care(CareItem.engineOil, null),
      ],
      hasRefuelsThisMonth: false,
      now: now,
    );
    expect(plan.single.care, CareItem.chainLube);
    expect(plan.single.at, DateTime(2026, 12, 1, 9));
  });

  test('the monthly report on the 1st at 10, only after a refuel this '
      'month; everything in time order', () {
    final plan = planNotices(
      reminders: [paper(ReminderKind.insurance, DateTime(2026, 12, 2))],
      care: const [],
      hasRefuelsThisMonth: true,
      now: DateTime(2026, 12, 9),
    );
    final report = plan.firstWhere((n) => n.kind == NoticeKind.monthReport);
    expect(report.at, DateTime(2027, 1, 1, 10));
    expect(report.month, DateTime(2026, 12));
    expect(
      planNotices(
        reminders: const [],
        care: const [],
        hasRefuelsThisMonth: false,
        now: now,
      ),
      isEmpty,
    );
  });
}
