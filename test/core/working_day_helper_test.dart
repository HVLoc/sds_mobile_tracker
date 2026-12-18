import 'package:flutter_test/flutter_test.dart';
import 'package:sds_mobile_tracker/core/utils/working_day_helper.dart';

void main() {
  const defaultWorkingDays = <int>[
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  ];

  group('WorkingDayHelper.formatDateKey', () {
    test('formats single-digit month and day with leading zeros', () {
      expect(
        WorkingDayHelper.formatDateKey(DateTime(2026, 3, 5, 14, 30)),
        '2026-03-05',
      );
    });
  });

  group('WorkingDayHelper.isWorkingDay', () {
    test('returns false for Saturday and Sunday', () {
      final saturday = DateTime(2026, 12, 19);
      final sunday = DateTime(2026, 12, 20);

      expect(saturday.weekday, DateTime.saturday);
      expect(sunday.weekday, DateTime.sunday);
      expect(
        WorkingDayHelper.isWorkingDay(saturday, defaultWorkingDays, const []),
        isFalse,
      );
      expect(
        WorkingDayHelper.isWorkingDay(sunday, defaultWorkingDays, const []),
        isFalse,
      );
    });

    test('returns false when weekday is in holidays', () {
      final friday = DateTime(2026, 12, 18);

      expect(friday.weekday, DateTime.friday);
      expect(
        WorkingDayHelper.isWorkingDay(
          friday,
          defaultWorkingDays,
          const ['2026-12-18'],
        ),
        isFalse,
      );
    });

    test('returns true for Mon-Fri when not in holidays', () {
      final monday = DateTime(2026, 12, 14);
      final friday = DateTime(2026, 12, 18);

      expect(
        WorkingDayHelper.isWorkingDay(
          monday,
          defaultWorkingDays,
          const ['2026-12-25'],
        ),
        isTrue,
      );
      expect(
        WorkingDayHelper.isWorkingDay(
          friday,
          defaultWorkingDays,
          const ['2026-12-25'],
        ),
        isTrue,
      );
    });
  });

  group('WorkingDayHelper.calculateOverdueDays', () {
    test('returns 0 when today has a log even if prior days were missed', () {
      final monday = DateTime(2026, 12, 21, 10, 0);
      final createdAt = DateTime(2026, 12, 1);

      final overdue = WorkingDayHelper.calculateOverdueDays(
        today: monday,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {'2026-12-21'},
        workingDays: defaultWorkingDays,
        holidays: const [],
      );

      expect(overdue, 0);
    });

    test('Monday with Friday missing and Thursday logged returns 1 (skips weekend)', () {
      final monday = DateTime(2026, 12, 21);
      final createdAt = DateTime(2026, 12, 1);

      final overdue = WorkingDayHelper.calculateOverdueDays(
        today: monday,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {'2026-12-17'},
        workingDays: defaultWorkingDays,
        holidays: const [],
      );

      expect(overdue, 1);
    });

    test('Monday with Friday holiday and Thursday missing returns 1', () {
      final monday = DateTime(2026, 12, 21);
      final createdAt = DateTime(2026, 12, 1);

      final overdue = WorkingDayHelper.calculateOverdueDays(
        today: monday,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {'2026-12-16'},
        workingDays: defaultWorkingDays,
        holidays: const ['2026-12-18'],
      );

      expect(overdue, 1);
    });

    test('returns 0 when item is created today', () {
      final today = DateTime(2026, 12, 21, 16, 0);
      final createdAt = DateTime(2026, 12, 21, 8, 30);

      final overdue = WorkingDayHelper.calculateOverdueDays(
        today: today,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {},
        workingDays: defaultWorkingDays,
        holidays: const [],
      );

      expect(overdue, 0);
    });

    test('Saturday does not count itself as an overdue day', () {
      final saturday = DateTime(2026, 12, 19);
      final createdAt = DateTime(2026, 12, 1);

      // Friday (2026-12-18) missed, Thursday (2026-12-17) logged -> only 1 missed working day.
      final overdueWithMissedFriday = WorkingDayHelper.calculateOverdueDays(
        today: saturday,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {'2026-12-17'},
        workingDays: defaultWorkingDays,
        holidays: const [],
      );
      expect(overdueWithMissedFriday, 1);

      // Friday logged -> 0 overdue on Saturday.
      final overdueWithLoggedFriday = WorkingDayHelper.calculateOverdueDays(
        today: saturday,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {'2026-12-18'},
        workingDays: defaultWorkingDays,
        holidays: const [],
      );
      expect(overdueWithLoggedFriday, 0);
    });

    test('does not count working days before itemCreatedAt', () {
      final friday = DateTime(2026, 12, 18);
      final createdAt = DateTime(2026, 12, 16); // Wednesday

      final overdue = WorkingDayHelper.calculateOverdueDays(
        today: friday,
        itemCreatedAt: createdAt,
        loggedDateKeys: const {},
        workingDays: defaultWorkingDays,
        holidays: const [],
      );

      // Only Wednesday (16) and Thursday (17) are prior working days >= createdAt.
      expect(overdue, 2);
    });
  });

  group('WorkingDayHelper.getWeekWorkingDays', () {
    test('returns working days up to referenceDate by default, excluding holidays', () {
      final thursday = DateTime(2026, 12, 17);

      final days = WorkingDayHelper.getWeekWorkingDays(
        referenceDate: thursday,
        workingDays: defaultWorkingDays,
        holidays: const ['2026-12-15'], // Tuesday holiday
      );

      expect(
        days.map(WorkingDayHelper.formatDateKey).toList(),
        ['2026-12-14', '2026-12-16', '2026-12-17'],
      );
    });

    test('returns full week working days when upToDate is false', () {
      final tuesday = DateTime(2026, 12, 15);

      final days = WorkingDayHelper.getWeekWorkingDays(
        referenceDate: tuesday,
        workingDays: defaultWorkingDays,
        holidays: const ['2026-12-18'], // Friday holiday
        upToDate: false,
      );

      expect(
        days.map(WorkingDayHelper.formatDateKey).toList(),
        ['2026-12-14', '2026-12-15', '2026-12-16', '2026-12-17'],
      );
    });
  });

  group('WorkingDayHelper.calculateComplianceScore', () {
    test('returns 100.0 when all active items have logs on all working days in period', () {
      final workingDaysInPeriod = [
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 16),
      ];
      final items = [
        ComplianceTargetItem(
          id: 'item_1',
          createdAt: DateTime(2026, 12, 1),
        ),
        ComplianceTargetItem(
          id: 'item_2',
          createdAt: DateTime(2026, 12, 10),
        ),
      ];
      final logs = <String, Set<String>>{
        'item_1': {'2026-12-14', '2026-12-15', '2026-12-16'},
        'item_2': {'2026-12-14', '2026-12-15', '2026-12-16'},
      };

      final score = WorkingDayHelper.calculateComplianceScore(
        workingDaysInPeriod: workingDaysInPeriod,
        loggedDatesByItemId: logs,
        items: items,
      );

      expect(score, 100.0);
    });

    test('item created mid-week only counts working days >= dateOnly(createdAt)', () {
      final workingDaysInPeriod = [
        DateTime(2026, 12, 14), // Mon
        DateTime(2026, 12, 15), // Tue
        DateTime(2026, 12, 16), // Wed
        DateTime(2026, 12, 17), // Thu
      ];
      final items = [
        ComplianceTargetItem(
          id: 'item_midweek',
          createdAt: DateTime(2026, 12, 16, 15, 0), // Created Wed afternoon
        ),
      ];
      final logs = <String, Set<String>>{
        'item_midweek': {'2026-12-16'}, // Logged Wed only (1 of 2 eligible days: Wed, Thu)
      };

      final score = WorkingDayHelper.calculateComplianceScore(
        workingDaysInPeriod: workingDaysInPeriod,
        loggedDatesByItemId: logs,
        items: items,
      );

      expect(score, 50.0);
    });

    test('returns 100.0 cleanly without NaN when 0 required slots', () {
      final emptyItemsScore = WorkingDayHelper.calculateComplianceScore(
        workingDaysInPeriod: [DateTime(2026, 12, 14)],
        loggedDatesByItemId: const {},
        items: const [],
      );
      expect(emptyItemsScore, 100.0);
      expect(emptyItemsScore.isNaN, isFalse);

      final emptyDaysScore = WorkingDayHelper.calculateComplianceScore(
        workingDaysInPeriod: const [],
        loggedDatesByItemId: const {},
        items: [
          ComplianceTargetItem(
            id: 'item_1',
            createdAt: DateTime(2026, 12, 1),
          ),
        ],
      );
      expect(emptyDaysScore, 100.0);
      expect(emptyDaysScore.isNaN, isFalse);
    });

    test('excludes inactive items and caps completed UNTIL_DONE items at completedAt', () {
      final workingDaysInPeriod = [
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 16),
      ];
      final items = [
        ComplianceTargetItem(
          id: 'inactive',
          createdAt: DateTime(2026, 12, 1),
          isActive: false,
        ),
        ComplianceTargetItem(
          id: 'until_done',
          createdAt: DateTime(2026, 12, 1),
          isCompletedPermanently: true,
          completedAt: DateTime(2026, 12, 15, 11, 0),
        ),
      ];
      final logs = <String, Set<String>>{
        'until_done': {'2026-12-14', '2026-12-15'},
      };

      final score = WorkingDayHelper.calculateComplianceScore(
        workingDaysInPeriod: workingDaysInPeriod,
        loggedDatesByItemId: logs,
        items: items,
      );

      expect(score, 100.0);
    });
  });

  group('WorkingDayHelper.nextWorkingDaysSchedule', () {
    test('returns requested count of upcoming working days skipping weekends and holidays', () {
      final friday = DateTime(2026, 12, 18, 9, 0);

      final schedule = WorkingDayHelper.nextWorkingDaysSchedule(
        from: friday,
        count: 4,
        workingDays: defaultWorkingDays,
        holidays: const ['2026-12-21'], // Monday holiday
      );

      expect(
        schedule.map(WorkingDayHelper.formatDateKey).toList(),
        ['2026-12-18', '2026-12-22', '2026-12-23', '2026-12-24'],
      );
    });

    test('returns empty list when workingDays is empty or count <= 0', () {
      expect(
        WorkingDayHelper.nextWorkingDaysSchedule(
          from: DateTime(2026, 12, 18),
          count: 5,
          workingDays: const [],
          holidays: const [],
        ),
        isEmpty,
      );
      expect(
        WorkingDayHelper.nextWorkingDaysSchedule(
          from: DateTime(2026, 12, 18),
          count: 0,
          workingDays: defaultWorkingDays,
          holidays: const [],
        ),
        isEmpty,
      );
    });
  });
}
