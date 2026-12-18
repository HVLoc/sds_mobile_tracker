import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/services/secure_storage_service.dart';
import 'package:sds_mobile_tracker/core/theme/app_theme.dart';
import 'package:sds_mobile_tracker/data/models/jira_summary_model.dart';
import 'package:sds_mobile_tracker/data/models/project_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/services/auth_service.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';
import 'package:sds_mobile_tracker/data/services/jira_service.dart';
import 'package:sds_mobile_tracker/data/services/notification_service.dart';
import 'package:sds_mobile_tracker/data/services/telegram_service.dart';
import 'package:sds_mobile_tracker/modules/settings/settings_controller.dart';
import 'package:sds_mobile_tracker/modules/settings/settings_view.dart';
import 'package:sds_mobile_tracker/modules/shell/shell_controller.dart';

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

class _MockNotificationService extends Mock implements NotificationService {}

class _MockTelegramService extends Mock implements TelegramService {}

class _MockJiraService extends Mock implements JiraService {}

class _MockSecureStorageService extends Mock implements SecureStorageService {}

class _MockAuthService extends Mock implements AuthService {}

void main() {
  setUpAll(() {
    registerFallbackValue(const ScheduleConfigModel());
    registerFallbackValue(DateTime(2026, 12, 18));
  });

  late _MockShellController mockShell;
  late _MockUser mockUser;
  late _MockFirestoreService mockFirestore;
  late _MockNotificationService mockNotification;
  late _MockTelegramService mockTelegram;
  late _MockJiraService mockJira;
  late _MockSecureStorageService mockSecureStorage;
  late _MockAuthService mockAuth;

  final createdTime = DateTime(2026, 12, 1, 8, 0);
  final now = DateTime(2026, 12, 18, 10, 30);

  setUp(() {
    Get.testMode = true;
    mockShell = _MockShellController();
    mockUser = _MockUser();
    mockFirestore = _MockFirestoreService();
    mockNotification = _MockNotificationService();
    mockTelegram = _MockTelegramService();
    mockJira = _MockJiraService();
    mockSecureStorage = _MockSecureStorageService();
    mockAuth = _MockAuthService();

    when(() => mockUser.uid).thenReturn('uid_1');
    when(() => mockUser.email).thenReturn('lead@sds.vn');
    when(() => mockUser.displayName).thenReturn('Tech Lead');
    mockShell.currentUser.value = mockUser;
    mockShell.scheduleConfig.value = ScheduleConfigModel(
      createdAt: createdTime,
      updatedAt: createdTime,
    );

    when(
      () => mockSecureStorage.getTelegramBotToken(),
    ).thenAnswer((_) async => 'tg_secret_initial');
    when(
      () => mockSecureStorage.getJiraApiToken(),
    ).thenAnswer((_) async => 'jira_secret_initial');
    when(
      () => mockSecureStorage.setTelegramBotToken(any()),
    ).thenAnswer((_) async {});
    when(
      () => mockSecureStorage.setJiraApiToken(any()),
    ).thenAnswer((_) async {});
    when(
      () => mockFirestore.saveScheduleConfig(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => mockNotification.rescheduleWorkdayNotifications(
        config: any(named: 'config'),
        isTodayAllDone: any(named: 'isTodayAllDone'),
        now: any(named: 'now'),
      ),
    ).thenAnswer((_) async {});
    when(() => mockAuth.signOut()).thenAnswer((_) async {});
  });

  tearDown(() {
    Get.reset();
  });

  SettingsController createController({bool isTodayAllDone = false}) {
    return SettingsController(
      shellController: mockShell,
      firestoreService: mockFirestore,
      notificationService: mockNotification,
      telegramService: mockTelegram,
      jiraService: mockJira,
      secureStorageService: mockSecureStorage,
      authService: mockAuth,
      nowProvider: () => now,
      isTodayAllDoneProvider: () => isTodayAllDone,
    );
  }

  group('SettingsController initialization & schedule save', () {
    test(
      'syncs initial scheduleConfig and loads secrets from SecureStorageService',
      () async {
        mockShell.scheduleConfig.value = ScheduleConfigModel(
          workingDays: const [1, 3, 5],
          holidays: const ['2026-12-25'],
          morningReminderTime: '08:45',
          eodReminderTime: '17:15',
          weeklySummaryDay: DateTime.thursday,
          weeklySummaryTime: '16:00',
          telegramEnabled: true,
          telegramChatId: '-100111',
          notifyOnYellowRed: false,
          jiraEnabled: true,
          jiraBaseUrl: 'https://sds.atlassian.net',
          jiraEmail: 'lead@sds.vn',
          jiraProjectKeys: const ['SDS', 'CA'],
          createdAt: createdTime,
          updatedAt: createdTime,
        );

        final controller = createController();
        controller.onInit();
        await Future<void>.delayed(Duration.zero);

        expect(controller.workingDays, [1, 3, 5]);
        expect(controller.holidays, ['2026-12-25']);
        expect(controller.morningTime.value, '08:45');
        expect(controller.eodTime.value, '17:15');
        expect(controller.weeklyDay.value, DateTime.thursday);
        expect(controller.weeklyTime.value, '16:00');
        expect(controller.telegramEnabled.value, isTrue);
        expect(controller.telegramChatId.value, '-100111');
        expect(controller.notifyOnYellowRed.value, isFalse);
        expect(controller.telegramBotToken.value, 'tg_secret_initial');
        expect(controller.jiraEnabled.value, isTrue);
        expect(controller.jiraBaseUrl.value, 'https://sds.atlassian.net');
        expect(controller.jiraEmail.value, 'lead@sds.vn');
        expect(controller.jiraProjectKeys, ['SDS', 'CA']);
        expect(controller.jiraApiToken.value, 'jira_secret_initial');

        controller.onClose();
      },
    );

    test(
      'saveScheduleAndReschedule preserves createdAt, saves to Firestore, and reschedules 14-day notifications',
      () async {
        final controller = createController(isTodayAllDone: true);
        controller.onInit();

        final ok = await controller.saveScheduleAndReschedule(
          workingDays: const [5, 1, 3, 1],
          holidays: const ['2026-12-31', '2026-12-25', 'invalid-date'],
          morningTime: '08:30',
          eodTime: '18:00',
          weeklyDay: DateTime.friday,
          weeklyTime: '15:30',
        );

        expect(ok, isTrue);

        final savedCaptured = verify(
          () => mockFirestore.saveScheduleConfig('uid_1', captureAny()),
        ).captured;
        expect(savedCaptured, hasLength(1));
        final savedConfig = savedCaptured.single as ScheduleConfigModel;
        expect(savedConfig.workingDays, [1, 3, 5]);
        expect(savedConfig.holidays, ['2026-12-25', '2026-12-31']);
        expect(savedConfig.morningReminderTime, '08:30');
        expect(savedConfig.eodReminderTime, '18:00');
        expect(savedConfig.weeklySummaryDay, DateTime.friday);
        expect(savedConfig.weeklySummaryTime, '15:30');
        expect(savedConfig.createdAt, createdTime);
        expect(savedConfig.updatedAt, now);

        verify(
          () => mockNotification.rescheduleWorkdayNotifications(
            config: savedConfig,
            isTodayAllDone: true,
            now: now,
          ),
        ).called(1);

        controller.onClose();
      },
    );

    test(
      'saveScheduleAndReschedule rejects empty workingDays or malformed time',
      () async {
        final controller = createController();
        controller.onInit();

        final emptyDaysOk = await controller.saveScheduleAndReschedule(
          workingDays: const [],
          holidays: const [],
          morningTime: '09:00',
          eodTime: '17:30',
          weeklyDay: DateTime.friday,
          weeklyTime: '15:00',
        );
        expect(emptyDaysOk, isFalse);

        final badTimeOk = await controller.saveScheduleAndReschedule(
          workingDays: const [1, 2, 3, 4, 5],
          holidays: const [],
          morningTime: '25:99',
          eodTime: '17:30',
          weeklyDay: DateTime.friday,
          weeklyTime: '15:00',
        );
        expect(badTimeOk, isFalse);

        verifyNever(() => mockFirestore.saveScheduleConfig(any(), any()));
        verifyNever(
          () => mockNotification.rescheduleWorkdayNotifications(
            config: any(named: 'config'),
            isTodayAllDone: any(named: 'isTodayAllDone'),
            now: any(named: 'now'),
          ),
        );

        controller.onClose();
      },
    );
  });

  group('SettingsController Telegram & Jira secret isolation and tests', () {
    test(
      'saveTelegramConfig isolates botToken in SecureStorageService and omits secrets from Firestore payload',
      () async {
        final controller = createController();
        controller.onInit();

        const secretToken = '123456:SUPER_SECRET_BOT_TOKEN';
        final ok = await controller.saveTelegramConfig(
          enabled: true,
          chatId: ' -100987654321 ',
          notifyOnYellowRed: true,
          botToken: '  $secretToken  ',
        );

        expect(ok, isTrue);
        verify(
          () => mockSecureStorage.setTelegramBotToken(secretToken),
        ).called(1);
        expect(controller.telegramBotToken.value, secretToken);

        final captured = verify(
          () => mockFirestore.saveScheduleConfig('uid_1', captureAny()),
        ).captured;
        final savedConfig = captured.single as ScheduleConfigModel;
        expect(savedConfig.telegramEnabled, isTrue);
        expect(savedConfig.telegramChatId, '-100987654321');
        expect(savedConfig.notifyOnYellowRed, isTrue);
        expect(savedConfig.createdAt, createdTime);

        final map = savedConfig.toMap();
        expect(
          map.values.any((v) => v.toString().contains(secretToken)),
          isFalse,
        );
        expect(map.containsKey('botToken'), isFalse);
        expect(map.containsKey('telegramBotToken'), isFalse);

        controller.onClose();
      },
    );

    test(
      'testTelegramConnection delegates to TelegramService.sendMessage and records result',
      () async {
        when(
          () => mockTelegram.sendMessage(
            botToken: any(named: 'botToken'),
            chatId: any(named: 'chatId'),
            markdownText: any(named: 'markdownText'),
          ),
        ).thenAnswer((_) async => true);

        final controller = createController();
        controller.onInit();

        final ok = await controller.testTelegramConnection(
          botToken: ' tg_token_1 ',
          chatId: ' -100555 ',
        );

        expect(ok, isTrue);
        expect(controller.lastTelegramTestSuccess.value, isTrue);
        verify(
          () => mockTelegram.sendMessage(
            botToken: 'tg_token_1',
            chatId: '-100555',
            markdownText: any(named: 'markdownText'),
          ),
        ).called(1);

        controller.onClose();
      },
    );

    test(
      'saveJiraConfig isolates apiToken in SecureStorageService and omits secrets from Firestore payload',
      () async {
        final controller = createController();
        controller.onInit();

        const secretApiToken = 'ATATT3xFfGF0_JIRA_SECRET';
        final ok = await controller.saveJiraConfig(
          enabled: true,
          baseUrl: 'https://sds.atlassian.net///',
          email: 'lead@sds.vn',
          projectKeys: const ['SDS', 'CA', 'SDS', ' '],
          apiToken: ' $secretApiToken ',
        );

        expect(ok, isTrue);
        verify(
          () => mockSecureStorage.setJiraApiToken(secretApiToken),
        ).called(1);
        expect(controller.jiraApiToken.value, secretApiToken);

        final captured = verify(
          () => mockFirestore.saveScheduleConfig('uid_1', captureAny()),
        ).captured;
        final savedConfig = captured.single as ScheduleConfigModel;
        expect(savedConfig.jiraEnabled, isTrue);
        expect(savedConfig.jiraBaseUrl, 'https://sds.atlassian.net');
        expect(savedConfig.jiraEmail, 'lead@sds.vn');
        expect(savedConfig.jiraProjectKeys, ['SDS', 'CA']);
        expect(savedConfig.createdAt, createdTime);

        final map = savedConfig.toMap();
        expect(
          map.values.any((v) => v.toString().contains(secretApiToken)),
          isFalse,
        );
        expect(map.containsKey('apiToken'), isFalse);
        expect(map.containsKey('jiraApiToken'), isFalse);

        controller.onClose();
      },
    );

    test(
      'saveJiraConfig validates URL and email format before saving',
      () async {
        final controller = createController();
        controller.onInit();

        final badUrl = await controller.saveJiraConfig(
          enabled: true,
          baseUrl: 'ftp://invalid.example.com',
          email: 'lead@sds.vn',
          projectKeys: const ['SDS'],
          apiToken: 'token',
        );
        expect(badUrl, isFalse);

        final badEmail = await controller.saveJiraConfig(
          enabled: true,
          baseUrl: 'https://sds.atlassian.net',
          email: 'not-an-email',
          projectKeys: const ['SDS'],
          apiToken: 'token',
        );
        expect(badEmail, isFalse);

        verifyNever(() => mockSecureStorage.setJiraApiToken(any()));
        verifyNever(() => mockFirestore.saveScheduleConfig(any(), any()));

        controller.onClose();
      },
    );

    test(
      'testJiraConnection calls JiraService.fetchSummary and stores summary',
      () async {
        final expectedSummary = JiraSummaryModel(
          blockedCount: 2,
          dueSoonCount: 3,
          missingWorklogCount: 1,
          fetchedAt: now,
        );
        when(
          () => mockJira.fetchSummary(
            baseUrl: any(named: 'baseUrl'),
            email: any(named: 'email'),
            apiToken: any(named: 'apiToken'),
            projectKeys: any(named: 'projectKeys'),
          ),
        ).thenAnswer((_) async => expectedSummary);

        final controller = createController();
        controller.onInit();

        final result = await controller.testJiraConnection(
          baseUrl: 'https://sds.atlassian.net',
          email: 'lead@sds.vn',
          apiToken: 'jira_token_1',
          projectKeys: const ['SDS', 'CA'],
        );

        expect(result.blockedCount, 2);
        expect(result.dueSoonCount, 3);
        expect(result.missingWorklogCount, 1);
        expect(controller.lastJiraTestSummary.value, expectedSummary);
        verify(
          () => mockJira.fetchSummary(
            baseUrl: 'https://sds.atlassian.net',
            email: 'lead@sds.vn',
            apiToken: 'jira_token_1',
            projectKeys: const ['SDS', 'CA'],
          ),
        ).called(1);

        controller.onClose();
      },
    );

    test('signOut delegates to AuthService.signOut', () async {
      final controller = createController();
      controller.onInit();

      await controller.signOut();

      verify(() => mockAuth.signOut()).called(1);

      controller.onClose();
    });
  });

  group('SettingsView widget tests', () {
    testWidgets(
      'renders all 4 sections, saves schedule, tests Telegram/Jira, and confirms sign-out',
      (WidgetTester tester) async {
        when(
          () => mockTelegram.sendMessage(
            botToken: any(named: 'botToken'),
            chatId: any(named: 'chatId'),
            markdownText: any(named: 'markdownText'),
          ),
        ).thenAnswer((_) async => true);

        when(
          () => mockJira.fetchSummary(
            baseUrl: any(named: 'baseUrl'),
            email: any(named: 'email'),
            apiToken: any(named: 'apiToken'),
            projectKeys: any(named: 'projectKeys'),
          ),
        ).thenAnswer(
          (_) async => JiraSummaryModel(
            blockedCount: 1,
            dueSoonCount: 2,
            missingWorklogCount: 0,
            fetchedAt: now,
          ),
        );

        mockShell.scheduleConfig.value = ScheduleConfigModel(
          holidays: const ['2026-12-25'],
          telegramChatId: '-100123',
          jiraBaseUrl: 'https://sds.atlassian.net',
          jiraEmail: 'lead@sds.vn',
          jiraProjectKeys: const ['SDS'],
          createdAt: createdTime,
          updatedAt: createdTime,
        );

        final controller = createController();
        Get.put<SettingsController>(controller);

        await tester.pumpWidget(
          GetMaterialApp(
            theme: AppTheme.lightTheme,
            home: const SettingsView(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cài đặt'), findsOneWidget);
        expect(find.text('Lịch nhắc (Thứ 2–Thứ 6)'), findsOneWidget);
        expect(find.text('09:00'), findsOneWidget);
        expect(find.text('17:30'), findsOneWidget);
        expect(find.text('15:00'), findsOneWidget);
        expect(find.text('25/12/2026'), findsOneWidget);

        // Toggle T7 working day chip and save schedule.
        await tester.tap(find.text('T7'));
        await tester.pump();
        await tester.ensureVisible(find.text('Lưu lịch nhắc'));
        await tester.tap(find.text('Lưu lịch nhắc'));
        await tester.pumpAndSettle();

        verify(
          () => mockNotification.rescheduleWorkdayNotifications(
            config: any(named: 'config'),
            isTodayAllDone: false,
            now: now,
          ),
        ).called(1);

        // Test Telegram connection.
        ScaffoldMessenger.of(
          tester.element(find.byType(SettingsView)),
        ).clearSnackBars();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Gửi tin nhắn thử'));
        await tester.tap(find.text('Gửi tin nhắn thử'));
        await tester.pumpAndSettle();

        expect(find.text('Kết nối Telegram thành công.'), findsOneWidget);

        // Test Jira connection.
        ScaffoldMessenger.of(
          tester.element(find.byType(SettingsView)),
        ).clearSnackBars();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Kiểm tra kết nối'));
        await tester.tap(find.text('Kiểm tra kết nối'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Kết nối OK — Blocked: 1 • Sắp hạn: 2 • Thiếu worklog: 0',
          ),
          findsOneWidget,
        );

        // Account section and sign-out confirmation dialog.
        ScaffoldMessenger.of(
          tester.element(find.byType(SettingsView)),
        ).clearSnackBars();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Đăng xuất'));
        expect(find.text('Tech Lead'), findsOneWidget);
        expect(find.text('lead@sds.vn'), findsNWidgets(2));

        await tester.tap(find.text('Đăng xuất'));
        await tester.pumpAndSettle();
        expect(find.text('Xác nhận đăng xuất'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Đăng xuất'));
        await tester.pumpAndSettle();

        verify(() => mockAuth.signOut()).called(1);
      },
    );
  });
}
