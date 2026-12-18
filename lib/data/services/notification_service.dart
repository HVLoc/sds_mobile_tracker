import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_constants.dart';
import '../../core/utils/working_day_helper.dart';
import '../models/schedule_config_model.dart';

/// Manages local workday reminders and Firebase Cloud Messaging tokens/taps.
class NotificationService extends GetxService {
  NotificationService({
    FlutterLocalNotificationsPlugin? localNotifications,
    FirebaseMessaging? firebaseMessaging,
  }) : _localNotifications =
           localNotifications ?? FlutterLocalNotificationsPlugin(),
       _firebaseMessaging = firebaseMessaging;

  static const String _channelId = 'sds_workday_reminders';
  static const String _channelName = 'Nhắc việc hằng ngày';
  static const String _channelDescription =
      'Thông báo nhắc cập nhật đầu ngày, cuối ngày và tổng kết tuần';

  final FlutterLocalNotificationsPlugin _localNotifications;
  final FirebaseMessaging? _firebaseMessaging;
  StreamSubscription<RemoteMessage>? _fcmTapSubscription;
  String? _pendingRoute;

  /// Returns and clears any cold-start notification route captured during [init].
  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  FirebaseMessaging? get _resolvedMessaging {
    if (_firebaseMessaging != null) {
      return _firebaseMessaging;
    }
    try {
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  /// Deterministic notification ID for a morning reminder on [date].
  static int morningNotificationIdForDate(DateTime date) =>
      100000000 + date.year * 10000 + date.month * 100 + date.day;

  /// Deterministic notification ID for an EOD reminder on [date].
  static int eodNotificationIdForDate(DateTime date) =>
      200000000 + date.year * 10000 + date.month * 100 + date.day;

  /// Deterministic notification ID for a weekly summary reminder on [date].
  static int weeklyNotificationIdForDate(DateTime date) =>
      300000000 + date.year * 10000 + date.month * 100 + date.day;

  /// Initializes timezone data, local notifications, and tap routing callbacks.
  Future<NotificationService> init({
    void Function(String route)? onRouteTap,
  }) async {
    await _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse details) {
          final payload = details.payload;
          if (payload != null && payload.isNotEmpty) {
            onRouteTap?.call(payload);
          }
        },
      );

      final launchDetails = await _localNotifications
          .getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _pendingRoute = launchPayload;
      }
    } on MissingPluginException {
      // Local notifications plugin may be unavailable in tests/unsupported targets.
    } on UnimplementedError {
      // Local notifications may be unsupported on current target.
    }

    try {
      final initialMessage = await _resolvedMessaging?.getInitialMessage();
      final initialRoute = initialMessage?.data['route'] as String?;
      if (initialRoute != null && initialRoute.isNotEmpty) {
        _pendingRoute ??= initialRoute;
      }

      await _fcmTapSubscription?.cancel();
      _fcmTapSubscription = FirebaseMessaging.onMessageOpenedApp.listen((
        RemoteMessage message,
      ) {
        final route = message.data['route'] as String?;
        if (route != null && route.isNotEmpty) {
          onRouteTap?.call(route);
        }
      });
    } catch (_) {
      // Firebase may not be initialized in unit tests or unsupported targets.
    }

    return this;
  }

  /// Requests local notification and FCM permissions on Android and iOS.
  Future<void> requestPermissions() async {
    final androidImpl = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImpl?.requestNotificationsPermission();

    final iosImpl = _localNotifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await iosImpl?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    try {
      await _resolvedMessaging?.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {
      // Ignore when Firebase is unavailable.
    }
  }

  /// Rebuilds the 14-working-day lookahead schedule for morning, EOD, and
  /// weekly summary reminders.
  Future<void> rescheduleWorkdayNotifications({
    required ScheduleConfigModel config,
    required bool isTodayAllDone,
    DateTime? now,
  }) async {
    try {
      await _localNotifications.cancelAll();

      final referenceNow = now ?? DateTime.now();
      final today = WorkingDayHelper.dateOnly(referenceNow);

      final upcomingWorkingDays = WorkingDayHelper.nextWorkingDaysSchedule(
        from: today,
        count: AppConstants.notificationLookaheadDays,
        workingDays: config.workingDays,
        holidays: config.holidays,
      );

      final morningTime = _parseTimeOfDay(
        config.morningReminderTime,
        fallbackHour: 9,
        fallbackMinute: 0,
      );
      final eodTime = _parseTimeOfDay(
        config.eodReminderTime,
        fallbackHour: 17,
        fallbackMinute: 30,
      );
      final weeklyTime = _parseTimeOfDay(
        config.weeklySummaryTime,
        fallbackHour: 15,
        fallbackMinute: 0,
      );

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );

      for (final day in upcomingWorkingDays) {
        final morningScheduled = _toTzDateTime(
          day,
          morningTime.hour,
          morningTime.minute,
        );
        if (morningScheduled.isAfter(referenceNow)) {
          await _localNotifications.zonedSchedule(
            id: morningNotificationIdForDate(day),
            title: 'Kiểm tra checklist đầu ngày',
            body: 'Xem các hạng mục cần theo dõi hôm nay.',
            scheduledDate: morningScheduled,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: '/daily',
          );
        }

        final skipTodayEod = day == today && isTodayAllDone;
        if (!skipTodayEod) {
          final eodScheduled = _toTzDateTime(
            day,
            eodTime.hour,
            eodTime.minute,
          );
          if (eodScheduled.isAfter(referenceNow)) {
            await _localNotifications.zonedSchedule(
              id: eodNotificationIdForDate(day),
              title: 'Nhắc cập nhật cuối ngày',
              body: 'Cập nhật trạng thái & ghi chú trước khi kết thúc ngày.',
              scheduledDate: eodScheduled,
              notificationDetails: details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: '/daily',
            );
          }
        }

        if (day.weekday == config.weeklySummaryDay) {
          final weeklyScheduled = _toTzDateTime(
            day,
            weeklyTime.hour,
            weeklyTime.minute,
          );
          if (weeklyScheduled.isAfter(referenceNow)) {
            await _localNotifications.zonedSchedule(
              id: weeklyNotificationIdForDate(day),
              title: 'Tổng kết tuần',
              body: 'Xem tỷ lệ tuân thủ và xuất báo cáo tuần.',
              scheduledDate: weeklyScheduled,
              notificationDetails: details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: '/weekly',
            );
          }
        }
      }
    } on MissingPluginException {
      // Local notifications plugin may be unavailable in tests/unsupported targets.
    } on UnimplementedError {
      // Local notifications scheduling may be unsupported on current target.
    }
  }

  /// Cancels only [today]'s scheduled EOD reminder using its deterministic ID.
  Future<void> cancelTodayEodReminder(DateTime today) async {
    try {
      final normalized = WorkingDayHelper.dateOnly(today);
      await _localNotifications.cancel(
        id: eodNotificationIdForDate(normalized),
      );
    } on MissingPluginException {
      // Local notifications plugin may be unavailable in tests/unsupported targets.
    } on UnimplementedError {
      // Local notifications may be unsupported on current target.
    }
  }

  /// Registers with FCM and returns the current registration ID/token, or
  /// `null` if unavailable.
  Future<String?> getFcmToken() async {
    final messaging = _resolvedMessaging;
    if (messaging == null) {
      return null;
    }
    try {
      final nextRegistration = messaging.onRegistered.first;
      await messaging.register();
      return await nextRegistration.timeout(const Duration(seconds: 5));
    } catch (_) {
      return null;
    }
  }

  /// Emits refreshed FCM registration IDs/tokens when the platform rotates them.
  Stream<String> get onTokenRefresh {
    try {
      return _resolvedMessaging?.onRegistered ?? const Stream<String>.empty();
    } catch (_) {
      return const Stream<String>.empty();
    }
  }

  @override
  void onClose() {
    _fcmTapSubscription?.cancel();
    super.onClose();
  }

  Future<void> _configureLocalTimezone() async {
    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (_) {
      // Fallback to default tz.local when platform channel is unavailable.
    }
  }

  tz.TZDateTime _toTzDateTime(DateTime date, int hour, int minute) {
    return tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
  }

  ({int hour, int minute}) _parseTimeOfDay(
    String hhMm, {
    required int fallbackHour,
    required int fallbackMinute,
  }) {
    final parts = hhMm.trim().split(':');
    if (parts.length != 2) {
      return (hour: fallbackHour, minute: fallbackMinute);
    }
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return (hour: fallbackHour, minute: fallbackMinute);
    }
    return (hour: hour, minute: minute);
  }
}
