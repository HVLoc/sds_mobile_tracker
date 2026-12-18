import 'package:flutter_test/flutter_test.dart';
import 'package:sds_mobile_tracker/core/constants/app_constants.dart';
import 'package:sds_mobile_tracker/data/models/daily_update_log_model.dart';
import 'package:sds_mobile_tracker/data/models/jira_summary_model.dart';
import 'package:sds_mobile_tracker/data/models/project_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/seed/default_seed_data.dart';

void main() {
  final now = DateTime(2026, 12, 18, 9, 30);

  group('DefaultSeedData', () {
    test('defaultProjects returns 2 default projects (SUPERAPP and CA)', () {
      final projects = DefaultSeedData.defaultProjects(now);

      expect(projects, hasLength(2));
      expect(projects[0].id, 'proj_superapp');
      expect(projects[0].name, 'Super APP');
      expect(projects[0].code, 'SUPERAPP');
      expect(projects[0].isActive, isTrue);
      expect(projects[0].createdAt, now);

      expect(projects[1].id, 'proj_ca');
      expect(projects[1].name, 'Dự án CA');
      expect(projects[1].code, 'CA');
      expect(projects[1].isActive, isTrue);
      expect(projects[1].createdAt, now);
    });

    test('defaultItems returns 10 default tracking items with exact metadata', () {
      final items = DefaultSeedData.defaultItems(now);

      expect(items, hasLength(10));
      expect(items.map((e) => e.id).toSet(), hasLength(10));
      expect(items.map((e) => e.sortOrder).toList(), [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
      ]);

      for (final item in items) {
        expect(AppConstants.categories, contains(item.category));
        expect(item.isDefault, isTrue);
        expect(item.isActive, isTrue);
        expect(item.isCompletedPermanently, isFalse);
        expect(item.createdAt, now);
        expect(item.updatedAt, now);
      }

      // Item #4: Tiến độ Super APP -> proj_superapp
      final item4 = items[3];
      expect(item4.title, 'Tiến độ Super APP');
      expect(item4.projectScope, ProjectScope.specific);
      expect(item4.projectId, 'proj_superapp');
      expect(item4.mode, TrackingMode.recurringDaily);

      // Item #6: Jira, Worklog & Deadline -> integrationKey == JIRA
      final item6 = items[5];
      expect(item6.title, 'Jira, Worklog & Deadline');
      expect(item6.integrationKey, AppConstants.integrationJira);
      expect(item6.mode, TrackingMode.recurringDaily);

      // Item #7: Dự án CA -> UNTIL_DONE + SPECIFIC proj_ca
      final item7 = items[6];
      expect(item7.title, 'Dự án CA');
      expect(item7.mode, TrackingMode.untilDone);
      expect(item7.projectScope, ProjectScope.specific);
      expect(item7.projectId, 'proj_ca');

      // Item #10: Rate & Review -> integrationKey == STORE_REVIEW
      final item10 = items[9];
      expect(
        item10.title,
        'Kiểm tra đánh giá (Rate & Review) ứng dụng hằng ngày',
      );
      expect(item10.integrationKey, AppConstants.integrationStoreReview);
    });
  });

  group('ProjectModel', () {
    test('toMap and fromMap round-trip preserves all fields', () {
      final project = ProjectModel(
        id: 'proj_superapp',
        name: 'Super APP',
        code: 'SUPERAPP',
        isActive: true,
        createdAt: now,
      );

      final map = project.toMap();
      final decoded = ProjectModel.fromMap(map, 'proj_superapp');

      expect(decoded.id, project.id);
      expect(decoded.name, project.name);
      expect(decoded.code, project.code);
      expect(decoded.isActive, project.isActive);
      expect(decoded.createdAt, project.createdAt);
    });

    test('fromMap parses ISO8601 string and DateTime timestamps cleanly', () {
      final decoded = ProjectModel.fromMap({
        'name': 'Dự án CA',
        'code': 'CA',
        'isActive': false,
        'createdAt': now.toIso8601String(),
      }, 'proj_ca');

      expect(decoded.id, 'proj_ca');
      expect(decoded.name, 'Dự án CA');
      expect(decoded.code, 'CA');
      expect(decoded.isActive, isFalse);
      expect(decoded.createdAt, now);
    });
  });

  group('TrackingItemModel', () {
    test('toMap and fromMap round-trip preserves enums and nullable fields', () {
      final completedAt = DateTime(2026, 12, 19, 16, 0);
      final item = TrackingItemModel(
        id: 'item_07',
        title: 'Dự án CA',
        category: AppConstants.categoryKeyProject,
        description: 'Audit SDK',
        projectScope: ProjectScope.specific,
        projectId: 'proj_ca',
        mode: TrackingMode.untilDone,
        isCompletedPermanently: true,
        completedAt: completedAt,
        integrationKey: null,
        picName: 'An',
        isActive: true,
        isDefault: true,
        sortOrder: 7,
        createdAt: now,
        updatedAt: completedAt,
      );

      final map = item.toMap();
      expect(map['projectScope'], 'SPECIFIC');
      expect(map['mode'], 'UNTIL_DONE');

      final decoded = TrackingItemModel.fromMap(map, 'item_07');
      expect(decoded.id, item.id);
      expect(decoded.title, item.title);
      expect(decoded.category, item.category);
      expect(decoded.description, item.description);
      expect(decoded.projectScope, ProjectScope.specific);
      expect(decoded.projectId, 'proj_ca');
      expect(decoded.mode, TrackingMode.untilDone);
      expect(decoded.isCompletedPermanently, isTrue);
      expect(decoded.completedAt, completedAt);
      expect(decoded.integrationKey, isNull);
      expect(decoded.picName, 'An');
      expect(decoded.isActive, isTrue);
      expect(decoded.isDefault, isTrue);
      expect(decoded.sortOrder, 7);
      expect(decoded.createdAt, now);
      expect(decoded.updatedAt, completedAt);
    });

    test('fromMap parses ISO8601 and DateTime values without Firebase', () {
      final decoded = TrackingItemModel.fromMap({
        'title': 'Jira, Worklog & Deadline',
        'category': AppConstants.categoryOpsDeadline,
        'description': 'Check Jira',
        'projectScope': 'ALL',
        'projectId': null,
        'mode': 'RECURRING_DAILY',
        'isCompletedPermanently': false,
        'completedAt': null,
        'integrationKey': 'JIRA',
        'picName': '',
        'isActive': true,
        'isDefault': true,
        'sortOrder': 6,
        'createdAt': now.toIso8601String(),
        'updatedAt': now,
      }, 'item_06');

      expect(decoded.id, 'item_06');
      expect(decoded.projectScope, ProjectScope.all);
      expect(decoded.mode, TrackingMode.recurringDaily);
      expect(decoded.integrationKey, AppConstants.integrationJira);
      expect(decoded.createdAt, now);
      expect(decoded.updatedAt, now);
    });
  });

  group('DailyUpdateLogModel', () {
    test('isValidNote rejects empty and whitespace-only strings', () {
      expect(DailyUpdateLogModel.isValidNote(''), isFalse);
      expect(DailyUpdateLogModel.isValidNote('   \n  '), isFalse);
      expect(DailyUpdateLogModel.isValidNote('\t\r\n '), isFalse);
      expect(DailyUpdateLogModel.isValidNote('Đã chốt API'), isTrue);
    });

    test('toMap and fromMap round-trip preserves status and optional fields', () {
      final updatedAt = DateTime(2026, 12, 18, 17, 15);
      final log = DailyUpdateLogModel(
        id: 'item_06_2026-12-18',
        itemId: 'item_06',
        date: '2026-12-18',
        status: TrafficLightStatus.yellow,
        note: 'Có 2 ticket sắp trễ hạn',
        linkUrl: 'https://jira.example.com/browse/SDS-12',
        lastNotifiedStatus: TrafficLightStatus.yellow,
        createdAt: now,
        updatedAt: updatedAt,
      );

      final map = log.toMap();
      expect(map['status'], 'YELLOW');
      expect(map['lastNotifiedStatus'], 'YELLOW');

      final decoded = DailyUpdateLogModel.fromMap(map, 'item_06_2026-12-18');
      expect(decoded.id, log.id);
      expect(decoded.itemId, log.itemId);
      expect(decoded.date, log.date);
      expect(decoded.status, TrafficLightStatus.yellow);
      expect(decoded.note, log.note);
      expect(decoded.linkUrl, log.linkUrl);
      expect(decoded.lastNotifiedStatus, TrafficLightStatus.yellow);
      expect(decoded.createdAt, now);
      expect(decoded.updatedAt, updatedAt);
    });
  });

  group('ScheduleConfigModel', () {
    test('defaults match working-day and reminder specifications', () {
      const config = ScheduleConfigModel();

      expect(config.id, 'default');
      expect(config.workingDays, [1, 2, 3, 4, 5]);
      expect(config.holidays, isEmpty);
      expect(config.morningReminderTime, '09:00');
      expect(config.eodReminderTime, '17:30');
      expect(config.weeklySummaryDay, 5);
      expect(config.weeklySummaryTime, '15:00');
      expect(config.telegramEnabled, isFalse);
      expect(config.telegramChatId, '');
      expect(config.notifyOnYellowRed, isTrue);
      expect(config.jiraEnabled, isFalse);
      expect(config.jiraBaseUrl, '');
      expect(config.jiraEmail, '');
      expect(config.jiraProjectKeys, isEmpty);
    });

    test('toMap and fromMap round-trip preserves all config fields', () {
      const config = ScheduleConfigModel(
        workingDays: [1, 2, 3, 4, 5],
        holidays: ['2026-12-25', '2027-01-01'],
        morningReminderTime: '08:45',
        eodReminderTime: '17:15',
        weeklySummaryDay: 5,
        weeklySummaryTime: '15:30',
        telegramEnabled: true,
        telegramChatId: '-100123456',
        notifyOnYellowRed: true,
        jiraEnabled: true,
        jiraBaseUrl: 'https://team.atlassian.net',
        jiraEmail: 'lead@company.com',
        jiraProjectKeys: ['MOB', 'CA'],
      );

      final map = config.toMap();
      final decoded = ScheduleConfigModel.fromMap(map, 'default');

      expect(decoded.id, 'default');
      expect(decoded.workingDays, [1, 2, 3, 4, 5]);
      expect(decoded.holidays, ['2026-12-25', '2027-01-01']);
      expect(decoded.morningReminderTime, '08:45');
      expect(decoded.eodReminderTime, '17:15');
      expect(decoded.weeklySummaryDay, 5);
      expect(decoded.weeklySummaryTime, '15:30');
      expect(decoded.telegramEnabled, isTrue);
      expect(decoded.telegramChatId, '-100123456');
      expect(decoded.notifyOnYellowRed, isTrue);
      expect(decoded.jiraEnabled, isTrue);
      expect(decoded.jiraBaseUrl, 'https://team.atlassian.net');
      expect(decoded.jiraEmail, 'lead@company.com');
      expect(decoded.jiraProjectKeys, ['MOB', 'CA']);
    });
  });

  group('JiraSummaryModel & JiraIssueItem', () {
    test('fromJiraJson parses Jira v3 issue payload cleanly', () {
      final issue = JiraIssueItem.fromJiraJson(
        {
          'key': 'MOB-101',
          'fields': {
            'summary': 'Fix SSL pinning crash',
            'status': {'name': 'Blocked'},
            'assignee': {'displayName': 'Minh'},
            'duedate': '2026-12-20',
          },
        },
        baseUrl: 'https://team.atlassian.net/',
      );

      expect(issue.key, 'MOB-101');
      expect(issue.summary, 'Fix SSL pinning crash');
      expect(issue.status, 'Blocked');
      expect(issue.assignee, 'Minh');
      expect(issue.dueDate, '2026-12-20');
      expect(issue.browseUrl, 'https://team.atlassian.net/browse/MOB-101');

      final summary = JiraSummaryModel(
        blockedCount: 1,
        dueSoonCount: 2,
        missingWorklogCount: 3,
        blockedIssues: [issue],
        dueSoonIssues: const [],
        missingWorklogIssues: const [],
        fetchedAt: now,
        errorMessage: null,
      );

      expect(summary.blockedCount, 1);
      expect(summary.dueSoonCount, 2);
      expect(summary.missingWorklogCount, 3);
      expect(summary.blockedIssues, hasLength(1));
      expect(summary.hasError, isFalse);
    });
  });
}
