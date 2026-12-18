import '../../data/models/daily_update_log_model.dart';
import '../../data/models/tracking_item_model.dart';
import 'working_day_helper.dart';

/// Formats daily alerts and weekly summaries for Telegram and clipboard export.
abstract final class ReportFormatter {
  /// Formats a single Yellow/Red status alert for Telegram Markdown.
  static String formatTelegramAlert({
    required TrackingItemModel item,
    required DailyUpdateLogModel log,
  }) {
    final badge = log.status == TrafficLightStatus.red ? '🔴' : '🟡';
    final buffer = StringBuffer()
      ..writeln('$badge *Cảnh báo trạng thái ${log.status.value}*')
      ..writeln('• *Hạng mục:* ${_escapeMarkdown(item.title)}')
      ..writeln('• *Ngày:* `${log.date}`');

    if (item.picName.trim().isNotEmpty) {
      buffer.writeln('• *PIC:* ${_escapeMarkdown(item.picName.trim())}');
    }

    buffer.writeln('• *Ghi chú:* ${_escapeMarkdown(log.note.trim())}');

    if (log.linkUrl != null && log.linkUrl!.trim().isNotEmpty) {
      buffer.writeln('• *Link:* ${log.linkUrl!.trim()}');
    }

    return buffer.toString().trimRight();
  }

  /// Formats the weekly compliance and traffic-light summary as Markdown.
  static String formatWeeklyMarkdown({
    required DateTime weekStart,
    required DateTime weekEnd,
    required double overallCompliance,
    required List<TrackingItemModel> items,
    required Map<String, DailyUpdateLogModel> latestOrAllLogsByKey,
    required List<({TrackingItemModel item, DailyUpdateLogModel log})>
    yellowRedEntries,
  }) {
    final startKey = WorkingDayHelper.formatDateKey(weekStart);
    final endKey = WorkingDayHelper.formatDateKey(weekEnd);
    final complianceText = '${overallCompliance.toStringAsFixed(1)}%';

    final buffer = StringBuffer()
      ..writeln('# Báo cáo Tuần ($startKey → $endKey)')
      ..writeln()
      ..writeln('- **Tỷ lệ tuân thủ:** $complianceText')
      ..writeln('- **Tổng số hạng mục:** ${items.length}')
      ..writeln('- **Cảnh báo YELLOW/RED:** ${yellowRedEntries.length}')
      ..writeln();

    buffer.writeln('## Điểm nóng (YELLOW / RED)');
    if (yellowRedEntries.isEmpty) {
      buffer.writeln('- Không có cảnh báo YELLOW/RED trong tuần.');
    } else {
      for (final entry in yellowRedEntries) {
        final badge =
            entry.log.status == TrafficLightStatus.red ? '🔴' : '🟡';
        buffer.writeln(
          '- $badge **[${entry.log.status.value}] ${entry.item.title}** (${entry.log.date}): ${entry.log.note.trim()}',
        );
      }
    }

    buffer
      ..writeln()
      ..writeln('## Chi tiết hạng mục');

    for (final item in items) {
      final log = latestOrAllLogsByKey[item.id];
      if (log == null) {
        buffer.writeln('- ⚪ **${item.title}** — Chưa có cập nhật');
      } else {
        final badge = _statusBadge(log.status);
        buffer.writeln(
          '- $badge **${item.title}** (${log.status.value} • ${log.date}): ${log.note.trim()}',
        );
      }
    }

    return buffer.toString().trimRight();
  }

  static String _statusBadge(TrafficLightStatus status) {
    switch (status) {
      case TrafficLightStatus.green:
        return '🟢';
      case TrafficLightStatus.yellow:
        return '🟡';
      case TrafficLightStatus.red:
        return '🔴';
    }
  }

  static String _escapeMarkdown(String input) {
    return input
        .replaceAll('*', r'\*')
        .replaceAll('_', r'\_')
        .replaceAll('`', r'\`')
        .replaceAll('[', r'\[');
  }
}
