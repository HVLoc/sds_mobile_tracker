import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/services/secure_storage_service.dart';
import 'package:sds_mobile_tracker/data/services/auth_service.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';
import 'package:sds_mobile_tracker/data/services/jira_service.dart';
import 'package:sds_mobile_tracker/data/services/notification_service.dart';
import 'package:sds_mobile_tracker/data/services/telegram_service.dart';
import 'package:sds_mobile_tracker/main.dart';
import 'package:sds_mobile_tracker/modules/shell/shell_controller.dart';
import 'package:sds_mobile_tracker/routes/app_routes.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockFirebaseFirestore extends Mock implements FirebaseFirestore {}

class _MockLocalNotifications extends Mock
    implements FlutterLocalNotificationsPlugin {}

void main() {
  late _MockFirebaseAuth mockFirebaseAuth;
  late _MockFirebaseFirestore mockFirestore;
  late _MockLocalNotifications mockLocalNotifications;

  setUp(() {
    Get.testMode = true;
    Get.reset();
    mockFirebaseAuth = _MockFirebaseAuth();
    mockFirestore = _MockFirebaseFirestore();
    mockLocalNotifications = _MockLocalNotifications();

    when(() => mockFirebaseAuth.currentUser).thenReturn(null);
    when(
      () => mockFirebaseAuth.authStateChanges(),
    ).thenAnswer((_) => const Stream<User?>.empty());

    Get.put<SecureStorageService>(SecureStorageService());
    Get.put<AuthService>(AuthService(auth: mockFirebaseAuth));
    Get.put<FirestoreService>(FirestoreService(firestore: mockFirestore));
    Get.put<NotificationService>(
      NotificationService(localNotifications: mockLocalNotifications),
    );
    Get.put<TelegramService>(TelegramService());
    Get.put<JiraService>(JiraService());
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('MyApp renders LoginView and toggles Sign In / Register mode', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(initialRoute: AppRoutes.login));
    await tester.pumpAndSettle();

    expect(find.text('SDS Mobile Tracker'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsNWidgets(2));
    expect(find.text('Đăng nhập với Google'), findsOneWidget);

    await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await tester.pumpAndSettle();

    expect(find.text('Tạo tài khoản'), findsOneWidget);
    expect(find.text('Họ và tên'), findsOneWidget);
  });

  testWidgets('MyApp renders ShellView with 4 tabs and routes notifications', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp(initialRoute: AppRoutes.shell));
    await tester.pumpAndSettle();

    expect(find.text('Hôm nay'), findsWidgets);
    expect(find.text('Quản lý'), findsWidgets);
    expect(find.text('Tổng kết'), findsWidgets);
    expect(find.text('Cài đặt'), findsWidgets);

    final shellController = Get.find<ShellController>();
    expect(shellController.currentIndex.value, 0);

    shellController.handleNotificationRoute('/weekly');
    await tester.pumpAndSettle();
    expect(shellController.currentIndex.value, 2);

    shellController.handleNotificationRoute('/daily');
    await tester.pumpAndSettle();
    expect(shellController.currentIndex.value, 0);
  });
}
