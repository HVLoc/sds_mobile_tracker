import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/daily_update_log_model.dart';
import '../../data/models/jira_summary_model.dart';
import '../../data/models/tracking_item_model.dart';
import 'daily_checklist_controller.dart';
import 'widgets/daily_update_modal.dart';
import 'widgets/jira_summary_card.dart';

/// Tab 1: Daily Checklist & Daily Update Gate screen with Jira integration card.
class DailyChecklistView extends GetView<DailyChecklistController> {
  const DailyChecklistView({super.key});

  Future<void> _openUpdateModal(
    BuildContext context,
    DailyChecklistDisplayItem displayItem, {
    String? initialNotePrefill,
  }) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DailyUpdateModal(
        displayItem: displayItem,
        initialNotePrefill: initialNotePrefill,
        onSubmit: ({required status, required note, linkUrl}) {
          return controller.submitDailyUpdate(
            item: displayItem.item,
            status: status,
            note: note,
            linkUrl: linkUrl,
          );
        },
        onMarkUntilDoneCompleted:
            displayItem.item.mode == TrackingMode.untilDone
            ? () => controller.markUntilDoneCompleted(displayItem.item)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hôm nay'),
        actions: <Widget>[
          Obx(() {
            if (!controller.scheduleConfig.jiraEnabled) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: 'Làm mới Jira',
              onPressed: controller.isLoadingJira.value
                  ? null
                  : controller.refreshJiraSummary,
              icon: const Icon(Icons.sync),
            );
          }),
        ],
      ),
      body: Obx(() {
        final today = controller.today;
        final formattedDate = _formatVietnameseDate(today);
        final total = controller.totalCount;
        final done = controller.doneCount;
        final compliance = controller.weeklyCompliance.value;
        final isWorkingDay = controller.isTodayWorkingDay.value;
        final overdue = controller.overdueItems;
        final grouped = controller.groupedCategoryItems;

        return RefreshIndicator(
          onRefresh: () async {
            if (controller.scheduleConfig.jiraEnabled) {
              await controller.refreshJiraSummary();
            }
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: <Widget>[
              _HeaderSummaryCard(
                dateLabel: formattedDate,
                doneCount: done,
                totalCount: total,
                weeklyCompliance: compliance,
              ),
              if (!isWorkingDay) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer.withValues(
                      alpha: 0.7,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.weekend_outlined,
                        color: colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hôm nay là ngày nghỉ — vẫn có thể cập nhật bù, không cộng thêm ngày tồn',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (controller.displayItems.isEmpty) ...<Widget>[
                const SizedBox(height: 48),
                Center(
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.checklist_rtl,
                        size: 52,
                        color: colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Chưa có hạng mục nào cần theo dõi hôm nay.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (overdue.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                _SectionHeader(
                  title: 'Tồn đọng cần xử lý (${overdue.length})',
                  icon: Icons.warning_amber_rounded,
                  color: AppTheme.trafficRed,
                ),
                const SizedBox(height: 8),
                ...overdue.map(
                  (displayItem) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildItemCard(context, displayItem),
                  ),
                ),
              ],
              for (final entry in grouped.entries) ...<Widget>[
                const SizedBox(height: 18),
                _SectionHeader(
                  title: entry.key,
                  icon: Icons.folder_outlined,
                  color: colorScheme.primary,
                ),
                const SizedBox(height: 8),
                ...entry.value.map(
                  (displayItem) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildItemCard(context, displayItem),
                  ),
                ),
              ],
            ],
          ),
        );
      }),
    );
  }

  static String _formatVietnameseDate(DateTime date) {
    const weekdayNames = <int, String>{
      DateTime.monday: 'Thứ Hai',
      DateTime.tuesday: 'Thứ Ba',
      DateTime.wednesday: 'Thứ Tư',
      DateTime.thursday: 'Thứ Năm',
      DateTime.friday: 'Thứ Sáu',
      DateTime.saturday: 'Thứ Bảy',
      DateTime.sunday: 'Chủ Nhật',
    };
    final dayName = weekdayNames[date.weekday] ?? '';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dayName, $dd/$mm/${date.year}';
  }

  Widget _buildItemCard(
    BuildContext context,
    DailyChecklistDisplayItem displayItem,
  ) {
    final isJiraItem =
        displayItem.item.integrationKey == AppConstants.integrationJira;

    return _ChecklistItemCard(
      displayItem: displayItem,
      onTap: () => _openUpdateModal(context, displayItem),
      footer: isJiraItem
          ? Obx(
              () => JiraSummaryCard(
                jiraEnabled: controller.scheduleConfig.jiraEnabled,
                isLoading: controller.isLoadingJira.value,
                summary: controller.jiraSummary.value,
                onRefresh: controller.refreshJiraSummary,
                onInsertToNote: (JiraSummaryModel summary) {
                  final prefill =
                      DailyChecklistController.formatJiraSummaryForNote(
                        summary,
                      );
                  _openUpdateModal(
                    context,
                    displayItem,
                    initialNotePrefill: prefill,
                  );
                },
              ),
            )
          : null,
    );
  }
}

class _HeaderSummaryCard extends StatelessWidget {
  const _HeaderSummaryCard({
    required this.dateLabel,
    required this.doneCount,
    required this.totalCount,
    required this.weeklyCompliance,
  });

  final String dateLabel;
  final int doneCount;
  final int totalCount;
  final double weeklyCompliance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = totalCount == 0 ? 1.0 : (doneCount / totalCount);

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.brandPrimary, AppTheme.brandAccent],
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.brandPrimary.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        dateLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Tiến độ hôm nay: $doneCount / $totalCount',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      Text(
                        '${weeklyCompliance.toStringAsFixed(0)}%',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Tuân thủ tuần',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: 0.22),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ],
        ),
      ),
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

class _ChecklistItemCard extends StatelessWidget {
  const _ChecklistItemCard({
    required this.displayItem,
    required this.onTap,
    this.footer,
  });

  final DailyChecklistDisplayItem displayItem;
  final VoidCallback onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final item = displayItem.item;
    final todayLog = displayItem.todayLog;
    final project = displayItem.project;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _StatusIndicator(status: todayLog?.status),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            if (displayItem.isOverdue)
                              _TagChip(
                                label: 'Tồn ${displayItem.overdueDays} ngày',
                                color: AppTheme.trafficRed,
                              ),
                            if (project != null)
                              _TagChip(
                                label: project.code,
                                color: colorScheme.primary,
                              ),
                            if (item.mode == TrackingMode.untilDone)
                              _TagChip(
                                label: 'Đến khi xong',
                                color: colorScheme.tertiary,
                              ),
                            if (item.picName.trim().isNotEmpty)
                              _TagChip(
                                label: 'PIC: ${item.picName.trim()}',
                                color: colorScheme.onSurfaceVariant,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    todayLog != null ? Icons.edit_note : Icons.chevron_right,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (todayLog != null) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    todayLog.note,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
              if (footer != null) footer!,
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusIndicator extends StatelessWidget {
  const _StatusIndicator({required this.status});

  final TrafficLightStatus? status;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;

    switch (status) {
      case TrafficLightStatus.green:
        color = AppTheme.trafficGreen;
        icon = Icons.check_circle;
      case TrafficLightStatus.yellow:
        color = AppTheme.trafficYellow;
        icon = Icons.warning_rounded;
      case TrafficLightStatus.red:
        color = AppTheme.trafficRed;
        icon = Icons.error;
      case null:
        color = Theme.of(context).colorScheme.outline;
        icon = Icons.radio_button_unchecked;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Icon(icon, color: color, size: 22),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, required this.color});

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
