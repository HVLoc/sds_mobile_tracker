import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/secure_storage_service.dart';
import '../../core/utils/working_day_helper.dart';
import '../../data/models/daily_update_log_model.dart';
import '../../data/models/jira_summary_model.dart';
import '../../data/models/project_model.dart';
import '../../data/models/schedule_config_model.dart';
import '../../data/models/tracking_item_model.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/jira_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/telegram_service.dart';
import '../shell/shell_controller.dart';

/// View-model wrapper pairing a [TrackingItemModel] with today's log,
/// computed carry-over overdue days, and optional resolved [ProjectModel].
class DailyChecklistDisplayItem {
  const DailyChecklistDisplayItem({
    required this.item,
    this.todayLog,
    required this.overdueDays,
    this.project,
  });

  final TrackingItemModel item;
  final DailyUpdateLogModel? todayLog;
  final int overdueDays;
  final ProjectModel? project;

  bool get isDoneToday => todayLog != null;
  bool get isOverdue => overdueDays > 0;
}

/// Controller for Tab 1 (Daily Checklist, Daily Update Gate, and Jira Card).
class DailyChecklistController extends GetxController
    with WidgetsBindingObserver {
  DailyChecklistController({
    ShellController? shellController,
    FirestoreService? firestoreService,
    NotificationService? notificationService,
    TelegramService? telegramService,
    JiraService? jiraService,
    SecureStorageService? secureStorageService,
    DateTime Function()? nowProvider,
  }) : _shellController = shellController ?? Get.find<ShellController>(),
       _firestoreService = firestoreService ?? Get.find<FirestoreService>(),
       _notificationService =
           notificationService ?? Get.find<NotificationService>(),
       _telegramService = telegramService ?? Get.find<TelegramService>(),
       _jiraService = jiraService ?? Get.find<JiraService>(),
       _secureStorageService =
           secureStorageService ?? Get.find<SecureStorageService>(),
       _nowProvider = nowProvider ?? DateTime.now;

  final ShellController _shellController;
  final FirestoreService _firestoreService;
  final NotificationService _notificationService;
  final TelegramService _telegramService;
  final JiraService _jiraService;
  final SecureStorageService _secureStorageService;
  final DateTime Function() _nowProvider;

  final RxBool isTodayWorkingDay = true.obs;
  final RxDouble weeklyCompliance = 100.0.obs;
  final Rx<JiraSummaryModel?> jiraSummary = Rx<JiraSummaryModel?>(null);
  final RxBool isLoadingJira = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxList<DailyChecklistDisplayItem> displayItems =
      <DailyChecklistDisplayItem>[].obs;
  final RxList<DailyUpdateLogModel> logs = <DailyUpdateLogModel>[].obs;

  StreamSubscription<List<DailyUpdateLogModel>>? _logsSub;
  final List<Worker> _workers = <Worker>[];
  String? _subscribedUid;
  bool _lastJiraEnabled = false;
  bool _hasLoadedInitialLogs = false;
  DateTime? _lastActiveDate;

  DateTime get today => WorkingDayHelper.dateOnly(_nowProvider());

  ScheduleConfigModel get scheduleConfig =>
      _shellController.scheduleConfig.value;

  int get totalCount => displayItems.length;

  int get doneCount => displayItems.where((item) => item.isDoneToday).length;

  List<DailyChecklistDisplayItem> get overdueItems =>
      displayItems.where((item) => item.isOverdue).toList();

  /// Groups non-overdue items by [AppConstants.categories], appending any
  /// custom categories afterward while omitting empty sections.
  Map<String, List<DailyChecklistDisplayItem>> get groupedCategoryItems {
    final nonOverdue = displayItems.where((item) => !item.isOverdue).toList();
    final byCategory = <String, List<DailyChecklistDisplayItem>>{};

    for (final entry in nonOverdue) {
      byCategory
          .putIfAbsent(entry.item.category, () => <DailyChecklistDisplayItem>[])
          .add(entry);
    }

    final ordered = <String, List<DailyChecklistDisplayItem>>{};
    for (final category in AppConstants.categories) {
      final list = byCategory.remove(category);
      if (list != null && list.isNotEmpty) {
        ordered[category] = list;
      }
    }
    for (final entry in byCategory.entries) {
      if (entry.value.isNotEmpty) {
        ordered[entry.key] = entry.value;
      }
    }
    return ordered;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _lastActiveDate = today;

    _workers.addAll(<Worker>[
      ever<User?>(_shellController.currentUser, _onUserChanged),
      ever<List<TrackingItemModel>>(_shellController.trackingItems, (_) {
        _recompute();
        if (_hasLoadedInitialLogs && _subscribedUid != null) {
          _rescheduleNotifications();
        }
      }),
      ever<List<ProjectModel>>(_shellController.projects, (_) => _recompute()),
      ever<ScheduleConfigModel>(_shellController.scheduleConfig, (config) {
        _recompute();
        _rescheduleNotifications();
        if (config.jiraEnabled && !_lastJiraEnabled) {
          refreshJiraSummary();
        } else if (!config.jiraEnabled) {
          jiraSummary.value = null;
        }
        _lastJiraEnabled = config.jiraEnabled;
      }),
      ever<List<DailyUpdateLogModel>>(logs, (_) => _recompute()),
    ]);

    _onUserChanged(_shellController.currentUser.value);
    _recompute();

    final config = _shellController.scheduleConfig.value;
    _lastJiraEnabled = config.jiraEnabled;
    if (config.jiraEnabled) {
      refreshJiraSummary();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      handleDayRolloverIfNeeded();
    }
  }

  /// Detects calendar day rollover on app resume, re-anchors the log stream,
  /// recomputes checklist state, and reschedules workday notifications.
  void handleDayRolloverIfNeeded() {
    final currentDate = today;
    if (_lastActiveDate == currentDate) {
      return;
    }
    _lastActiveDate = currentDate;
    final uid = _shellController.currentUser.value?.uid;
    if (uid != null && uid.isNotEmpty) {
      _subscribeLogsForUser(uid, forceResubscribe: true);
    }
    _recompute();
    _rescheduleNotifications();
  }

  void _onUserChanged(User? user) {
    if (user == null) {
      _subscribedUid = null;
      _hasLoadedInitialLogs = false;
      _logsSub?.cancel();
      _logsSub = null;
      logs.clear();
      jiraSummary.value = null;
      _recompute();
      return;
    }

    _subscribeLogsForUser(user.uid);
  }

  void _subscribeLogsForUser(String uid, {bool forceResubscribe = false}) {
    if (!forceResubscribe && _subscribedUid == uid) {
      return;
    }
    _subscribedUid = uid;
    _hasLoadedInitialLogs = false;
    _logsSub?.cancel();

    final nowDate = today;
    _lastActiveDate = nowDate;
    final startDate = nowDate.subtract(
      const Duration(days: AppConstants.maxCarryOverLookbackDays),
    );
    final startKey = WorkingDayHelper.formatDateKey(startDate);

    _logsSub = _firestoreService.watchLogsFrom(uid, startKey).listen((
      incomingLogs,
    ) {
      final isFirstLoad = !_hasLoadedInitialLogs;
      _hasLoadedInitialLogs = true;
      logs.assignAll(incomingLogs);
      if (isFirstLoad) {
        _rescheduleNotifications();
      }
    });
  }

  void _recompute() {
    final nowDate = today;
    final config = _shellController.scheduleConfig.value;
    final items = _shellController.trackingItems;
    final currentLogs = logs;

    isTodayWorkingDay.value = WorkingDayHelper.isWorkingDay(
      nowDate,
      config.workingDays,
      config.holidays,
    );

    displayItems.assignAll(
      buildDisplayItems(
        items: items,
        logs: currentLogs,
        projects: _shellController.projects,
        config: config,
        today: nowDate,
      ),
    );

    final weekWorkingDays = WorkingDayHelper.getWeekWorkingDays(
      referenceDate: nowDate,
      workingDays: config.workingDays,
      holidays: config.holidays,
      upToDate: true,
    );
    final loggedDatesByItemId = <String, Set<String>>{};
    for (final log in currentLogs) {
      loggedDatesByItemId
          .putIfAbsent(log.itemId, () => <String>{})
          .add(log.date);
    }
    final complianceTargets = items
        .map(
          (item) => ComplianceTargetItem(
            id: item.id,
            createdAt: item.createdAt,
            isActive: item.isActive,
            isCompletedPermanently: item.isCompletedPermanently,
            completedAt: item.completedAt,
            projectId: item.projectId,
            isAllScope: item.projectScope == ProjectScope.all,
          ),
        )
        .toList();

    weeklyCompliance.value = WorkingDayHelper.calculateComplianceScore(
      workingDaysInPeriod: weekWorkingDays,
      loggedDatesByItemId: loggedDatesByItemId,
      items: complianceTargets,
    );
  }

  /// Pure helper that filters active, non-completed items, computes carry-over
  /// overdue days, and sorts overdue items first (descending overdueDays, then
  /// sortOrder), followed by remaining items by sortOrder.
  static List<DailyChecklistDisplayItem> buildDisplayItems({
    required List<TrackingItemModel> items,
    required List<DailyUpdateLogModel> logs,
    required List<ProjectModel> projects,
    required ScheduleConfigModel config,
    required DateTime today,
  }) {
    final todayDate = WorkingDayHelper.dateOnly(today);
    final todayKey = WorkingDayHelper.formatDateKey(todayDate);

    final projectsById = <String, ProjectModel>{
      for (final project in projects) project.id: project,
    };

    final loggedDatesByItemId = <String, Set<String>>{};
    final todayLogsByItemId = <String, DailyUpdateLogModel>{};
    for (final log in logs) {
      loggedDatesByItemId
          .putIfAbsent(log.itemId, () => <String>{})
          .add(log.date);
      if (log.date == todayKey) {
        todayLogsByItemId[log.itemId] = log;
      }
    }

    final result = <DailyChecklistDisplayItem>[];
    for (final item in items) {
      if (!item.isActive) {
        continue;
      }
      if (item.mode == TrackingMode.untilDone && item.isCompletedPermanently) {
        continue;
      }

      final overdueDays = WorkingDayHelper.calculateOverdueDays(
        today: todayDate,
        itemCreatedAt: item.createdAt,
        loggedDateKeys: loggedDatesByItemId[item.id] ?? const <String>{},
        workingDays: config.workingDays,
        holidays: config.holidays,
        maxLookbackDays: AppConstants.maxCarryOverLookbackDays,
      );

      final project =
          item.projectScope == ProjectScope.specific && item.projectId != null
          ? projectsById[item.projectId!]
          : null;

      result.add(
        DailyChecklistDisplayItem(
          item: item,
          todayLog: todayLogsByItemId[item.id],
          overdueDays: overdueDays,
          project: project,
        ),
      );
    }

    result.sort((a, b) {
      final aOverdue = a.overdueDays > 0;
      final bOverdue = b.overdueDays > 0;
      if (aOverdue != bOverdue) {
        return aOverdue ? -1 : 1;
      }
      if (aOverdue && bOverdue) {
        final overdueCmp = b.overdueDays.compareTo(a.overdueDays);
        if (overdueCmp != 0) {
          return overdueCmp;
        }
      }
      final orderCmp = a.item.sortOrder.compareTo(b.item.sortOrder);
      if (orderCmp != 0) {
        return orderCmp;
      }
      return a.item.createdAt.compareTo(b.item.createdAt);
    });

    return result;
  }

  /// Validates and persists a daily update log for [item], cancels today's EOD
  /// reminder when all eligible items are logged, and dispatches a deduplicated
  /// Telegram alert on YELLOW/RED status.
  Future<bool> submitDailyUpdate({
    required TrackingItemModel item,
    required TrafficLightStatus status,
    required String note,
    String? linkUrl,
  }) async {
    if (!DailyUpdateLogModel.isValidNote(note) ||
        !DailyUpdateLogModel.isValidLinkUrl(linkUrl)) {
      return false;
    }

    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      return false;
    }

    isSubmitting.value = true;
    try {
      final now = _nowProvider();
      final todayDate = WorkingDayHelper.dateOnly(now);
      final todayKey = WorkingDayHelper.formatDateKey(todayDate);
      final logId = DailyUpdateLogModel.buildId(item.id, todayKey);

      DailyUpdateLogModel? existingTodayLog;
      for (final log in logs) {
        if (log.id == logId || (log.itemId == item.id && log.date == todayKey)) {
          existingTodayLog = log;
          break;
        }
      }

      final trimmedLink = linkUrl?.trim();
      final normalizedLink =
          (trimmedLink == null || trimmedLink.isEmpty) ? null : trimmedLink;

      final logToSave = DailyUpdateLogModel(
        id: logId,
        itemId: item.id,
        date: todayKey,
        status: status,
        note: note.trim(),
        linkUrl: normalizedLink,
        lastNotifiedStatus: existingTodayLog?.lastNotifiedStatus,
        createdAt: existingTodayLog?.createdAt ?? now,
        updatedAt: now,
      );

      await _firestoreService.saveDailyLog(uid, logToSave);
      _upsertLocalLog(logToSave);

      await checkAndCancelTodayEodReminder(referenceDate: todayDate);

      final config = _shellController.scheduleConfig.value;
      final isYellowOrRed =
          status == TrafficLightStatus.yellow ||
          status == TrafficLightStatus.red;
      final shouldNotifyTelegram =
          isYellowOrRed &&
          config.telegramEnabled &&
          config.notifyOnYellowRed &&
          config.telegramChatId.trim().isNotEmpty &&
          existingTodayLog?.lastNotifiedStatus != status;

      if (shouldNotifyTelegram) {
        final sent = await _telegramService.sendYellowRedAlert(
          item: item,
          log: logToSave,
          chatId: config.telegramChatId.trim(),
        );
        if (sent) {
          final notifiedLog = logToSave.copyWith(
            lastNotifiedStatus: status,
            updatedAt: _nowProvider(),
          );
          await _firestoreService.saveDailyLog(uid, notifiedLog);
          _upsertLocalLog(notifiedLog);
        }
      }

      return true;
    } catch (_) {
      if (Get.overlayContext != null) {
        Get.snackbar(
          'Lỗi lưu cập nhật',
          'Không thể lưu cập nhật. Vui lòng thử lại.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// Marks an `UNTIL_DONE` tracking item as permanently completed and re-checks
  /// whether today's EOD reminder can now be cancelled.
  Future<void> markUntilDoneCompleted(TrackingItemModel item) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      return;
    }

    final now = _nowProvider();
    final updatedItem = item.copyWith(
      isCompletedPermanently: true,
      completedAt: now,
      updatedAt: now,
    );
    await _firestoreService.saveTrackingItem(uid, updatedItem);
    await checkAndCancelTodayEodReminder(retiredItemId: updatedItem.id);
  }

  /// Returns `true` when there is at least one eligible item for today and all
  /// eligible items have been logged for [referenceDate] (defaults to [today]).
  bool isTodayAllDone({DateTime? referenceDate, String? retiredItemId}) {
    final targetDate = WorkingDayHelper.dateOnly(referenceDate ?? _nowProvider());
    final targetKey = WorkingDayHelper.formatDateKey(targetDate);
    final eligibleItems = _shellController.trackingItems.where(
      (entry) =>
          entry.id != retiredItemId &&
          entry.isActive &&
          !(entry.mode == TrackingMode.untilDone &&
              entry.isCompletedPermanently),
    );
    if (eligibleItems.isEmpty) {
      return false;
    }
    final loggedTodayItemIds = logs
        .where((log) => log.date == targetKey)
        .map((log) => log.itemId)
        .toSet();
    return eligibleItems.every(
      (entry) => loggedTodayItemIds.contains(entry.id),
    );
  }

  /// Cancels today's EOD reminder when all remaining eligible items are logged.
  Future<void> checkAndCancelTodayEodReminder({
    DateTime? referenceDate,
    String? retiredItemId,
  }) async {
    final targetDate = WorkingDayHelper.dateOnly(referenceDate ?? _nowProvider());
    if (!isTodayAllDone(
      referenceDate: targetDate,
      retiredItemId: retiredItemId,
    )) {
      return;
    }
    try {
      await _notificationService.cancelTodayEodReminder(targetDate);
    } on MissingPluginException {
      // Local notifications plugin may be unavailable in tests/unsupported targets.
    } on UnimplementedError {
      // Local notifications may be unsupported on current target.
    }
  }

  Future<void> _rescheduleNotifications() async {
    if (_subscribedUid == null) {
      return;
    }
    try {
      await _notificationService.rescheduleWorkdayNotifications(
        config: _shellController.scheduleConfig.value,
        isTodayAllDone: isTodayAllDone(),
        now: _nowProvider(),
      );
    } on MissingPluginException {
      // Local notifications plugin may be unavailable in tests/unsupported targets.
    } on UnimplementedError {
      // Local notifications scheduling may be unsupported on current target.
    }
  }

  /// Loads Jira API token from secure storage and fetches Jira health summary
  /// when Jira integration is enabled.
  Future<void> refreshJiraSummary() async {
    final config = _shellController.scheduleConfig.value;
    if (!config.jiraEnabled) {
      jiraSummary.value = null;
      return;
    }

    isLoadingJira.value = true;
    try {
      final token = await _secureStorageService.getJiraApiToken();
      if (token == null || token.trim().isEmpty) {
        jiraSummary.value = JiraSummaryModel(
          fetchedAt: _nowProvider(),
          errorMessage: 'Chưa cấu hình Jira API token trong Cài đặt.',
        );
        return;
      }

      final summary = await _jiraService.fetchSummary(
        baseUrl: config.jiraBaseUrl,
        email: config.jiraEmail,
        apiToken: token,
        projectKeys: config.jiraProjectKeys,
      );
      jiraSummary.value = summary;
    } finally {
      isLoadingJira.value = false;
    }
  }

  /// Builds a concise 3-line note snippet from [summary] for pre-filling
  /// the Daily Update Gate modal.
  static String formatJiraSummaryForNote(JiraSummaryModel summary) {
    final blockedKeys = summary.blockedIssues.take(3).map((e) => e.key).join(', ');
    final dueSoonKeys = summary.dueSoonIssues.take(3).map((e) => e.key).join(', ');
    final missingKeys = summary.missingWorklogIssues
        .take(3)
        .map((e) => e.key)
        .join(', ');

    final buffer = StringBuffer()
      ..writeln(
        'Đã chốt: Rà soát Jira (${summary.totalAttentionCount} issue cần chú ý)',
      )
      ..writeln(
        'Đang làm: Sắp đến hạn ${summary.dueSoonCount}${dueSoonKeys.isNotEmpty ? ' ($dueSoonKeys)' : ''}; Thiếu worklog ${summary.missingWorklogCount}${missingKeys.isNotEmpty ? ' ($missingKeys)' : ''}',
      )
      ..write(
        'Vướng mắc: Blocked ${summary.blockedCount}${blockedKeys.isNotEmpty ? ' ($blockedKeys)' : ''}',
      );
    return buffer.toString();
  }

  void _upsertLocalLog(DailyUpdateLogModel log) {
    final updated = List<DailyUpdateLogModel>.from(logs);
    final index = updated.indexWhere((entry) => entry.id == log.id);
    if (index >= 0) {
      updated[index] = log;
    } else {
      updated.add(log);
    }
    logs.assignAll(updated);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final worker in _workers) {
      worker.dispose();
    }
    _workers.clear();
    _logsSub?.cancel();
    super.onClose();
  }
}
