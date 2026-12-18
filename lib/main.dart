import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'core/services/secure_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'data/services/auth_service.dart';
import 'data/services/firestore_service.dart';
import 'data/services/jira_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/telegram_service.dart';
import 'firebase_options.dart';
import 'modules/shell/shell_controller.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  tz.initializeTimeZones();
  await _initServices();

  final authService = Get.find<AuthService>();
  final initialRoute = authService.currentUser != null
      ? AppRoutes.shell
      : AppRoutes.login;

  runApp(MyApp(initialRoute: initialRoute));
}

Future<void> _initServices() async {
  Get.put<SecureStorageService>(SecureStorageService(), permanent: true);
  await Get.putAsync<AuthService>(() => AuthService().init(), permanent: true);

  final firestoreService = Get.put<FirestoreService>(
    FirestoreService(),
    permanent: true,
  );
  firestoreService.enableOfflinePersistence();

  await Get.putAsync<NotificationService>(
    () => NotificationService().init(onRouteTap: _handleNotificationRoute),
    permanent: true,
  );

  Get.put<TelegramService>(TelegramService(), permanent: true);
  Get.put<JiraService>(JiraService(), permanent: true);
}

void _handleNotificationRoute(String route) {
  if (Get.isRegistered<ShellController>()) {
    Get.find<ShellController>().handleNotificationRoute(route);
  }
}

/// Root GetX Material 3 application widget.
class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialRoute = AppRoutes.login});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'SDS Mobile Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      initialRoute: initialRoute,
      getPages: AppPages.pages,
    );
  }
}
