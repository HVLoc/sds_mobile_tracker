import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/constants/app_constants.dart';
import 'package:sds_mobile_tracker/core/services/secure_storage_service.dart';
import 'package:sds_mobile_tracker/data/models/daily_update_log_model.dart';
import 'package:sds_mobile_tracker/data/models/project_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';
import 'package:sds_mobile_tracker/data/services/jira_service.dart';
import 'package:sds_mobile_tracker/data/services/notification_service.dart';
import 'package:sds_mobile_tracker/data/services/telegram_service.dart';
import 'package:sds_mobile_tracker/modules/daily_checklist/daily_checklist_controller.dart';
import 'package:sds_mobile_tracker/modules/shell/shell_controller.dart';

class MockShellController extends GetxController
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

class MockUser extends Mock implements User {}

class MockFirestoreService extends Mock implements FirestoreService {}

class MockNotificationService extends Mock implements NotificationService {}

class MockTelegramService extends Mock implements TelegramService {}

class MockJiraService extends Mock implements JiraService {}

class MockSecureStorageService extends Mock implements SecureStorageService {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      DailyUpdateLogModel(
        id: 'fallback',
        itemId: 'item',
        date: '2026-12-18',
        status: TrafficLightStatus.green,
        note: 'note',
        createdAt: DateTime(2026, 12, 18),
        updatedAt: DateTime(2026, 12, 18),
      ),
    );
    registerFallbackValue(
      TrackingItemModel(
        id: 'fallback',
        title: 'Fallback',
        category: AppConstants.categoryOpsDeadline,
        description: '',
        createdAt: DateTime(2026, 12, 18),
        updatedAt: DateTime(2026, 12, 18),
      ),
    );
    registerFallbackValue(DateTime(2026, 12, 18));
    registerFallbackValue(const ScheduleConfigModel());
  });

  late MockShellController mockShell;
  late MockUser mockUser;
  late MockFirestoreService mockFirestore;
  late MockNotificationService mockNotification;
  late MockTelegramService mockTelegram;
  late MockJiraService mockJira;
  late MockSecureStorageService mockSecureStorage;

  // Friday, 2026-12-18
  final today = DateTime(2026, 12, 18, 10, 0);

  TrackingItemModel makeItem({
    required String id,
    required String title,
    int sortOrder = 0,
    bool isActive = true,
    TrackingMode mode = TrackingMode.recurringDaily,
    bool isCompletedPermanently = false,
    DateTime? createdAt,
  }) {
    final created = createdAt ?? DateTime(2026, 12, 14);
    return TrackingItemModel(
      id: id,
      title: title,
      category: AppConstants.categoryOpsDeadline,
      description: 'Desc $id',
      mode: mode,
      isCompletedPermanently: isCompletedPermanently,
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
    String note = 'Updated',
    TrafficLightStatus? lastNotifiedStatus,
  }) {
    return DailyUpdateLogModel(
      id: DailyUpdateLogModel.buildId(itemId, date),
      itemId: itemId,
      date: date,
      status: status,
      note: note,
      lastNotifiedStatus: lastNotifiedStatus,
      createdAt: today,
      updatedAt: today,
    );
  }

  setUp(() {
    Get.testMode = true;
    mockShell = MockShellController();
    mockUser = MockUser();
    mockFirestore = MockFirestoreService();
    mockNotification = MockNotificationService();
    mockTelegram = MockTelegramService();
    mockJira = MockJiraService();
    mockSecureStorage = MockSecureStorageService();

    when(() => mockUser.uid).thenReturn('uid_1');
    mockShell.currentUser.value = mockUser;
    mockShell.scheduleConfig.value = const ScheduleConfigModel();

    when(
      () => mockFirestore.saveDailyLog(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => mockFirestore.saveTrackingItem(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => mockFirestore.watchLogsFrom(any(), any()),
    ).thenAnswer((_) => const Stream<List<DailyUpdateLogModel>>.empty());
    when(
      () => mockNotification.cancelTodayEodReminder(any()),
    ).thenAnswer((_) async {});
    when(
      () => mockNotification.rescheduleWorkdayNotifications(
        config: any(named: 'config'),
        isTodayAllDone: any(named: 'isTodayAllDone'),
        now: any(named: 'now'),
      ),
    ).thenAnswer((_) async {});
  });

  tearDown(() {
    Get.reset();
  });

  DailyChecklistController createController() {
    return DailyChecklistController(
      shellController: mockShell,
      firestoreService: mockFirestore,
      notificationService: mockNotification,
      telegramService: mockTelegram,
      jiraService: mockJira,
      secureStorageService: mockSecureStorage,
      nowProvider: () => today,
    );
  }

  group('DailyChecklistController.buildDisplayItems', () {
    test(
      'pushes overdueDays > 0 items to top (descending overdueDays, then sortOrder) and excludes inactive & permanently completed UNTIL_DONE items',
      () {
        final itemLoggedToday = makeItem(
          id: 'item_logged',
          title: 'Logged Today',
          sortOrder: 1,
          createdAt: DateTime(2026, 12, 14),
        );
        final itemOverdue1 = makeItem(
          id: 'item_overdue_1',
          title: 'Overdue 1 Day',
          sortOrder: 2,
          createdAt: DateTime(2026, 12, 17), // Thu Dec 17 missed = 1
        );
        final itemOverdue3 = makeItem(
          id: 'item_overdue_3',
          title: 'Overdue 3 Days',
          sortOrder: 3,
          createdAt: DateTime(2026, 12, 15), // Tue, Wed, Thu missed = 3
        );
        final itemInactive = makeItem(
          id: 'item_inactive',
          title: 'Inactive',
          sortOrder: 0,
          isActive: false,
        );
        final itemUntilDoneCompleted = makeItem(
          id: 'item_until_done_completed',
          title: 'Done Forever',
          sortOrder: 0,
          mode: TrackingMode.untilDone,
          isCompletedPermanently: true,
        );
        final itemUntilDoneActive = makeItem(
          id: 'item_until_done_active',
          title: 'Still Active Until Done',
          sortOrder: 4,
          mode: TrackingMode.untilDone,
          isCompletedPermanently: false,
          createdAt: DateTime(2026, 12, 18), // created today -> 0 overdue
        );

        final logs = <DailyUpdateLogModel>[
          makeLog(itemId: 'item_logged', date: '2026-12-18'),
        ];

        final result = DailyChecklistController.buildDisplayItems(
          items: <TrackingItemModel>[
            itemLoggedToday,
            itemOverdue1,
            itemOverdue3,
            itemInactive,
            itemUntilDoneCompleted,
            itemUntilDoneActive,
          ],
          logs: logs,
          projects: const <ProjectModel>[],
          config: const ScheduleConfigModel(),
          today: today,
        );

        expect(
          result.map((e) => e.item.id).toList(),
          equals(<String>[
            'item_overdue_3',
            'item_overdue_1',
            'item_logged',
            'item_until_done_active',
          ]),
        );
        expect(result[0].overdueDays, 3);
        expect(result[1].overdueDays, 1);
        expect(result[2].overdueDays, 0);
        expect(result[2].todayLog, isNotNull);
        expect(result[3].overdueDays, 0);
      },
    );
  });

  group('DailyChecklistController.submitDailyUpdate', () {
    test(
      'rejects whitespace-only note (returns false, saveDailyLog not called)',
      () async {
        final item = makeItem(id: 'item_1', title: 'Item 1');
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item]);
        final controller = createController();

        final result = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.green,
          note: '   \n\t  ',
        );

        expect(result, isFalse);
        verifyNever(() => mockFirestore.saveDailyLog(any(), any()));
        verifyNever(() => mockNotification.cancelTodayEodReminder(any()));
      },
    );

    test(
      'calls cancelTodayEodReminder when last pending item for today is logged, and does NOT call it when other items remain unlogged',
      () async {
        final item1 = makeItem(id: 'item_1', title: 'Item 1', sortOrder: 1);
        final item2 = makeItem(id: 'item_2', title: 'Item 2', sortOrder: 2);
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item1, item2]);

        final controller = createController();

        // Log first item while item2 is still unlogged
        final firstResult = await controller.submitDailyUpdate(
          item: item1,
          status: TrafficLightStatus.green,
          note: 'Đã chốt: Xong phần 1',
        );

        expect(firstResult, isTrue);
        verifyNever(() => mockNotification.cancelTodayEodReminder(any()));

        // Log second (last) item
        final secondResult = await controller.submitDailyUpdate(
          item: item2,
          status: TrafficLightStatus.green,
          note: 'Đã chốt: Xong phần 2',
        );

        expect(secondResult, isTrue);
        verify(
          () => mockNotification.cancelTodayEodReminder(DateTime(2026, 12, 18)),
        ).called(1);
      },
    );

    test(
      'calls TelegramService.sendYellowRedAlert on new YELLOW/RED log and updates lastNotifiedStatus, and does NOT re-send when editing note of existing YELLOW log',
      () async {
        final item = makeItem(id: 'item_1', title: 'Item 1');
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item]);
        mockShell.scheduleConfig.value = const ScheduleConfigModel(
          telegramEnabled: true,
          notifyOnYellowRed: true,
          telegramChatId: '-100999',
        );

        when(
          () => mockTelegram.sendYellowRedAlert(
            item: any(named: 'item'),
            log: any(named: 'log'),
            chatId: any(named: 'chatId'),
          ),
        ).thenAnswer((_) async => true);

        final controller = createController();

        // First YELLOW submission -> sends Telegram alert and saves lastNotifiedStatus = yellow
        final firstResult = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.yellow,
          note: 'Vướng mắc: Chờ API',
        );

        expect(firstResult, isTrue);
        verify(
          () => mockTelegram.sendYellowRedAlert(
            item: item,
            log: any(named: 'log'),
            chatId: '-100999',
          ),
        ).called(1);

        final savedLogs = verify(
          () => mockFirestore.saveDailyLog('uid_1', captureAny()),
        ).captured.cast<DailyUpdateLogModel>();
        expect(savedLogs.length, 2);
        expect(savedLogs.last.lastNotifiedStatus, TrafficLightStatus.yellow);

        // Edit note while status stays YELLOW -> must NOT re-send Telegram alert
        final secondResult = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.yellow,
          note: 'Vướng mắc: Chờ API (cập nhật thêm chi tiết)',
        );

        expect(secondResult, isTrue);
        verifyNever(
          () => mockTelegram.sendYellowRedAlert(
            item: any(named: 'item'),
            log: any(named: 'log'),
            chatId: any(named: 'chatId'),
          ),
        );
      },
    );

    test(
      'rejects invalid linkUrl and note > 5000 chars',
      () async {
        final item = makeItem(id: 'item_1', title: 'Item 1');
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item]);
        final controller = createController();

        final badScheme = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.green,
          note: 'Valid note',
          linkUrl: 'ftp://example.com/file',
        );
        expect(badScheme, isFalse);

        final tooLongLink = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.green,
          note: 'Valid note',
          linkUrl: 'https://example.com/${'a' * 2000}',
        );
        expect(tooLongLink, isFalse);

        final tooLongNote = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.green,
          note: 'n' * 5001,
        );
        expect(tooLongNote, isFalse);

        verifyNever(() => mockFirestore.saveDailyLog(any(), any()));
      },
    );

    test(
      'survives MissingPluginException when cancelTodayEodReminder throws',
      () async {
        when(
          () => mockNotification.cancelTodayEodReminder(any()),
        ).thenThrow(MissingPluginException('no channel'));

        final item = makeItem(id: 'item_1', title: 'Item 1');
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item]);
        final controller = createController();

        final result = await controller.submitDailyUpdate(
          item: item,
          status: TrafficLightStatus.green,
          note: 'Đã chốt: Xong',
        );

        expect(result, isTrue);
        verify(() => mockFirestore.saveDailyLog('uid_1', any())).called(1);
      },
    );

    test(
      'markUntilDoneCompleted cancels today EOD reminder when completing last pending item',
      () async {
        final item1 = makeItem(id: 'item_1', title: 'Item 1');
        final item2 = makeItem(
          id: 'item_2',
          title: 'Until Done Item',
          mode: TrackingMode.untilDone,
        );
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item1, item2]);
        final controller = createController();
        controller.logs.assignAll(<DailyUpdateLogModel>[
          makeLog(itemId: 'item_1', date: '2026-12-18'),
        ]);

        await controller.markUntilDoneCompleted(item2);

        verify(() => mockFirestore.saveTrackingItem('uid_1', any())).called(1);
        verify(
          () => mockNotification.cancelTodayEodReminder(DateTime(2026, 12, 18)),
        ).called(1);
      },
    );

    test(
      'reschedules workday notifications on initial logs load and scheduleConfig update, and handles day rollover',
      () async {
        var currentNow = today;
        final item1 = makeItem(id: 'item_1', title: 'Item 1');
        mockShell.trackingItems.assignAll(<TrackingItemModel>[item1]);

        when(() => mockFirestore.watchLogsFrom('uid_1', any())).thenAnswer(
          (_) => Stream<List<DailyUpdateLogModel>>.value(<DailyUpdateLogModel>[
            makeLog(itemId: 'item_1', date: '2026-12-18'),
          ]),
        );

        final controller = DailyChecklistController(
          shellController: mockShell,
          firestoreService: mockFirestore,
          notificationService: mockNotification,
          telegramService: mockTelegram,
          jiraService: mockJira,
          secureStorageService: mockSecureStorage,
          nowProvider: () => currentNow,
        );
        controller.onInit();
        await Future<void>.delayed(Duration.zero);

        verify(
          () => mockNotification.rescheduleWorkdayNotifications(
            config: any(named: 'config'),
            isTodayAllDone: true,
            now: any(named: 'now'),
          ),
        ).called(1);

        // Update scheduleConfig -> triggers reschedule
        mockShell.scheduleConfig.value = const ScheduleConfigModel(
          morningReminderTime: '08:30',
        );
        await Future<void>.delayed(Duration.zero);

        verify(
          () => mockNotification.rescheduleWorkdayNotifications(
            config: any(named: 'config'),
            isTodayAllDone: true,
            now: any(named: 'now'),
          ),
        ).called(1);

        // Simulate midnight rollover to next day
        currentNow = DateTime(2026, 12, 19, 8, 0);
        controller.handleDayRolloverIfNeeded();
        await Future<void>.delayed(Duration.zero);

        verify(
          () => mockFirestore.watchLogsFrom('uid_1', any()),
        ).called(greaterThanOrEqualTo(2));

        controller.onClose();
      },
    );
  });
}
