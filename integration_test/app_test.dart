import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/services/secure_storage_service.dart';
import 'package:sds_mobile_tracker/data/models/daily_update_log_model.dart';
import 'package:sds_mobile_tracker/data/models/project_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/seed/default_seed_data.dart';
import 'package:sds_mobile_tracker/data/services/auth_service.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';
import 'package:sds_mobile_tracker/data/services/jira_service.dart';
import 'package:sds_mobile_tracker/data/services/notification_service.dart';
import 'package:sds_mobile_tracker/data/services/telegram_service.dart';
import 'package:sds_mobile_tracker/main.dart' as app;
import 'package:sds_mobile_tracker/routes/app_routes.dart';

class _MockAuthService extends GetxService with Mock implements AuthService {}

class _MockFirestoreService extends GetxService
    with Mock
    implements FirestoreService {}

class _MockNotificationService extends GetxService
    with Mock
    implements NotificationService {}

class _MockSecureStorageService extends GetxService
    with Mock
    implements SecureStorageService {}

class _MockTelegramService extends GetxService
    with Mock
    implements TelegramService {}

class _MockJiraService extends GetxService with Mock implements JiraService {}

class _MockUser extends Mock implements User {}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const ScheduleConfigModel());
    registerFallbackValue(
      DailyUpdateLogModel(
        id: 'fallback',
        itemId: 'item_1',
        date: '2026-12-18',
        status: TrafficLightStatus.green,
        note: 'fallback',
        createdAt: DateTime(2026, 12, 18),
        updatedAt: DateTime(2026, 12, 18),
      ),
    );
  });

  testWidgets('Real device bootstrap initializes Firebase & renders LoginView', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Verify Firebase & services registered without crashing on Android 15
    expect(Get.isRegistered<AuthService>(), isTrue);
    expect(Get.isRegistered<FirestoreService>(), isTrue);
    expect(Get.isRegistered<NotificationService>(), isTrue);

    // If unauthenticated, LoginView should render with Email & Google Sign-In
    if (Get.find<AuthService>().currentUser == null) {
      expect(find.text('Đăng nhập'), findsWidgets);
      expect(find.text('Đăng nhập với Google'), findsOneWidget);

      // Toggle to Register mode and verify name field appears
      await tester.tap(find.textContaining('Đăng ký'));
      await tester.pumpAndSettle();
      expect(find.text('Họ và tên'), findsOneWidget);
    }
  });

  testWidgets('4-tab ShellView & Daily Update Gate flow on real device', (
    tester,
  ) async {
    await Get.deleteAll(force: true);

    final mockAuth = _MockAuthService();
    final mockFirestore = _MockFirestoreService();
    final mockNotification = _MockNotificationService();
    final mockSecure = _MockSecureStorageService();
    final mockTelegram = _MockTelegramService();
    final mockJira = _MockJiraService();
    final mockUser = _MockUser();

    final now = DateTime.now();
    final projects = DefaultSeedData.defaultProjects(now);
    final items = DefaultSeedData.defaultItems(now);
    final logsController = StreamController<List<DailyUpdateLogModel>>.broadcast();
    final logs = <DailyUpdateLogModel>[];

    when(() => mockUser.uid).thenReturn('device_test_uid');
    when(() => mockUser.email).thenReturn('manager@sdsmobile.vn');
    when(() => mockUser.displayName).thenReturn('Mobile Manager');

    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockAuth.authStateChanges).thenAnswer(
      (_) => Stream<User?>.value(mockUser),
    );

    when(() => mockFirestore.ensureUserProfile(mockUser)).thenAnswer((_) async {});
    when(
      () => mockFirestore.seedDefaultDataIfEmpty('device_test_uid'),
    ).thenAnswer((_) async {});
    when(() => mockFirestore.watchProjects('device_test_uid')).thenAnswer(
      (_) => Stream<List<ProjectModel>>.value(projects),
    );
    when(() => mockFirestore.watchTrackingItems('device_test_uid')).thenAnswer(
      (_) => Stream<List<TrackingItemModel>>.value(items),
    );
    when(
      () => mockFirestore.watchScheduleConfig('device_test_uid'),
    ).thenAnswer(
      (_) => Stream<ScheduleConfigModel>.value(const ScheduleConfigModel()),
    );
    when(
      () => mockFirestore.watchLogsFrom('device_test_uid', any()),
    ).thenAnswer((_) async* {
      yield List<DailyUpdateLogModel>.from(logs);
      yield* logsController.stream;
    });
    when(
      () => mockFirestore.watchLogsInRange('device_test_uid', any(), any()),
    ).thenAnswer((_) => Stream<List<DailyUpdateLogModel>>.value(logs));
    when(
      () => mockFirestore.saveDailyLog('device_test_uid', any()),
    ).thenAnswer((invocation) async {
      final log = invocation.positionalArguments[1] as DailyUpdateLogModel;
      logs.removeWhere((e) => e.id == log.id);
      logs.add(log);
      logsController.add(List<DailyUpdateLogModel>.from(logs));
    });
    when(
      () => mockFirestore.saveFcmToken('device_test_uid', any()),
    ).thenAnswer((_) async {});

    when(() => mockNotification.consumePendingRoute()).thenReturn(null);
    when(() => mockNotification.requestPermissions()).thenAnswer((_) async {});
    when(() => mockNotification.getFcmToken()).thenAnswer((_) async => null);
    when(() => mockNotification.onTokenRefresh).thenAnswer(
      (_) => const Stream<String>.empty(),
    );
    when(
      () => mockNotification.rescheduleWorkdayNotifications(
        config: any(named: 'config'),
        isTodayAllDone: any(named: 'isTodayAllDone'),
        now: any(named: 'now'),
      ),
    ).thenAnswer((_) async {});
    when(() => mockNotification.cancelTodayEodReminder(any())).thenAnswer(
      (_) async {},
    );

    when(() => mockSecure.getTelegramBotToken()).thenAnswer((_) async => null);
    when(() => mockSecure.getJiraApiToken()).thenAnswer((_) async => null);

    Get.put<AuthService>(mockAuth, permanent: true);
    Get.put<FirestoreService>(mockFirestore, permanent: true);
    Get.put<NotificationService>(mockNotification, permanent: true);
    Get.put<SecureStorageService>(mockSecure, permanent: true);
    Get.put<TelegramService>(mockTelegram, permanent: true);
    Get.put<JiraService>(mockJira, permanent: true);

    await tester.pumpWidget(const app.MyApp(initialRoute: AppRoutes.shell));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // Tab 1: Daily Checklist shows seeded items
    expect(find.text('Hôm nay'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Audit code'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Audit code'), findsOneWidget);

    // Open Daily Update Gate modal for 'Audit code'
    await tester.tap(find.text('Audit code'));
    await tester.pumpAndSettle();

    // Daily Update Gate: cannot save empty note
    final saveLabel = find.text('Lưu cập nhật');
    expect(saveLabel, findsOneWidget);
    final saveBtnFinder = find.ancestor(
      of: saveLabel,
      matching: find.bySubtype<FilledButton>(),
    );
    expect(saveBtnFinder, findsOneWidget);
    expect(tester.widget<FilledButton>(saveBtnFinder).onPressed, isNull);

    // Type note and save
    await tester.enterText(
      find.byType(TextField).first,
      'Đã chốt review PR #12, không có blocker.',
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(saveBtnFinder).onPressed, isNotNull);

    await tester.ensureVisible(saveLabel);
    await tester.tap(saveLabel);
    await tester.pumpAndSettle();
    verify(() => mockFirestore.saveDailyLog('device_test_uid', any())).called(1);

    // Switch to Tab 2: Quản lý
    await tester.tap(find.text('Quản lý'));
    await tester.pumpAndSettle();
    expect(find.text('Hạng mục'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Dự án CA'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Dự án CA'), findsWidgets);

    // Switch to Tab 3: Tổng kết
    await tester.tap(find.text('Tổng kết'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Copy'), findsWidgets);

    // Switch to Tab 4: Cài đặt
    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Gửi tin nhắn thử'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Gửi tin nhắn thử'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kiểm tra kết nối'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Kiểm tra kết nối'), findsOneWidget);

    await logsController.close();
  });
}
