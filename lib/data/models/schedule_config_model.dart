import '../../core/constants/app_constants.dart';
import 'firestore_timestamp_helper.dart';

/// User-configurable working days, holidays, notification times, and
/// non-secret integration settings (tokens stay in secure storage).
class ScheduleConfigModel {
  const ScheduleConfigModel({
    this.id = 'default',
    this.workingDays = AppConstants.defaultWorkingDays,
    this.holidays = const <String>[],
    this.morningReminderTime = AppConstants.defaultMorningReminderTime,
    this.eodReminderTime = AppConstants.defaultEodReminderTime,
    this.weeklySummaryDay = AppConstants.defaultWeeklySummaryDay,
    this.weeklySummaryTime = AppConstants.defaultWeeklySummaryTime,
    this.telegramEnabled = false,
    this.telegramChatId = '',
    this.notifyOnYellowRed = true,
    this.jiraEnabled = false,
    this.jiraBaseUrl = '',
    this.jiraEmail = '',
    this.jiraProjectKeys = const <String>[],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final List<int> workingDays;
  final List<String> holidays;
  final String morningReminderTime;
  final String eodReminderTime;
  final int weeklySummaryDay;
  final String weeklySummaryTime;
  final bool telegramEnabled;
  final String telegramChatId;
  final bool notifyOnYellowRed;
  final bool jiraEnabled;
  final String jiraBaseUrl;
  final String jiraEmail;
  final List<String> jiraProjectKeys;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Creates a [ScheduleConfigModel] from Firestore or JSON map data.
  factory ScheduleConfigModel.fromMap(
    Map<String, dynamic> map, [
    String docId = 'default',
  ]) {
    final rawWorkingDays = map['workingDays'] as List<dynamic>?;
    final rawHolidays = map['holidays'] as List<dynamic>?;
    final rawJiraProjectKeys = map['jiraProjectKeys'] as List<dynamic>?;

    return ScheduleConfigModel(
      id: docId.isNotEmpty ? docId : 'default',
      workingDays: rawWorkingDays != null
          ? rawWorkingDays.map((e) => (e as num).toInt()).toList()
          : AppConstants.defaultWorkingDays,
      holidays: rawHolidays != null
          ? rawHolidays.map((e) => e.toString()).toList()
          : const <String>[],
      morningReminderTime:
          map['morningReminderTime'] as String? ??
          AppConstants.defaultMorningReminderTime,
      eodReminderTime:
          map['eodReminderTime'] as String? ??
          AppConstants.defaultEodReminderTime,
      weeklySummaryDay:
          (map['weeklySummaryDay'] as num?)?.toInt() ??
          AppConstants.defaultWeeklySummaryDay,
      weeklySummaryTime:
          map['weeklySummaryTime'] as String? ??
          AppConstants.defaultWeeklySummaryTime,
      telegramEnabled: map['telegramEnabled'] as bool? ?? false,
      telegramChatId: map['telegramChatId'] as String? ?? '',
      notifyOnYellowRed: map['notifyOnYellowRed'] as bool? ?? true,
      jiraEnabled: map['jiraEnabled'] as bool? ?? false,
      jiraBaseUrl: map['jiraBaseUrl'] as String? ?? '',
      jiraEmail: map['jiraEmail'] as String? ?? '',
      jiraProjectKeys: rawJiraProjectKeys != null
          ? rawJiraProjectKeys.map((e) => e.toString()).toList()
          : const <String>[],
      createdAt: parseOptionalDateTime(map['createdAt']),
      updatedAt: parseOptionalDateTime(map['updatedAt']),
    );
  }

  /// Serializes this configuration to a Firestore-compatible map matching
  /// `schedule_configs` security rules.
  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'workingDays': List<int>.from(workingDays),
      'holidays': List<String>.from(holidays),
      'morningReminderTime': morningReminderTime,
      'eodReminderTime': eodReminderTime,
      'weeklySummaryDay': weeklySummaryDay,
      'weeklySummaryTime': weeklySummaryTime,
      'telegramEnabled': telegramEnabled,
      'telegramChatId': telegramChatId,
      'notifyOnYellowRed': notifyOnYellowRed,
      'jiraEnabled': jiraEnabled,
      'jiraBaseUrl': jiraBaseUrl,
      'jiraEmail': jiraEmail,
      'jiraProjectKeys': List<String>.from(jiraProjectKeys),
    };
    if (createdAt != null) {
      map['createdAt'] = toFirestoreTimestamp(createdAt!);
    }
    if (updatedAt != null) {
      map['updatedAt'] = toFirestoreTimestamp(updatedAt!);
    }
    return map;
  }

  /// Returns a copy of this config with the specified fields updated.
  ScheduleConfigModel copyWith({
    String? id,
    List<int>? workingDays,
    List<String>? holidays,
    String? morningReminderTime,
    String? eodReminderTime,
    int? weeklySummaryDay,
    String? weeklySummaryTime,
    bool? telegramEnabled,
    String? telegramChatId,
    bool? notifyOnYellowRed,
    bool? jiraEnabled,
    String? jiraBaseUrl,
    String? jiraEmail,
    List<String>? jiraProjectKeys,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ScheduleConfigModel(
      id: id ?? this.id,
      workingDays: workingDays ?? this.workingDays,
      holidays: holidays ?? this.holidays,
      morningReminderTime: morningReminderTime ?? this.morningReminderTime,
      eodReminderTime: eodReminderTime ?? this.eodReminderTime,
      weeklySummaryDay: weeklySummaryDay ?? this.weeklySummaryDay,
      weeklySummaryTime: weeklySummaryTime ?? this.weeklySummaryTime,
      telegramEnabled: telegramEnabled ?? this.telegramEnabled,
      telegramChatId: telegramChatId ?? this.telegramChatId,
      notifyOnYellowRed: notifyOnYellowRed ?? this.notifyOnYellowRed,
      jiraEnabled: jiraEnabled ?? this.jiraEnabled,
      jiraBaseUrl: jiraBaseUrl ?? this.jiraBaseUrl,
      jiraEmail: jiraEmail ?? this.jiraEmail,
      jiraProjectKeys: jiraProjectKeys ?? this.jiraProjectKeys,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
