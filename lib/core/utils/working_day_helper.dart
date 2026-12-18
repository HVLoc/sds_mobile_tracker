/// Lightweight item projection used by [WorkingDayHelper] to compute
/// compliance without coupling to Firestore or data-layer models.
class ComplianceTargetItem {
  const ComplianceTargetItem({
    required this.id,
    required this.createdAt,
    this.isActive = true,
    this.isCompletedPermanently = false,
    this.completedAt,
    this.projectId,
    this.isAllScope = true,
  });

  final String id;
  final DateTime createdAt;
  final bool isActive;
  final bool isCompletedPermanently;
  final DateTime? completedAt;
  final String? projectId;
  final bool isAllScope;
}

/// Pure date, working-day, carry-over overdue, and compliance calculations.
abstract final class WorkingDayHelper {
  /// Strips time components and returns a local midnight [DateTime].
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Formats [date] as `yyyy-MM-dd`.
  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Returns `true` when [date]'s weekday is in [workingDays] and its
  /// `yyyy-MM-dd` key is not in [holidays].
  static bool isWorkingDay(
    DateTime date,
    List<int> workingDays,
    List<String> holidays,
  ) {
    if (!workingDays.contains(date.weekday)) {
      return false;
    }
    return !holidays.contains(formatDateKey(date));
  }

  static bool _isWorkingDayWithSets(
    DateTime date,
    Set<int> workingDaySet,
    Set<String> holidaySet,
  ) {
    return workingDaySet.contains(date.weekday) &&
        !holidaySet.contains(formatDateKey(date));
  }

  /// Counts consecutive missed working days strictly before [today] (back to
  /// [itemCreatedAt], capped at [maxLookbackDays] calendar days).
  ///
  /// Returns `0` immediately if [today] already has a log, if the item was
  /// created today (or later), or if [workingDays] is empty. Non-working days
  /// (weekends and [holidays]) are skipped and never counted as overdue days.
  static int calculateOverdueDays({
    required DateTime today,
    required DateTime itemCreatedAt,
    required Set<String> loggedDateKeys,
    required List<int> workingDays,
    required List<String> holidays,
    int maxLookbackDays = 30,
  }) {
    if (maxLookbackDays <= 0 || workingDays.isEmpty) {
      return 0;
    }

    final todayDate = dateOnly(today);
    if (loggedDateKeys.contains(formatDateKey(todayDate))) {
      return 0;
    }

    final createdDate = dateOnly(itemCreatedAt);
    if (!createdDate.isBefore(todayDate)) {
      return 0;
    }

    final workingDaySet = workingDays.toSet();
    final holidaySet = holidays.toSet();

    var overdue = 0;
    for (var offset = 1; offset <= maxLookbackDays; offset++) {
      final checkDate = todayDate.subtract(Duration(days: offset));
      if (checkDate.isBefore(createdDate)) {
        break;
      }
      if (!_isWorkingDayWithSets(checkDate, workingDaySet, holidaySet)) {
        continue;
      }
      if (loggedDateKeys.contains(formatDateKey(checkDate))) {
        break;
      }
      overdue++;
    }
    return overdue;
  }

  /// Returns working days in the ISO week (Mon..Sun) containing [referenceDate].
  ///
  /// When [upToDate] is `true` (default), stops at [referenceDate] inclusive;
  /// when `false`, returns all working days in that full Monday..Sunday week.
  static List<DateTime> getWeekWorkingDays({
    required DateTime referenceDate,
    required List<int> workingDays,
    required List<String> holidays,
    bool upToDate = true,
  }) {
    if (workingDays.isEmpty) {
      return const [];
    }

    final ref = dateOnly(referenceDate);
    final daysFromMonday = ref.weekday - DateTime.monday;
    final monday = ref.subtract(Duration(days: daysFromMonday));
    final maxOffset = upToDate ? daysFromMonday : 6;

    final workingDaySet = workingDays.toSet();
    final holidaySet = holidays.toSet();

    final result = <DateTime>[];
    for (var offset = 0; offset <= maxOffset; offset++) {
      final day = monday.add(Duration(days: offset));
      if (_isWorkingDayWithSets(day, workingDaySet, holidaySet)) {
        result.add(day);
      }
    }
    return result;
  }

  /// Computes the percentage (`0.0`..`100.0`) of eligible working-day slots
  /// that have a logged update across active [items].
  ///
  /// Returns `100.0` when there are zero required slots to avoid `NaN`.
  static double calculateComplianceScore({
    required List<DateTime> workingDaysInPeriod,
    required Map<String, Set<String>> loggedDatesByItemId,
    required List<ComplianceTargetItem> items,
  }) {
    if (workingDaysInPeriod.isEmpty || items.isEmpty) {
      return 100.0;
    }

    // Deduplicate period days by yyyy-MM-dd so duplicate DateTime entries with
    // different timestamps cannot inflate the denominator.
    final uniqueDays = <String, DateTime>{};
    for (final day in workingDaysInPeriod) {
      final normalized = dateOnly(day);
      uniqueDays.putIfAbsent(formatDateKey(normalized), () => normalized);
    }

    var requiredSlots = 0;
    var completedSlots = 0;

    for (final item in items) {
      if (!item.isActive) {
        continue;
      }
      if (item.isCompletedPermanently && item.completedAt == null) {
        continue;
      }

      final createdDate = dateOnly(item.createdAt);
      final completedDate =
          item.isCompletedPermanently && item.completedAt != null
              ? dateOnly(item.completedAt!)
              : null;
      final loggedDates = loggedDatesByItemId[item.id] ?? const <String>{};

      for (final entry in uniqueDays.entries) {
        final day = entry.value;
        if (day.isBefore(createdDate)) {
          continue;
        }
        if (completedDate != null && day.isAfter(completedDate)) {
          continue;
        }
        requiredSlots++;
        if (loggedDates.contains(entry.key)) {
          completedSlots++;
        }
      }
    }

    if (requiredSlots == 0) {
      return 100.0;
    }
    return (completedSlots / requiredSlots) * 100.0;
  }

  /// Returns up to [count] upcoming working days starting from [from]
  /// (inclusive when [from] itself is a working day).
  static List<DateTime> nextWorkingDaysSchedule({
    required DateTime from,
    required int count,
    required List<int> workingDays,
    required List<String> holidays,
  }) {
    if (count <= 0 || workingDays.isEmpty) {
      return const [];
    }

    final workingDaySet = workingDays.toSet();
    final holidaySet = holidays.toSet();
    final result = <DateTime>[];

    var cursor = dateOnly(from);
    // Bound scan iterations in case holidays cover an extended range.
    final maxDaysToScan = count * 14 + 366;
    for (var i = 0; i < maxDaysToScan && result.length < count; i++) {
      if (_isWorkingDayWithSets(cursor, workingDaySet, holidaySet)) {
        result.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    return result;
  }
}
