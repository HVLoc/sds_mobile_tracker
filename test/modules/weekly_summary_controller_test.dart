import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/constants/app_constants.dart';
import 'package:sds_mobile_tracker/core/services/secure_storage_service.dart';
import 'package:sds_mobile_tracker/core/theme/app_theme.dart';
import 'package:sds_mobile_tracker/data/models/daily_update_log_model.dart';
import 'package:sds_mobile_tracker/data/models/project_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';
import 'package:sds_mobile_tracker/data/services/telegram_service.dart';
import 'package:sds_mobile_tracker/modules/shell/shell_controller.dart';
import 'package:sds_mobile_tracker/modules/weekly_summary/weekly_summary_controller.dart';
import 'package:sds_mobile_tracker/modules/weekly_summary/weekly_summary_view.dart';

class _MockShellController extends GetxController
    with Mock
    implements ShellController {
  @override
  final Rxn<User> currentUser = Rxn<User>();

  @override
  final RxList<ProjectModel> projects = <ProjectModel>[].obs;

  @override
  final RxList<TrackingItemModel> trackingItems = <TrackingItemModel>[].obs;

  @override
  final Rx<ScheduleConfigModel> scheduleConfig =
      const ScheduleConfigModel().obs;
}

class _MockUser extends Mock implements User {}

class _MockFirestoreService extends Mock implements FirestoreService {}

class _MockTelegramService extends Mock implements TelegramService {}

class _MockSecureStorageService extends Mock implements SecureStorageService {}

void main() {
  late _MockShellController mockShell;
  late _MockUser mockUser;
  late _MockFirestoreService mockFirestore;
  late _MockTelegramService mockTelegram;
  late _MockSecureStorageService mockSecureStorage;

  // Friday, 2026-12-18 (current week Monday = 2026-12-14, Sunday = 2026-12-20)
  final today = DateTime(2026, 12, 18, 15, 0);

  ProjectModel makeProject({
    required String id,
    required String name,
    required String code,
    bool isActive = true,
  }) {
    return ProjectModel(
      id: id,
      name: name,
      code: code,
      isActive: isActive,
      createdAt: DateTime(2026, 12, 1),
    );
  }

  TrackingItemModel makeItem({
    required String id,
    required String title,
    ProjectScope projectScope = ProjectScope.all,
    String? projectId,
    TrackingMode mode = TrackingMode.recurringDaily,
    bool isCompletedPermanently = false,
    DateTime? completedAt,
    bool isActive = true,
    int sortOrder = 0,
    String picName = '',
    DateTime? createdAt,
  }) {
    final created = createdAt ?? DateTime(2026, 12, 1);
    return TrackingItemModel(
      id: id,
      title: title,
      category: AppConstants.categoryOpsDeadline,
      description: 'Desc $id',
      projectScope: projectScope,
      projectId: projectId,
      mode: mode,
      isCompletedPermanently: isCompletedPermanently,
      completedAt: completedAt,
      picName: picName,
      isActive: isActive,
      sortOrder: sortOrder,
      createdAt: created,
      updatedAt: created,
    );
  }

  DailyUpdateLogModel makeLog({
    required String itemId,
    required String date,
    TrafficLightStatus status = TrafficLightStatus.green,
    String note = 'Cập nhật tiến độ',
    String? linkUrl,
  }) {
    return DailyUpdateLogModel(
      id: DailyUpdateLogModel.buildId(itemId, date),
      itemId: itemId,
      date: date,
      status: status,
      note: note,
      linkUrl: linkUrl,
      createdAt: today,
      updatedAt: today,
    );
  }

  setUp(() {
    Get.testMode = true;
    mockShell = _MockShellController();
    mockUser = _MockUser();
    mockFirestore = _MockFirestoreService();
    mockTelegram = _MockTelegramService();
    mockSecureStorage = _MockSecureStorageService();

    when(() => mockUser.uid).thenReturn('uid_1');
    mockShell.currentUser.value = mockUser;
    mockShell.scheduleConfig.value = const ScheduleConfigModel();

    when(
      () => mockFirestore.watchLogsInRange(any(), any(), any()),
    ).thenAnswer((_) => const Stream<List<DailyUpdateLogModel>>.empty());
  });

  tearDown(() {
    Get.reset();
  });

  WeeklySummaryController createController({
    Future<void> Function(String text)? clipboardWriter,
    WeeklyFeedbackHandler? feedbackHandler,
  }) {
    return WeeklySummaryController(
      shellController: mockShell,
      firestoreService: mockFirestore,
      telegramService: mockTelegram,
      secureStorageService: mockSecureStorage,
      nowProvider: () => today,
      clipboardWriter: clipboardWriter,
      feedbackHandler: feedbackHandler,
    );
  }

  group('WeeklySummaryController week navigation & Firestore subscription', () {
    test('defaults to current week Monday, navigates weeks, and re-subscribes watchLogsInRange', () async {
      final currentWeekController =
          StreamController<List<DailyUpdateLogModel>>.broadcast();
      final prevWeekController =
          StreamController<List<DailyUpdateLogModel>>.broadcast();
      addTearDown(currentWeekController.close);
      addTearDown(prevWeekController.close);

      when(
        () => mockFirestore.watchLogsInRange('uid_1', '2026-12-14', '2026-12-20'),
      ).thenAnswer((_) => currentWeekController.stream);
      when(
        () => mockFirestore.watchLogsInRange('uid_1', '2026-12-07', '2026-12-13'),
      ).thenAnswer((_) => prevWeekController.stream);

      final controller = createController();
      controller.onInit();

      expect(controller.selectedWeekMonday.value, DateTime(2026, 12, 14));
      expect(controller.selectedWeekSunday, DateTime(2026, 12, 20));
      expect(controller.canGoNextWeek, isFalse);

      // nextWeek is a no-op when already on current week
      controller.nextWeek();
      expect(controller.selectedWeekMonday.value, DateTime(2026, 12, 14));

      verify(
        () => mockFirestore.watchLogsInRange('uid_1', '2026-12-14', '2026-12-20'),
      ).called(1);

      // Navigate to previous week
      controller.previousWeek();
      await Future<void>.delayed(Duration.zero);

      expect(controller.selectedWeekMonday.value, DateTime(2026, 12, 7));
      expect(controller.selectedWeekSunday, DateTime(2026, 12, 13));
      expect(controller.canGoNextWeek, isTrue);

      verify(
        () => mockFirestore.watchLogsInRange('uid_1', '2026-12-07', '2026-12-13'),
      ).called(1);

      prevWeekController.add(<DailyUpdateLogModel>[
        makeLog(itemId: 'item_1', date: '2026-12-09', note: 'Past week log'),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(controller.weekLogs, hasLength(1));

      // Navigate forward back to current week
      controller.nextWeek();
      await Future<void>.delayed(Duration.zero);

      expect(controller.selectedWeekMonday.value, DateTime(2026, 12, 14));
      expect(controller.canGoNextWeek, isFalse);
      verify(
        () => mockFirestore.watchLogsInRange('uid_1', '2026-12-14', '2026-12-20'),
      ).called(1);

      controller.onClose();
    });

    test('clears weekLogs when user signs out and re-subscribes on sign-in', () async {
      final logsStream = StreamController<List<DailyUpdateLogModel>>();
      addTearDown(logsStream.close);

      when(
        () => mockFirestore.watchLogsInRange('uid_1', '2026-12-14', '2026-12-20'),
      ).thenAnswer((_) => logsStream.stream);

      final controller = createController();
      controller.onInit();

      logsStream.add(<DailyUpdateLogModel>[
        makeLog(itemId: 'item_1', date: '2026-12-18'),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(controller.weekLogs, hasLength(1));

      mockShell.currentUser.value = null;
      await Future<void>.delayed(Duration.zero);
      expect(controller.weekLogs, isEmpty);

      controller.onClose();
    });
  });

  group('WeeklySummaryController compliance, highlights, and item summaries', () {
    test('computes overallCompliance and projectCompliances accurately', () {
      // 2 working days in current week with Wed-Fri as holidays -> Mon 14, Tue 15
      mockShell.scheduleConfig.value = const ScheduleConfigModel(
        holidays: <String>['2026-12-16', '2026-12-17', '2026-12-18'],
      );
      mockShell.projects.assignAll(<ProjectModel>[
        makeProject(id: 'proj_a', name: 'Super APP', code: 'SUPERAPP'),
        makeProject(id: 'proj_b', name: 'CA', code: 'CA'),
        makeProject(id: 'proj_inactive', name: 'Old', code: 'OLD', isActive: false),
      ]);
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(id: 'all_1', title: 'All Scope Item', sortOrder: 1),
        makeItem(
          id: 'spec_a',
          title: 'SuperApp Specific',
          projectScope: ProjectScope.specific,
          projectId: 'proj_a',
          sortOrder: 2,
        ),
        makeItem(
          id: 'spec_b',
          title: 'CA Specific',
          projectScope: ProjectScope.specific,
          projectId: 'proj_b',
          sortOrder: 3,
        ),
      ]);

      final controller = createController();
      controller.onInit();

      // Working days: Mon 14, Tue 15 (2 days)
      // all_1 logged 2/2 (100%)
      // spec_a logged 1/2 (50%)
      // spec_b logged 0/2 (0%)
      // Overall: 3/6 = 50.0%
      // proj_a (all_1 + spec_a): 3/4 = 75.0%
      // proj_b (all_1 + spec_b): 2/4 = 50.0%
      controller.weekLogs.assignAll(<DailyUpdateLogModel>[
        makeLog(itemId: 'all_1', date: '2026-12-14'),
        makeLog(itemId: 'all_1', date: '2026-12-15'),
        makeLog(itemId: 'spec_a', date: '2026-12-14'),
      ]);

      expect(controller.overallCompliance, closeTo(50.0, 0.01));

      final projectScores = controller.projectCompliances;
      expect(projectScores, hasLength(2));
      expect(projectScores[0].project.id, 'proj_a');
      expect(projectScores[0].compliance, closeTo(75.0, 0.01));
      expect(projectScores[1].project.id, 'proj_b');
      expect(projectScores[1].compliance, closeTo(50.0, 0.01));

      controller.onClose();
    });

    test('computes yellowRedHighlights (RED first, then YELLOW, chronological) and chronological itemSummaries', () {
      mockShell.scheduleConfig.value = const ScheduleConfigModel(
        holidays: <String>['2026-12-16', '2026-12-17', '2026-12-18'],
      );
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(id: 'item_1', title: 'Crashlytics', sortOrder: 1, picName: 'Minh'),
        makeItem(id: 'item_2', title: 'Release CA', sortOrder: 2, picName: 'An'),
        makeItem(
          id: 'item_inactive',
          title: 'Inactive',
          isActive: false,
          sortOrder: 3,
        ),
        makeItem(
          id: 'item_done_prev',
          title: 'Completed Last Week',
          mode: TrackingMode.untilDone,
          isCompletedPermanently: true,
          completedAt: DateTime(2026, 12, 11),
          sortOrder: 4,
        ),
      ]);

      final controller = createController();
      controller.onInit();

      // Intentionally provide logs out of chronological order
      controller.weekLogs.assignAll(<DailyUpdateLogModel>[
        makeLog(
          itemId: 'item_1',
          date: '2026-12-15',
          status: TrafficLightStatus.yellow,
          note: 'Crash rate 98.7%',
        ),
        makeLog(
          itemId: 'item_1',
          date: '2026-12-14',
          status: TrafficLightStatus.green,
          note: 'Ổn định',
        ),
        makeLog(
          itemId: 'item_2',
          date: '2026-12-14',
          status: TrafficLightStatus.red,
          note: 'Blocked Apple review',
        ),
      ]);

      final highlights = controller.yellowRedHighlights;
      expect(highlights, hasLength(2));
      expect(highlights[0].log.status, TrafficLightStatus.red);
      expect(highlights[0].item.id, 'item_2');
      expect(highlights[1].log.status, TrafficLightStatus.yellow);
      expect(highlights[1].item.id, 'item_1');

      final summaries = controller.itemSummaries;
      expect(summaries.map((e) => e.item.id).toList(), <String>['item_1', 'item_2']);
      expect(summaries[0].compliance, closeTo(100.0, 0.01));
      expect(
        summaries[0].logs.map((e) => e.date).toList(),
        <String>['2026-12-14', '2026-12-15'],
      );
      expect(summaries[1].compliance, closeTo(50.0, 0.01));

      controller.onClose();
    });
  });

  group('WeeklySummaryController Markdown & Telegram export', () {
    test('buildMarkdownReport & copyMarkdownReport format report and write to clipboard', () async {
      mockShell.scheduleConfig.value = const ScheduleConfigModel(
        holidays: <String>['2026-12-16', '2026-12-17', '2026-12-18'],
      );
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(id: 'item_1', title: 'Sprint Jira Cleanup', sortOrder: 1),
        makeItem(id: 'item_2', title: 'Release Build 2.4.0', sortOrder: 2),
      ]);

      String? copiedText;
      String? feedbackTitle;
      final controller = createController(
        clipboardWriter: (text) async {
          copiedText = text;
        },
        feedbackHandler: (title, message, {isError = false}) {
          feedbackTitle = title;
        },
      );
      controller.onInit();

      controller.weekLogs.assignAll(<DailyUpdateLogModel>[
        makeLog(
          itemId: 'item_1',
          date: '2026-12-14',
          status: TrafficLightStatus.green,
          note: 'Tickets synced',
        ),
        makeLog(
          itemId: 'item_2',
          date: '2026-12-15',
          status: TrafficLightStatus.red,
          note: 'Waiting QA sign-off',
        ),
      ]);

      final markdown = controller.buildMarkdownReport();
      expect(markdown, contains('2026-12-14 → 2026-12-20'));
      expect(markdown, contains('50.0%'));
      expect(markdown, contains('Sprint Jira Cleanup'));
      expect(markdown, contains('Release Build 2.4.0'));
      expect(markdown, contains('Waiting QA sign-off'));
      expect(markdown, contains('RED'));

      await controller.copyMarkdownReport();
      expect(copiedText, markdown);
      expect(feedbackTitle, 'Đã sao chép');

      controller.onClose();
    });

    test('sendWeeklyReportToTelegram validates config/token and calls TelegramService.sendMessage', () async {
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(id: 'item_1', title: 'Sprint Jira Cleanup'),
      ]);

      final feedbacks = <({String title, bool isError})>[];
      final controller = createController(
        feedbackHandler: (title, message, {isError = false}) {
          feedbacks.add((title: title, isError: isError));
        },
      );
      controller.onInit();

      // 1. Disabled in config
      mockShell.scheduleConfig.value = const ScheduleConfigModel(
        telegramEnabled: false,
      );
      expect(await controller.sendWeeklyReportToTelegram(), isFalse);
      expect(feedbacks.last.isError, isTrue);

      // 2. Missing chatId
      mockShell.scheduleConfig.value = const ScheduleConfigModel(
        telegramEnabled: true,
        telegramChatId: '   ',
      );
      expect(await controller.sendWeeklyReportToTelegram(), isFalse);
      expect(feedbacks.last.isError, isTrue);

      // 3. Missing botToken in SecureStorage
      mockShell.scheduleConfig.value = const ScheduleConfigModel(
        telegramEnabled: true,
        telegramChatId: '-100999',
      );
      when(() => mockSecureStorage.getTelegramBotToken())
          .thenAnswer((_) async => null);
      expect(await controller.sendWeeklyReportToTelegram(), isFalse);
      expect(feedbacks.last.isError, isTrue);

      // 4. Valid config + token -> sends formatted markdown
      when(() => mockSecureStorage.getTelegramBotToken())
          .thenAnswer((_) async => 'bot-secret-token');
      when(
        () => mockTelegram.sendMessage(
          botToken: 'bot-secret-token',
          chatId: '-100999',
          markdownText: any(named: 'markdownText'),
        ),
      ).thenAnswer((_) async => true);

      final result = await controller.sendWeeklyReportToTelegram();
      expect(result, isTrue);
      expect(feedbacks.last.isError, isFalse);
      expect(feedbacks.last.title, 'Đã gửi Telegram');

      verify(
        () => mockTelegram.sendMessage(
          botToken: 'bot-secret-token',
          chatId: '-100999',
          markdownText: any(
            named: 'markdownText',
            that: contains('Sprint Jira Cleanup'),
          ),
        ),
      ).called(1);

      controller.onClose();
    });
  });

  group('WeeklySummaryView widget', () {
    testWidgets('renders week selector, compliance, highlights, item details, and action buttons', (
      WidgetTester tester,
    ) async {
      mockShell.projects.assignAll(<ProjectModel>[
        makeProject(id: 'proj_1', name: 'Super APP', code: 'SUPERAPP'),
      ]);
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(
          id: 'item_1',
          title: 'Kiểm tra Crashlytics',
          projectScope: ProjectScope.specific,
          projectId: 'proj_1',
          picName: 'Lộc',
        ),
      ]);

      final controller = createController();
      Get.put<WeeklySummaryController>(controller);

      controller.weekLogs.assignAll(<DailyUpdateLogModel>[
        makeLog(
          itemId: 'item_1',
          date: '2026-12-16',
          status: TrafficLightStatus.yellow,
          note: 'Crash tăng nhẹ ở iOS 18',
        ),
      ]);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const WeeklySummaryView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tổng kết'), findsOneWidget);
      expect(find.text('Tuần 14/12 – 20/12'), findsOneWidget);
      expect(find.text('SUPERAPP'), findsWidgets);
      expect(find.text('Copy báo cáo (Markdown)'), findsOneWidget);
      expect(find.text('Gửi Telegram'), findsOneWidget);
      expect(find.text('Cần chú ý (Vàng / Đỏ) (1)'), findsOneWidget);
      expect(find.text('Crash tăng nhẹ ở iOS 18'), findsOneWidget);
      expect(find.text('Chi tiết theo hạng mục (1)'), findsOneWidget);
      expect(find.text('Kiểm tra Crashlytics'), findsNWidgets(2));

      // Expand item summary card to verify chronological daily log appears
      expect(find.text('16/12/2026'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 cập nhật'));
      await tester.pumpAndSettle();
      expect(find.text('16/12/2026'), findsNWidgets(2));

      // Navigate back up to previous week via header chevron
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tuần trước'));
      await tester.pumpAndSettle();
      expect(find.text('Tuần 07/12 – 13/12'), findsOneWidget);
    });
  });
}
