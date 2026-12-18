import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/services/secure_storage_service.dart';
import '../../core/utils/report_formatter.dart';
import '../../core/utils/working_day_helper.dart';
import '../../data/models/daily_update_log_model.dart';
import '../../data/models/project_model.dart';
import '../../data/models/tracking_item_model.dart';
import '../../data/services/firestore_service.dart';
import '../../data/services/telegram_service.dart';
import '../shell/shell_controller.dart';

typedef WeeklyFeedbackHandler =
    void Function(String title, String message, {bool isError});

/// Controller for Tab 3: Weekly Summary, Compliance Score, Yellow/Red
/// highlights, and Markdown/Telegram report export.
class WeeklySummaryController extends GetxController {
  WeeklySummaryController({
    ShellController? shellController,
    FirestoreService? firestoreService,
    TelegramService? telegramService,
    SecureStorageService? secureStorageService,
    DateTime Function()? nowProvider,
    Future<void> Function(String text)? clipboardWriter,
    WeeklyFeedbackHandler? feedbackHandler,
  }) : _shellController = shellController ?? Get.find<ShellController>(),
       _firestoreService = firestoreService ?? Get.find<FirestoreService>(),
       _telegramService = telegramService ?? Get.find<TelegramService>(),
       _secureStorageService =
           secureStorageService ?? Get.find<SecureStorageService>(),
       _nowProvider = nowProvider ?? DateTime.now,
       _clipboardWriter = clipboardWriter ?? _defaultClipboardWriter,
       _feedbackHandler = feedbackHandler ?? _defaultFeedbackHandler;

  final ShellController _shellController;
  final FirestoreService _firestoreService;
  final TelegramService _telegramService;
  final SecureStorageService _secureStorageService;
  final DateTime Function() _nowProvider;
  final Future<void> Function(String text) _clipboardWriter;
  final WeeklyFeedbackHandler _feedbackHandler;

  late final Rx<DateTime> selectedWeekMonday = mondayOf(_nowProvider()).obs;
  final RxList<DailyUpdateLogModel> weekLogs = <DailyUpdateLogModel>[].obs;
  final RxBool isSendingTelegram = false.obs;

  StreamSubscription<List<DailyUpdateLogModel>>? _logsSub;
  final List<Worker> _workers = <Worker>[];
  String? _subscribedUid;
  String? _subscribedStartKey;

  /// Normalizes [date] to the Monday (00:00) of its ISO week.
  static DateTime mondayOf(DateTime date) {
    final normalized = WorkingDayHelper.dateOnly(date);
    return normalized.subtract(
      Duration(days: normalized.weekday - DateTime.monday),
    );
  }

  DateTime get currentWeekMonday => mondayOf(_nowProvider());

  DateTime get selectedWeekSunday =>
      selectedWeekMonday.value.add(const Duration(days: 6));

  bool get canGoNextWeek =>
      selectedWeekMonday.value.isBefore(currentWeekMonday);

  List<TrackingItemModel> get allItems => _shellController.trackingItems;

  List<ProjectModel> get allProjects => _shellController.projects;

  /// Moves [selectedWeekMonday] back by 7 days.
  void previousWeek() {
    selectedWeekMonday.value = selectedWeekMonday.value.subtract(
      const Duration(days: 7),
    );
  }

  /// Advances [selectedWeekMonday] forward by 7 days when [canGoNextWeek] is true.
  void nextWeek() {
    if (!canGoNextWeek) {
      return;
    }
    final next = selectedWeekMonday.value.add(const Duration(days: 7));
    selectedWeekMonday.value =
        next.isAfter(currentWeekMonday) ? currentWeekMonday : next;
  }

  /// Overall compliance score (`0.0`..`100.0`) across eligible items for the
  /// selected week.
  double get overallCompliance {
    return WorkingDayHelper.calculateComplianceScore(
      workingDaysInPeriod: _workingDaysForSelectedWeek(),
      loggedDatesByItemId: _loggedDatesByItemId(),
      items: _toComplianceTargets(_relevantItemsForWeek()),
    );
  }

  /// Compliance score per active project, combining `ALL`-scoped items and
  /// items specifically scoped to each project.
  List<({ProjectModel project, double compliance})> get projectCompliances {
    final workingDays = _workingDaysForSelectedWeek();
    final loggedDates = _loggedDatesByItemId();
    final items = _relevantItemsForWeek();

    return _shellController.projects
        .where((project) => project.isActive)
        .map((project) {
          final scopedItems = items
              .where(
                (item) =>
                    item.projectScope == ProjectScope.all ||
                    item.projectId == project.id,
              )
              .toList();
          final score = WorkingDayHelper.calculateComplianceScore(
            workingDaysInPeriod: workingDays,
            loggedDatesByItemId: loggedDates,
            items: _toComplianceTargets(scopedItems),
          );
          return (project: project, compliance: score);
        })
        .toList();
  }

  /// Per-item weekly compliance and chronological daily update logs.
  List<({TrackingItemModel item, double compliance, List<DailyUpdateLogModel> logs})>
  get itemSummaries {
    final workingDays = _workingDaysForSelectedWeek();
    final loggedDates = _loggedDatesByItemId();

    final logsByItem = <String, List<DailyUpdateLogModel>>{};
    for (final log in weekLogs) {
      logsByItem
          .putIfAbsent(log.itemId, () => <DailyUpdateLogModel>[])
          .add(log);
    }
    for (final entries in logsByItem.values) {
      entries.sort((a, b) => a.date.compareTo(b.date));
    }

    final items = _relevantItemsForWeek()..sort((a, b) {
      final orderCmp = a.sortOrder.compareTo(b.sortOrder);
      return orderCmp != 0 ? orderCmp : a.createdAt.compareTo(b.createdAt);
    });

    return items.map((item) {
      final itemLogs = List<DailyUpdateLogModel>.unmodifiable(
        logsByItem[item.id] ?? const <DailyUpdateLogModel>[],
      );
      final score = WorkingDayHelper.calculateComplianceScore(
        workingDaysInPeriod: workingDays,
        loggedDatesByItemId: loggedDates,
        items: _toComplianceTargets(<TrackingItemModel>[item]),
      );
      return (item: item, compliance: score, logs: itemLogs);
    }).toList();
  }

  /// All `YELLOW` and `RED` logs in the selected week paired with their item,
  /// ordered with `RED` first, then `YELLOW`, and chronologically by date.
  List<({TrackingItemModel item, DailyUpdateLogModel log})>
  get yellowRedHighlights {
    final itemsById = <String, TrackingItemModel>{
      for (final item in _shellController.trackingItems) item.id: item,
    };

    final highlights = <({TrackingItemModel item, DailyUpdateLogModel log})>[];
    for (final log in weekLogs) {
      if (log.status != TrafficLightStatus.yellow &&
          log.status != TrafficLightStatus.red) {
        continue;
      }
      final item = itemsById[log.itemId];
      if (item != null) {
        highlights.add((item: item, log: log));
      }
    }

    highlights.sort((a, b) {
      final aRed = a.log.status == TrafficLightStatus.red;
      final bRed = b.log.status == TrafficLightStatus.red;
      if (aRed != bRed) {
        return aRed ? -1 : 1;
      }
      final dateCmp = a.log.date.compareTo(b.log.date);
      if (dateCmp != 0) {
        return dateCmp;
      }
      return a.item.sortOrder.compareTo(b.item.sortOrder);
    });

    return highlights;
  }

  /// Builds the formatted weekly Markdown report for the selected week.
  String buildMarkdownReport() {
    final summaries = itemSummaries;
    final latestLogsByItemId = <String, DailyUpdateLogModel>{};
    for (final summary in summaries) {
      if (summary.logs.isNotEmpty) {
        latestLogsByItemId[summary.item.id] = summary.logs.last;
      }
    }

    return ReportFormatter.formatWeeklyMarkdown(
      weekStart: selectedWeekMonday.value,
      weekEnd: selectedWeekSunday,
      overallCompliance: overallCompliance,
      items: summaries.map((summary) => summary.item).toList(),
      latestOrAllLogsByKey: latestLogsByItemId,
      yellowRedEntries: yellowRedHighlights,
    );
  }

  /// Builds the Telegram Markdown v1 weekly report for the selected week.
  String buildTelegramReport() {
    final summaries = itemSummaries;
    final latestLogsByItemId = <String, DailyUpdateLogModel>{};
    for (final summary in summaries) {
      if (summary.logs.isNotEmpty) {
        latestLogsByItemId[summary.item.id] = summary.logs.last;
      }
    }

    return ReportFormatter.formatWeeklyTelegram(
      weekStart: selectedWeekMonday.value,
      weekEnd: selectedWeekSunday,
      overallCompliance: overallCompliance,
      items: summaries.map((summary) => summary.item).toList(),
      latestOrAllLogsByKey: latestLogsByItemId,
      yellowRedEntries: yellowRedHighlights,
    );
  }

  /// Copies the generated Markdown weekly report to the system clipboard and
  /// displays user feedback.
  Future<void> copyMarkdownReport() async {
    final markdown = buildMarkdownReport();
    await _clipboardWriter(markdown);
    _feedbackHandler(
      'Đã sao chép',
      'Đã sao chép báo cáo tuần (Markdown) vào bộ nhớ tạm.',
    );
  }

  /// Sends the generated Markdown weekly report to the configured Telegram chat
  /// using the bot token stored in [SecureStorageService].
  Future<bool> sendWeeklyReportToTelegram() async {
    final config = _shellController.scheduleConfig.value;
    if (!config.telegramEnabled) {
      _feedbackHandler(
        'Telegram chưa bật',
        'Vui lòng bật tích hợp Telegram trong phần Cài đặt.',
        isError: true,
      );
      return false;
    }

    final chatId = config.telegramChatId.trim();
    if (chatId.isEmpty) {
      _feedbackHandler(
        'Thiếu Chat ID',
        'Vui lòng nhập Telegram Chat ID trong phần Cài đặt.',
        isError: true,
      );
      return false;
    }

    final botToken =
        (await _secureStorageService.getTelegramBotToken())?.trim() ?? '';
    if (botToken.isEmpty) {
      _feedbackHandler(
        'Thiếu Bot Token',
        'Vui lòng cấu hình Telegram Bot Token trong phần Cài đặt.',
        isError: true,
      );
      return false;
    }

    isSendingTelegram.value = true;
    try {
      final telegramText = buildTelegramReport();
      final sent = await _telegramService.sendMessage(
        botToken: botToken,
        chatId: chatId,
        markdownText: telegramText,
      );
      if (sent) {
        _feedbackHandler(
          'Đã gửi Telegram',
          'Báo cáo tổng kết tuần đã được gửi tới Telegram.',
        );
      } else {
        _feedbackHandler(
          'Gửi thất bại',
          'Không thể gửi báo cáo tới Telegram. Vui lòng kiểm tra cấu hình.',
          isError: true,
        );
      }
      return sent;
    } finally {
      isSendingTelegram.value = false;
    }
  }

  @override
  void onInit() {
    super.onInit();

    _workers.addAll(<Worker>[
      ever<User?>(_shellController.currentUser, (_) => _resubscribeLogs()),
      ever<DateTime>(selectedWeekMonday, (_) => _resubscribeLogs()),
    ]);

    _resubscribeLogs();
  }

  void _resubscribeLogs() {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      _subscribedUid = null;
      _subscribedStartKey = null;
      _logsSub?.cancel();
      _logsSub = null;
      weekLogs.clear();
      return;
    }

    final monday = selectedWeekMonday.value;
    final sunday = selectedWeekSunday;
    final startKey = WorkingDayHelper.formatDateKey(monday);
    final endKey = WorkingDayHelper.formatDateKey(sunday);

    if (_subscribedUid == uid && _subscribedStartKey == startKey) {
      return;
    }

    _subscribedUid = uid;
    _subscribedStartKey = startKey;
    _logsSub?.cancel();
    weekLogs.clear();

    _logsSub = _firestoreService
        .watchLogsInRange(uid, startKey, endKey)
        .listen(weekLogs.assignAll);
  }

  List<DateTime> _workingDaysForSelectedWeek() {
    final config = _shellController.scheduleConfig.value;
    final monday = selectedWeekMonday.value;
    final isPastWeek = monday.isBefore(currentWeekMonday);

    return WorkingDayHelper.getWeekWorkingDays(
      referenceDate:
          isPastWeek ? monday : WorkingDayHelper.dateOnly(_nowProvider()),
      workingDays: config.workingDays,
      holidays: config.holidays,
      upToDate: !isPastWeek,
    );
  }

  Map<String, Set<String>> _loggedDatesByItemId() {
    final map = <String, Set<String>>{};
    for (final log in weekLogs) {
      map.putIfAbsent(log.itemId, () => <String>{}).add(log.date);
    }
    return map;
  }

  List<TrackingItemModel> _relevantItemsForWeek() {
    final monday = selectedWeekMonday.value;
    final sunday = selectedWeekSunday;
    final loggedIds = weekLogs.map((log) => log.itemId).toSet();

    return _shellController.trackingItems.where((item) {
      if (loggedIds.contains(item.id)) {
        return true;
      }
      if (!item.isActive) {
        return false;
      }
      if (WorkingDayHelper.dateOnly(item.createdAt).isAfter(sunday)) {
        return false;
      }
      if (item.isCompletedPermanently) {
        final completedAt = item.completedAt;
        if (completedAt == null ||
            WorkingDayHelper.dateOnly(completedAt).isBefore(monday)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<ComplianceTargetItem> _toComplianceTargets(
    List<TrackingItemModel> items,
  ) {
    return items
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
  }

  static Future<void> _defaultClipboardWriter(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }

  static void _defaultFeedbackHandler(
    String title,
    String message, {
    bool isError = false,
  }) {
    if (Get.overlayContext == null) {
      return;
    }
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void onClose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    _workers.clear();
    _logsSub?.cancel();
    super.onClose();
  }
}
