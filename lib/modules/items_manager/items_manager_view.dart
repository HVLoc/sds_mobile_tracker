import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/project_model.dart';
import '../../data/models/tracking_item_model.dart';
import 'items_manager_controller.dart';
import 'widgets/item_form_dialog.dart';
import 'widgets/project_form_dialog.dart';

/// Tab 2: Manage Tracking Items (including Until-Done completion) & Projects.
class ItemsManagerView extends GetView<ItemsManagerController> {
  const ItemsManagerView({super.key});

  Future<void> _openItemDialog(
    BuildContext context, {
    TrackingItemModel? existing,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ItemFormDialog(
        existing: existing,
        projects: controller.allProjects.toList(),
        onSave: controller.saveTrackingItem,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Đã thêm hạng mục mới'
                : 'Đã cập nhật hạng mục',
          ),
        ),
      );
    }
  }

  Future<void> _openProjectDialog(
    BuildContext context, {
    ProjectModel? existing,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ProjectFormDialog(
        existing: existing == null
            ? null
            : ProjectFormInitialData(
                id: existing.id,
                name: existing.name,
                code: existing.code,
                isActive: existing.isActive,
              ),
        onSave: controller.saveProject,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Đã thêm dự án mới' : 'Đã cập nhật dự án',
          ),
        ),
      );
    }
  }

  Future<void> _confirmCompleteForever(
    BuildContext context,
    TrackingItemModel item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận hoàn thiện vĩnh viễn'),
        content: Text(
          'Hạng mục "${item.title}" sẽ chuyển sang trạng thái Đã hoàn thiện vĩnh viễn và không còn xuất hiện trong checklist hằng ngày. Bạn có chắc chắn muốn chốt?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.trafficGreen,
            ),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.completeUntilDonePermanently(item);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã hoàn thiện vĩnh viễn "${item.title}"'),
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteItem(
    BuildContext context,
    TrackingItemModel item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa hạng mục'),
        content: Text('Bạn có chắc muốn xóa hạng mục "${item.title}"?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.deleteTrackingItem(item.id);
    }
  }

  Future<void> _confirmDeleteProject(
    BuildContext context,
    ProjectModel project,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa dự án'),
        content: Text(
          'Bạn có chắc muốn xóa dự án "${project.name}" (${project.code})?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.deleteProject(project.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý')),
      floatingActionButton: Obx(() {
        final isProjectsTab = controller.selectedSubTab.value == 1;
        return FloatingActionButton.extended(
          heroTag: 'items_manager_fab',
          onPressed: () {
            if (isProjectsTab) {
              _openProjectDialog(context);
            } else {
              _openItemDialog(context);
            }
          },
          icon: const Icon(Icons.add),
          label: Text(isProjectsTab ? 'Thêm dự án' : 'Thêm hạng mục'),
        );
      }),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Obx(
                  () => SegmentedButton<int>(
                    segments: const <ButtonSegment<int>>[
                      ButtonSegment<int>(
                        value: 0,
                        label: Text('Hạng mục'),
                        icon: Icon(Icons.checklist),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        label: Text('Dự án'),
                        icon: Icon(Icons.workspaces_outlined),
                      ),
                    ],
                    selected: <int>{controller.selectedSubTab.value},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        controller.setSubTab(selection.first);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
                _SearchBar(onChanged: controller.setSearchQuery),
              ],
            ),
          ),
          Expanded(
            child: Obx(() {
              final isProjectsTab = controller.selectedSubTab.value == 1;
              if (isProjectsTab) {
                final projects = controller.filteredProjects;
                if (projects.isEmpty) {
                  return _EmptyState(
                    icon: Icons.workspaces_outlined,
                    message: controller.searchQuery.value.trim().isNotEmpty
                        ? 'Không tìm thấy dự án phù hợp.'
                        : 'Chưa có dự án nào. Nhấn "Thêm dự án" để tạo mới.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: projects.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final project = projects[index];
                    return _ProjectCard(
                      project: project,
                      onEdit: () =>
                          _openProjectDialog(context, existing: project),
                      onDelete: () => _confirmDeleteProject(context, project),
                    );
                  },
                );
              }

              final items = controller.filteredItems;
              if (items.isEmpty) {
                return _EmptyState(
                  icon: Icons.list_alt,
                  message: controller.searchQuery.value.trim().isNotEmpty
                      ? 'Không tìm thấy hạng mục phù hợp.'
                      : 'Chưa có hạng mục nào. Nhấn "Thêm hạng mục" để tạo mới.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final project = item.projectScope == ProjectScope.specific
                      ? controller.resolveProject(item.projectId)
                      : null;
                  return _TrackingItemCard(
                    item: item,
                    project: project,
                    onToggleUntilDone: () =>
                        controller.toggleUntilDoneMode(item),
                    onCompleteForever: () =>
                        _confirmCompleteForever(context, item),
                    onEdit: () => _openItemDialog(context, existing: item),
                    onDelete: () => _confirmDeleteItem(context, item),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatefulWidget {
  const _SearchBar({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final TextEditingController _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _textController,
      onChanged: (value) {
        setState(() {});
        widget.onChanged(value);
      },
      decoration: InputDecoration(
        hintText: 'Tìm kiếm hạng mục, PIC, dự án...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _textController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Xóa tìm kiếm',
                onPressed: () {
                  _textController.clear();
                  setState(() {});
                  widget.onChanged('');
                },
                icon: const Icon(Icons.clear),
              ),
      ),
    );
  }
}

class _TrackingItemCard extends StatelessWidget {
  const _TrackingItemCard({
    required this.item,
    required this.project,
    required this.onToggleUntilDone,
    required this.onCompleteForever,
    required this.onEdit,
    required this.onDelete,
  });

  final TrackingItemModel item;
  final ProjectModel? project;
  final VoidCallback onToggleUntilDone;
  final VoidCallback onCompleteForever;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isUntilDone = item.mode == TrackingMode.untilDone;
    final isCompletedPermanently = isUntilDone && item.isCompletedPermanently;

    final scopeLabel = item.projectScope == ProjectScope.all
        ? 'Phạm vi: All'
        : 'Dự án: ${project != null ? '${project!.name} (${project!.code})' : 'Không xác định'}';
    final picLabel = item.picName.trim().isNotEmpty
        ? 'PIC: ${item.picName.trim()}'
        : 'PIC: Chưa gán';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    item.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: item.isActive
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sửa hạng mục',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'Xóa hạng mục',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _InfoBadge(
                  label: item.category,
                  color: colorScheme.primary,
                ),
                _InfoBadge(
                  label: scopeLabel,
                  color: colorScheme.secondary,
                ),
                _InfoBadge(
                  label: picLabel,
                  color: colorScheme.onSurfaceVariant,
                ),
                if (isUntilDone)
                  _InfoBadge(
                    label: 'Until-Done',
                    color: colorScheme.tertiary,
                  ),
                if (!item.isActive)
                  _InfoBadge(
                    label: 'Tạm ẩn',
                    color: colorScheme.outline,
                  ),
                if (isCompletedPermanently)
                  _InfoBadge(
                    label: item.completedAt != null
                        ? 'Đã hoàn thiện vĩnh viễn (${DateFormat('dd/MM/yyyy').format(item.completedAt!)})'
                        : 'Đã hoàn thiện vĩnh viễn',
                    color: AppTheme.trafficGreen,
                    icon: Icons.verified,
                  ),
              ],
            ),
            if (item.description.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                item.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Chế độ Until-Done',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Switch(
                  value: isUntilDone,
                  onChanged: (_) => onToggleUntilDone(),
                ),
              ],
            ),
            if (isUntilDone && !isCompletedPermanently) ...<Widget>[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onCompleteForever,
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text('Đánh dấu hoàn thiện vĩnh viễn'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onEdit,
    required this.onDelete,
  });

  final ProjectModel project;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    project.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      _InfoBadge(
                        label: project.code,
                        color: colorScheme.primary,
                      ),
                      _InfoBadge(
                        label: project.isActive
                            ? 'Đang hoạt động'
                            : 'Tạm dừng',
                        color: project.isActive
                            ? AppTheme.trafficGreen
                            : colorScheme.outline,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Sửa dự án',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Xóa dự án',
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline, color: colorScheme.error),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 52, color: colorScheme.outline),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
