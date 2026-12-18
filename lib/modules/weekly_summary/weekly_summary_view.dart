import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/daily_update_log_model.dart';
import '../../data/models/project_model.dart';
import '../../data/models/tracking_item_model.dart';
import 'weekly_summary_controller.dart';

/// Tab 3: Weekly Summary, Compliance Score, Yellow/Red highlights, and
/// Markdown/Telegram export.
class WeeklySummaryView extends GetView<WeeklySummaryController> {
  const WeeklySummaryView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tổng kết')),
      body: Obx(() {
        final monday = controller.selectedWeekMonday.value;
        final sunday = controller.selectedWeekSunday;
        final canGoNext = controller.canGoNextWeek;
        final overall = controller.overallCompliance;
        final projectCompliances = controller.projectCompliances;
        final highlights = controller.yellowRedHighlights;
        final summaries = controller.itemSummaries;
        final totalLogsCount = controller.weekLogs.length;
        final isSending = controller.isSendingTelegram.value;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _WeekSelectorHeader(
              monday: monday,
              sunday: sunday,
              canGoNext: canGoNext,
              onPrevious: controller.previousWeek,
              onNext: controller.nextWeek,
            ),
            const SizedBox(height: 12),
            _ComplianceSummaryCard(
              overallCompliance: overall,
              itemCount: summaries.length,
              logCount: totalLogsCount,
              warningCount: highlights.length,
              projectCompliances: projectCompliances,
            ),
            const SizedBox(height: 12),
            _ActionBar(
              isSendingTelegram: isSending,
              onCopyMarkdown: controller.copyMarkdownReport,
              onSendTelegram: controller.sendWeeklyReportToTelegram,
            ),
            const SizedBox(height: 20),
            _SectionHeader(
              title: 'Cần chú ý (Vàng / Đỏ) (${highlights.length})',
              icon: Icons.warning_amber_rounded,
              color: highlights.isEmpty
                  ? AppTheme.trafficGreen
                  : AppTheme.trafficRed,
            ),
            const SizedBox(height: 8),
            if (highlights.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppTheme.trafficGreen,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Không có cảnh báo Vàng / Đỏ trong tuần này.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...highlights.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _HighlightCard(item: entry.item, log: entry.log),
                ),
              ),
            const SizedBox(height: 18),
            _SectionHeader(
              title: 'Chi tiết theo hạng mục (${summaries.length})',
              icon: Icons.fact_check_outlined,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 8),
            if (summaries.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Chưa có hạng mục nào được theo dõi trong tuần này.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              ...summaries.map(
                (summary) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ItemSummaryCard(
                    item: summary.item,
                    compliance: summary.compliance,
                    logs: summary.logs,
                    project: _resolveProject(
                      summary.item.projectId,
                      controller.allProjects,
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  ProjectModel? _resolveProject(
    String? projectId,
    List<ProjectModel> projects,
  ) {
    if (projectId == null || projectId.isEmpty) {
      return null;
    }
    for (final project in projects) {
      if (project.id == projectId) {
        return project;
      }
    }
    return null;
  }
}

class _WeekSelectorHeader extends StatelessWidget {
  const _WeekSelectorHeader({
    required this.monday,
    required this.sunday,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime monday;
  final DateTime sunday;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formatter = DateFormat('dd/MM');
    final label =
        'Tuần ${formatter.format(monday)} – ${formatter.format(sunday)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: <Widget>[
            IconButton(
              tooltip: 'Tuần trước',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: <Widget>[
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    canGoNext ? '${monday.year}' : 'Tuần hiện tại • ${monday.year}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Tuần sau',
              onPressed: canGoNext ? onNext : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComplianceSummaryCard extends StatelessWidget {
  const _ComplianceSummaryCard({
    required this.overallCompliance,
    required this.itemCount,
    required this.logCount,
    required this.warningCount,
    required this.projectCompliances,
  });

  final double overallCompliance;
  final int itemCount;
  final int logCount;
  final int warningCount;
  final List<({ProjectModel project, double compliance})> projectCompliances;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final scoreColor = _complianceColor(overallCompliance);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Tỷ lệ tuân thủ tuần',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${overallCompliance.toStringAsFixed(1)}%',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scoreColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      _MetricBadge(
                        label: '$itemCount hạng mục',
                        color: colorScheme.primary,
                      ),
                      _MetricBadge(
                        label: '$logCount log',
                        color: colorScheme.tertiary,
                      ),
                      if (warningCount > 0)
                        _MetricBadge(
                          label: '$warningCount cảnh báo',
                          color: AppTheme.trafficRed,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (overallCompliance / 100.0).clamp(0.0, 1.0),
                minHeight: 8,
                color: scoreColor,
                backgroundColor: colorScheme.surfaceContainerHighest,
              ),
            ),
            if (projectCompliances.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                'Theo dự án',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: projectCompliances.map((entry) {
                  final color = _complianceColor(entry.compliance);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: color.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          entry.project.code,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${entry.compliance.toStringAsFixed(0)}%',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.isSendingTelegram,
    required this.onCopyMarkdown,
    required this.onSendTelegram,
  });

  final bool isSendingTelegram;
  final VoidCallback onCopyMarkdown;
  final VoidCallback onSendTelegram;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onCopyMarkdown,
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const Text(
              'Copy báo cáo (Markdown)',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            onPressed: isSendingTelegram ? null : onSendTelegram,
            icon: isSendingTelegram
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined, size: 18),
            label: Text(
              isSendingTelegram ? 'Đang gửi...' : 'Gửi Telegram',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.color,
  });

  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({required this.item, required this.log});

  final TrackingItemModel item;
  final DailyUpdateLogModel log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isRed = log.status == TrafficLightStatus.red;
    final accent = isRed ? AppTheme.trafficRed : AppTheme.trafficYellow;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    log.status.value,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _formatDateKeyForDisplay(log.date),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (item.picName.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'PIC: ${item.picName.trim()}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(log.note.trim(), style: theme.textTheme.bodySmall),
            if (log.linkUrl != null &&
                log.linkUrl!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                log.linkUrl!.trim(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ItemSummaryCard extends StatelessWidget {
  const _ItemSummaryCard({
    required this.item,
    required this.compliance,
    required this.logs,
    this.project,
  });

  final TrackingItemModel item;
  final double compliance;
  final List<DailyUpdateLogModel> logs;
  final ProjectModel? project;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final scoreColor = _complianceColor(compliance);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        title: Text(
          item.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              _MetricBadge(label: item.category, color: colorScheme.primary),
              if (project != null)
                _MetricBadge(
                  label: project!.code,
                  color: colorScheme.secondary,
                ),
              _MetricBadge(
                label: '${logs.length} cập nhật',
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: scoreColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${compliance.toStringAsFixed(0)}%',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scoreColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        children: <Widget>[
          if (logs.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Chưa có cập nhật nào trong tuần.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Column(
              children: logs.map((log) {
                final statusColor = _statusColor(log.status);
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatDateKeyForDisplay(log.date),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            log.status.value,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(log.note.trim(), style: theme.textTheme.bodySmall),
                      if (log.linkUrl != null &&
                          log.linkUrl!.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          log.linkUrl!.trim(),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  const _MetricBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

Color _complianceColor(double compliance) {
  if (compliance >= 80.0) {
    return AppTheme.trafficGreen;
  }
  if (compliance >= 50.0) {
    return AppTheme.trafficYellow;
  }
  return AppTheme.trafficRed;
}

Color _statusColor(TrafficLightStatus status) {
  switch (status) {
    case TrafficLightStatus.green:
      return AppTheme.trafficGreen;
    case TrafficLightStatus.yellow:
      return AppTheme.trafficYellow;
    case TrafficLightStatus.red:
      return AppTheme.trafficRed;
  }
}

String _formatDateKeyForDisplay(String dateKey) {
  final parsed = DateTime.tryParse(dateKey);
  if (parsed == null) {
    return dateKey;
  }
  return DateFormat('dd/MM/yyyy').format(parsed);
}
