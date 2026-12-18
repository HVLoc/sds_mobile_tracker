import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/secure_storage_service.dart';
import '../../core/utils/working_day_helper.dart';
import '../../data/models/jira_summary_model.dart';
import '../../data/models/schedule_config_model.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/jira_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/telegram_service.dart';
import '../daily_checklist/daily_checklist_controller.dart';
import '../shell/shell_controller.dart';

/// Controller for Tab 4: Workday Reminder Schedule, Holidays, Telegram Bot,
/// Jira Cloud API integration, and Account Sign-Out.
class SettingsController extends GetxController {
  SettingsController({
    ShellController? shellController,
    FirestoreService? firestoreService,
    NotificationService? notificationService,
    TelegramService? telegramService,
    JiraService? jiraService,
    SecureStorageService? secureStorageService,
    AuthService? authService,
    DateTime Function()? nowProvider,
    bool Function()? isTodayAllDoneProvider,
  }) : _shellController = shellController ?? Get.find<ShellController>(),
       _firestoreService = firestoreService ?? Get.find<FirestoreService>(),
       _notificationService =
           notificationService ?? Get.find<NotificationService>(),
       _telegramService = telegramService ?? Get.find<TelegramService>(),
       _jiraService = jiraService ?? Get.find<JiraService>(),
       _secureStorageService =
           secureStorageService ?? Get.find<SecureStorageService>(),
       _authService = authService ?? Get.find<AuthService>(),
       _nowProvider = nowProvider ?? DateTime.now,
       _isTodayAllDoneProvider = isTodayAllDoneProvider;

  final ShellController _shellController;
  final FirestoreService _firestoreService;
  final NotificationService _notificationService;
  final TelegramService _telegramService;
  final JiraService _jiraService;
  final SecureStorageService _secureStorageService;
  final AuthService _authService;
  final DateTime Function() _nowProvider;
  final bool Function()? _isTodayAllDoneProvider;

  static final RegExp _timeHhMmPattern = RegExp(r'^\d{2}:\d{2}$');
  static final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _httpUrlPattern = RegExp(r'^https?://.+');
  static final RegExp _emailPattern = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  // Editable schedule state synced from ShellController.scheduleConfig.
  final RxList<int> workingDays = <int>[...AppConstants.defaultWorkingDays].obs;
  final RxList<String> holidays = <String>[].obs;
  final RxString morningTime = AppConstants.defaultMorningReminderTime.obs;
  final RxString eodTime = AppConstants.defaultEodReminderTime.obs;
  final RxInt weeklyDay = AppConstants.defaultWeeklySummaryDay.obs;
  final RxString weeklyTime = AppConstants.defaultWeeklySummaryTime.obs;

  // Editable Telegram state (botToken is stored only in SecureStorageService).
  final RxBool telegramEnabled = false.obs;
  final RxString telegramChatId = ''.obs;
  final RxBool notifyOnYellowRed = true.obs;
  final RxString telegramBotToken = ''.obs;

  // Editable Jira state (apiToken is stored only in SecureStorageService).
  final RxBool jiraEnabled = false.obs;
  final RxString jiraBaseUrl = ''.obs;
  final RxString jiraEmail = ''.obs;
  final RxList<String> jiraProjectKeys = <String>[].obs;
  final RxString jiraApiToken = ''.obs;

  // Operation status flags & diagnostics.
  final RxBool isSavingSchedule = false.obs;
  final RxBool isSavingTelegram = false.obs;
  final RxBool isTestingTelegram = false.obs;
  final RxBool isSavingJira = false.obs;
  final RxBool isTestingJira = false.obs;
  final RxBool isSigningOut = false.obs;
  final RxnBool lastTelegramTestSuccess = RxnBool();
  final Rxn<JiraSummaryModel> lastJiraTestSummary = Rxn<JiraSummaryModel>();
  final RxnString lastErrorMessage = RxnString();
  final RxInt configRevision = 0.obs;

  final List<Worker> _workers = <Worker>[];

  User? get currentUser => _shellController.currentUser.value;

  ScheduleConfigModel get scheduleConfig =>
      _shellController.scheduleConfig.value;

  @override
  void onInit() {
    super.onInit();
    _syncFromScheduleConfig(_shellController.scheduleConfig.value);

    _workers.addAll(<Worker>[
      ever<ScheduleConfigModel>(
        _shellController.scheduleConfig,
        _syncFromScheduleConfig,
      ),
      ever<User?>(_shellController.currentUser, (_) {
        loadSecrets();
      }),
    ]);

    loadSecrets();
  }

  /// Loads Telegram Bot Token and Jira API Token from [SecureStorageService].
  Future<void> loadSecrets() async {
    try {
      final results = await Future.wait<String?>(<Future<String?>>[
        _secureStorageService.getTelegramBotToken(),
        _secureStorageService.getJiraApiToken(),
      ]);
      telegramBotToken.value = (results[0] ?? '').trim();
      jiraApiToken.value = (results[1] ?? '').trim();
      configRevision.value++;
    } catch (_) {
      // Secure storage may be unavailable in widget tests or unsupported targets.
    }
  }

  /// Toggles an ISO weekday (`1..7`) in [workingDays], keeping at least one day.
  void toggleWorkingDay(int weekday) {
    if (weekday < DateTime.monday || weekday > DateTime.sunday) {
      return;
    }
    final next = List<int>.from(workingDays);
    if (next.contains(weekday)) {
      if (next.length <= 1) {
        return;
      }
      next.remove(weekday);
    } else {
      next.add(weekday);
    }
    next.sort();
    workingDays.assignAll(next);
  }

  /// Adds a holiday date (normalized to `yyyy-MM-dd`) if not already present.
  void addHoliday(DateTime date) {
    final key = WorkingDayHelper.formatDateKey(WorkingDayHelper.dateOnly(date));
    if (holidays.contains(key) || holidays.length >= 366) {
      return;
    }
    final next = <String>[...holidays, key]..sort();
    holidays.assignAll(next);
  }

  /// Removes a holiday `yyyy-MM-dd` key from [holidays].
  void removeHoliday(String dateKey) {
    holidays.remove(dateKey);
  }

  /// Parses comma-separated Jira project keys into a deduplicated list.
  static List<String> parseProjectKeys(String raw) {
    return raw
        .split(',')
        .map((key) => key.trim())
        .where((key) => key.isNotEmpty)
        .toSet()
        .toList();
  }

  /// Formats [keys] as a comma-separated string for text fields.
  static String formatProjectKeys(List<String> keys) => keys.join(', ');

  /// Validates and saves schedule settings to Firestore (preserving `createdAt`)
  /// and reschedules local 14-working-day notifications.
  Future<bool> saveScheduleAndReschedule({
    required List<int> workingDays,
    required List<String> holidays,
    required String morningTime,
    required String eodTime,
    required int weeklyDay,
    required String weeklyTime,
  }) async {
    lastErrorMessage.value = null;
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      lastErrorMessage.value = 'Phiên đăng nhập không hợp lệ.';
      return false;
    }

    final sanitizedDays =
        workingDays
            .where((d) => d >= DateTime.monday && d <= DateTime.sunday)
            .toSet()
            .toList()
          ..sort();
    if (sanitizedDays.isEmpty) {
      lastErrorMessage.value = 'Vui lòng chọn ít nhất 1 ngày làm việc.';
      return false;
    }

    final sanitizedHolidays =
        holidays
            .map((h) => h.trim())
            .where((h) => _dateKeyPattern.hasMatch(h))
            .toSet()
            .toList()
          ..sort();
    if (sanitizedHolidays.length > 366) {
      lastErrorMessage.value = 'Danh sách ngày nghỉ tối đa 366 ngày.';
      return false;
    }

    final cleanMorning = morningTime.trim();
    final cleanEod = eodTime.trim();
    final cleanWeeklyTime = weeklyTime.trim();
    if (!_isValidTimeHhMm(cleanMorning) ||
        !_isValidTimeHhMm(cleanEod) ||
        !_isValidTimeHhMm(cleanWeeklyTime)) {
      lastErrorMessage.value = 'Định dạng giờ nhắc không hợp lệ (HH:MM).';
      return false;
    }

    if (weeklyDay < DateTime.monday || weeklyDay > DateTime.sunday) {
      lastErrorMessage.value = 'Ngày tổng kết tuần không hợp lệ.';
      return false;
    }

    isSavingSchedule.value = true;
    try {
      final now = _nowProvider();
      final existing = _shellController.scheduleConfig.value;
      final updatedConfig = existing.copyWith(
        workingDays: sanitizedDays,
        holidays: sanitizedHolidays,
        morningReminderTime: cleanMorning,
        eodReminderTime: cleanEod,
        weeklySummaryDay: weeklyDay,
        weeklySummaryTime: cleanWeeklyTime,
        updatedAt: now,
      );

      await _firestoreService.saveScheduleConfig(uid, updatedConfig);
      _shellController.scheduleConfig.value = updatedConfig;

      try {
        await _notificationService.rescheduleWorkdayNotifications(
          config: updatedConfig,
          isTodayAllDone: _resolveIsTodayAllDone(),
          now: now,
        );
      } on MissingPluginException {
        // Local notifications plugin may be unavailable on web/desktop tests.
      } on UnimplementedError {
        // Local notifications scheduling may be unsupported on current target.
      }

      return true;
    } catch (e) {
      lastErrorMessage.value = e.toString();
      return false;
    } finally {
      isSavingSchedule.value = false;
    }
  }

  /// Stores [botToken] strictly in [SecureStorageService] and persists only
  /// non-secret Telegram fields to Firestore.
  Future<bool> saveTelegramConfig({
    required bool enabled,
    required String chatId,
    required bool notifyOnYellowRed,
    required String botToken,
  }) async {
    lastErrorMessage.value = null;
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      lastErrorMessage.value = 'Phiên đăng nhập không hợp lệ.';
      return false;
    }

    final cleanChatId = chatId.trim();
    final cleanToken = botToken.trim();
    if (cleanChatId.length > 100) {
      lastErrorMessage.value = 'Telegram Chat ID tối đa 100 ký tự.';
      return false;
    }

    isSavingTelegram.value = true;
    try {
      await _secureStorageService.setTelegramBotToken(cleanToken);
      telegramBotToken.value = cleanToken;

      final now = _nowProvider();
      final existing = _shellController.scheduleConfig.value;
      final updatedConfig = existing.copyWith(
        telegramEnabled: enabled,
        telegramChatId: cleanChatId,
        notifyOnYellowRed: notifyOnYellowRed,
        updatedAt: now,
      );

      await _firestoreService.saveScheduleConfig(uid, updatedConfig);
      _shellController.scheduleConfig.value = updatedConfig;
      return true;
    } catch (e) {
      lastErrorMessage.value = e.toString();
      return false;
    } finally {
      isSavingTelegram.value = false;
    }
  }

  /// Sends a test message using [TelegramService.sendMessage].
  Future<bool> testTelegramConnection({
    required String botToken,
    required String chatId,
  }) async {
    isTestingTelegram.value = true;
    try {
      final ok = await _telegramService.sendMessage(
        botToken: botToken.trim(),
        chatId: chatId.trim(),
        markdownText:
            '✅ *SDS Mobile Tracker*: Kiểm tra kết nối Telegram Bot thành công!',
      );
      lastTelegramTestSuccess.value = ok;
      return ok;
    } finally {
      isTestingTelegram.value = false;
    }
  }

  /// Stores [apiToken] strictly in [SecureStorageService] and persists only
  /// non-secret Jira fields to Firestore.
  Future<bool> saveJiraConfig({
    required bool enabled,
    required String baseUrl,
    required String email,
    required List<String> projectKeys,
    required String apiToken,
  }) async {
    lastErrorMessage.value = null;
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      lastErrorMessage.value = 'Phiên đăng nhập không hợp lệ.';
      return false;
    }

    final normalizedBaseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanEmail = email.trim();
    final cleanToken = apiToken.trim();
    final sanitizedKeys = projectKeys
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toSet()
        .toList();

    if (normalizedBaseUrl.isNotEmpty &&
        (!_httpUrlPattern.hasMatch(normalizedBaseUrl) ||
            normalizedBaseUrl.length > 500)) {
      lastErrorMessage.value =
          'Jira Base URL phải bắt đầu bằng http:// hoặc https:// (tối đa 500 ký tự).';
      return false;
    }
    if (cleanEmail.isNotEmpty &&
        (!_emailPattern.hasMatch(cleanEmail) || cleanEmail.length > 254)) {
      lastErrorMessage.value = 'Jira Email không hợp lệ.';
      return false;
    }
    if (sanitizedKeys.length > 50) {
      lastErrorMessage.value = 'Tối đa 50 Jira Project Keys.';
      return false;
    }

    isSavingJira.value = true;
    try {
      await _secureStorageService.setJiraApiToken(cleanToken);
      jiraApiToken.value = cleanToken;

      final now = _nowProvider();
      final existing = _shellController.scheduleConfig.value;
      final updatedConfig = existing.copyWith(
        jiraEnabled: enabled,
        jiraBaseUrl: normalizedBaseUrl,
        jiraEmail: cleanEmail,
        jiraProjectKeys: sanitizedKeys,
        updatedAt: now,
      );

      await _firestoreService.saveScheduleConfig(uid, updatedConfig);
      _shellController.scheduleConfig.value = updatedConfig;
      return true;
    } catch (e) {
      lastErrorMessage.value = e.toString();
      return false;
    } finally {
      isSavingJira.value = false;
    }
  }

  /// Queries Jira Cloud REST API v3 via [JiraService.fetchSummary] to verify
  /// credentials and project keys.
  Future<JiraSummaryModel> testJiraConnection({
    required String baseUrl,
    required String email,
    required String apiToken,
    required List<String> projectKeys,
  }) async {
    isTestingJira.value = true;
    try {
      final summary = await _jiraService.fetchSummary(
        baseUrl: baseUrl.trim(),
        email: email.trim(),
        apiToken: apiToken.trim(),
        projectKeys: projectKeys
            .map((k) => k.trim())
            .where((k) => k.isNotEmpty)
            .toList(),
      );
      lastJiraTestSummary.value = summary;
      return summary;
    } finally {
      isTestingJira.value = false;
    }
  }

  /// Signs the current user out via [AuthService.signOut].
  Future<void> signOut() async {
    lastErrorMessage.value = null;
    isSigningOut.value = true;
    try {
      await _authService.signOut();
    } catch (e) {
      lastErrorMessage.value = e.toString();
      if (Get.overlayContext != null) {
        Get.snackbar(
          'Đăng xuất thất bại',
          'Không thể đăng xuất. Vui lòng thử lại.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      isSigningOut.value = false;
    }
  }

  void _syncFromScheduleConfig(ScheduleConfigModel config) {
    final days = List<int>.from(config.workingDays)..sort();
    workingDays.assignAll(
      days.isEmpty ? AppConstants.defaultWorkingDays : days,
    );
    final sortedHolidays = List<String>.from(config.holidays)..sort();
    holidays.assignAll(sortedHolidays);
    morningTime.value = config.morningReminderTime;
    eodTime.value = config.eodReminderTime;
    weeklyDay.value = config.weeklySummaryDay;
    weeklyTime.value = config.weeklySummaryTime;

    telegramEnabled.value = config.telegramEnabled;
    telegramChatId.value = config.telegramChatId;
    notifyOnYellowRed.value = config.notifyOnYellowRed;

    jiraEnabled.value = config.jiraEnabled;
    jiraBaseUrl.value = config.jiraBaseUrl;
    jiraEmail.value = config.jiraEmail;
    jiraProjectKeys.assignAll(config.jiraProjectKeys);

    configRevision.value++;
  }

  bool _resolveIsTodayAllDone() {
    if (_isTodayAllDoneProvider != null) {
      return _isTodayAllDoneProvider();
    }
    if (Get.isRegistered<DailyChecklistController>()) {
      final daily = Get.find<DailyChecklistController>();
      return daily.totalCount > 0 && daily.doneCount >= daily.totalCount;
    }
    return false;
  }

  bool _isValidTimeHhMm(String value) {
    if (!_timeHhMmPattern.hasMatch(value)) {
      return false;
    }
    final parts = value.split(':');
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    return hour != null &&
        minute != null &&
        hour >= 0 &&
        hour <= 23 &&
        minute >= 0 &&
        minute <= 59;
  }

  @override
  void onClose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    _workers.clear();
    super.onClose();
  }
}
