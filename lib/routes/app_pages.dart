import 'package:get/get.dart';

import '../modules/auth/auth_controller.dart';
import '../modules/auth/login_view.dart';
import '../modules/daily_checklist/daily_checklist_controller.dart';
import '../modules/items_manager/items_manager_controller.dart';
import '../modules/settings/settings_controller.dart';
import '../modules/shell/shell_controller.dart';
import '../modules/shell/shell_view.dart';
import '../modules/weekly_summary/weekly_summary_controller.dart';
import 'app_routes.dart';

/// GetX route definitions and dependency bindings.
abstract final class AppPages {
  static final List<GetPage<dynamic>> pages = <GetPage<dynamic>>[
    GetPage<dynamic>(
      name: AppRoutes.login,
      page: () => const LoginView(),
      binding: BindingsBuilder<AuthController>(() {
        Get.lazyPut<AuthController>(() => AuthController());
      }),
    ),
    GetPage<dynamic>(
      name: AppRoutes.shell,
      page: () => const ShellView(),
      binding: BindingsBuilder<ShellController>(() {
        Get.lazyPut<ShellController>(() => ShellController());
        Get.lazyPut<DailyChecklistController>(() => DailyChecklistController());
        Get.lazyPut<ItemsManagerController>(() => ItemsManagerController());
        Get.lazyPut<WeeklySummaryController>(() => WeeklySummaryController());
        Get.lazyPut<SettingsController>(() => SettingsController());
      }),
    ),
  ];
}
