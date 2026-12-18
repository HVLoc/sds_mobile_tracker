import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/models/project_model.dart';
import '../../../data/models/tracking_item_model.dart';

/// Modal dialog for creating or editing a [TrackingItemModel].
class ItemFormDialog extends StatefulWidget {
  const ItemFormDialog({
    super.key,
    this.existing,
    required this.projects,
    required this.onSave,
  });

  final TrackingItemModel? existing;
  final List<ProjectModel> projects;
  final Future<bool> Function({
    TrackingItemModel? existing,
    required String title,
    required String category,
    required String description,
    required ProjectScope projectScope,
    String? projectId,
    required TrackingMode mode,
    required String picName,
    required bool isActive,
  })
  onSave;

  @override
  State<ItemFormDialog> createState() => _ItemFormDialogState();
}

class _ItemFormDialogState extends State<ItemFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _picController;
  late String _category;
  late ProjectScope _projectScope;
  String? _selectedProjectId;
  late TrackingMode _mode;
  late bool _isActive;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _picController = TextEditingController(text: existing?.picName ?? '');

    _category =
        (existing != null && AppConstants.categories.contains(existing.category))
        ? existing.category
        : AppConstants.categories.first;
    _projectScope = existing?.projectScope ?? ProjectScope.all;
    _mode = existing?.mode ?? TrackingMode.recurringDaily;
    _isActive = existing?.isActive ?? true;

    final existingProjectId = existing?.projectId;
    final hasMatchingProject =
        existingProjectId != null &&
        widget.projects.any((p) => p.id == existingProjectId);
    if (hasMatchingProject) {
      _selectedProjectId = existingProjectId;
    } else if (widget.projects.isNotEmpty) {
      final activeProjects = widget.projects.where((p) => p.isActive);
      _selectedProjectId = activeProjects.isNotEmpty
          ? activeProjects.first.id
          : widget.projects.first.id;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _picController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_projectScope == ProjectScope.specific &&
        (_selectedProjectId == null || _selectedProjectId!.isEmpty)) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final success = await widget.onSave(
        existing: widget.existing,
        title: _titleController.text,
        category: _category,
        description: _descriptionController.text,
        projectScope: _projectScope,
        projectId: _projectScope == ProjectScope.specific
            ? _selectedProjectId
            : null,
        mode: _mode,
        picName: _picController.text,
        isActive: _isActive,
      );
      if (success && mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasProjects = widget.projects.isNotEmpty;

    return AlertDialog(
      title: Text(_isEditing ? 'Chỉnh sửa hạng mục' : 'Thêm hạng mục mới'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSaving,
                  maxLength: 200,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Tên hạng mục *',
                    hintText: 'VD: Kiểm tra hiệu năng API',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập tên hạng mục';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Danh mục *'),
                  items: AppConstants.categories
                      .map(
                        (category) => DropdownMenuItem<String>(
                          value: category,
                          child: Text(
                            category,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _isSaving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _category = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  enabled: !_isSaving,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả chi tiết',
                    hintText: 'Nội dung cần rà soát / tiêu chí hoàn thành...',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Phạm vi dự án',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<ProjectScope>(
                  segments: const <ButtonSegment<ProjectScope>>[
                    ButtonSegment<ProjectScope>(
                      value: ProjectScope.all,
                      label: Text('Tất cả (All)'),
                      icon: Icon(Icons.public),
                    ),
                    ButtonSegment<ProjectScope>(
                      value: ProjectScope.specific,
                      label: Text('Theo dự án'),
                      icon: Icon(Icons.folder_special_outlined),
                    ),
                  ],
                  selected: <ProjectScope>{_projectScope},
                  onSelectionChanged: _isSaving
                      ? null
                      : (selection) {
                          if (selection.isNotEmpty) {
                            setState(() => _projectScope = selection.first);
                          }
                        },
                ),
                if (_projectScope == ProjectScope.specific) ...<Widget>[
                  const SizedBox(height: 12),
                  if (!hasProjects)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer.withValues(
                          alpha: 0.6,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Chưa có dự án nào. Vui lòng tạo dự án trước hoặc chọn Phạm vi Tất cả.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: _selectedProjectId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Chọn dự án *',
                      ),
                      items: widget.projects
                          .map(
                            (project) => DropdownMenuItem<String>(
                              value: project.id,
                              child: Text(
                                project.isActive
                                    ? '${project.name} (${project.code})'
                                    : '${project.name} (${project.code}) - Tạm dừng',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isSaving
                          ? null
                          : (value) =>
                                setState(() => _selectedProjectId = value),
                      validator: (value) {
                        if (_projectScope == ProjectScope.specific &&
                            (value == null || value.isEmpty)) {
                          return 'Vui lòng chọn dự án';
                        }
                        return null;
                      },
                    ),
                ],
                const SizedBox(height: 14),
                Text(
                  'Chế độ theo dõi',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<TrackingMode>(
                  segments: const <ButtonSegment<TrackingMode>>[
                    ButtonSegment<TrackingMode>(
                      value: TrackingMode.recurringDaily,
                      label: Text('Hằng ngày'),
                      icon: Icon(Icons.repeat),
                    ),
                    ButtonSegment<TrackingMode>(
                      value: TrackingMode.untilDone,
                      label: Text('Until-Done'),
                      icon: Icon(Icons.flag_outlined),
                    ),
                  ],
                  selected: <TrackingMode>{_mode},
                  onSelectionChanged: _isSaving
                      ? null
                      : (selection) {
                          if (selection.isNotEmpty) {
                            setState(() => _mode = selection.first);
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _picController,
                  enabled: !_isSaving,
                  maxLength: 100,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Người phụ trách (PIC)',
                    hintText: 'VD: Nguyễn Văn A',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Đang kích hoạt'),
                  subtitle: const Text(
                    'Hiển thị trong checklist hằng ngày khi chưa hoàn thiện',
                  ),
                  value: _isActive,
                  onChanged: _isSaving
                      ? null
                      : (value) => setState(() => _isActive = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_isEditing ? 'Lưu' : 'Thêm mới'),
        ),
      ],
    );
  }
}
