/// Application-wide constants for categories, integrations, and defaults.
abstract final class AppConstants {
  static const String categoryOpsDeadline = 'Vận hành & Deadline';
  static const String categoryOpsQuality = 'Vận hành & Chất lượng';
  static const String categoryKeyProject = 'Dự án trọng điểm';
  static const String categoryQualityTech = 'Chất lượng & Kỹ thuật';
  static const String categoryStandardAi = 'Chuẩn hóa & AI';

  /// Ordered list of the 5 standard tracking item categories.
  static const List<String> categories = <String>[
    categoryOpsDeadline,
    categoryOpsQuality,
    categoryKeyProject,
    categoryQualityTech,
    categoryStandardAi,
  ];

  /// Integration key linking item #6 to Jira REST API v3 sync.
  static const String integrationJira = 'JIRA';

  /// Integration key reserving item #10 for future store review integrations.
  static const String integrationStoreReview = 'STORE_REVIEW';

  /// Default ISO weekdays considered working days (Monday..Friday).
  static const List<int> defaultWorkingDays = <int>[
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  ];

  static const String defaultMorningReminderTime = '09:00';
  static const String defaultEodReminderTime = '17:30';
  static const int defaultWeeklySummaryDay = DateTime.friday;
  static const String defaultWeeklySummaryTime = '15:00';

  static const int maxCarryOverLookbackDays = 30;
  static const int notificationLookaheadDays = 14;

  static const String defaultNoteTemplate =
      'Đã chốt: \nĐang làm: \nVướng mắc: ';
}
