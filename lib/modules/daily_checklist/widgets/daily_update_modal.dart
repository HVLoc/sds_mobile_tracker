import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/daily_update_log_model.dart';
import '../../../data/models/tracking_item_model.dart';
import '../daily_checklist_controller.dart';

/// Bottom-sheet modal enforcing the Daily Update Gate (traffic light status
/// + mandatory non-empty note + optional link + 2-step UNTIL_DONE completion).
class DailyUpdateModal extends StatefulWidget {
  const DailyUpdateModal({
    super.key,
    required this.displayItem,
    required this.onSubmit,
    this.onMarkUntilDoneCompleted,
    this.initialNotePrefill,
  });

  final DailyChecklistDisplayItem displayItem;
  final Future<bool> Function({
    required TrafficLightStatus status,
    required String note,
    String? linkUrl,
  })
  onSubmit;
  final Future<void> Function()? onMarkUntilDoneCompleted;
  final String? initialNotePrefill;

  @override
  State<DailyUpdateModal> createState() => _DailyUpdateModalState();
}

class _DailyUpdateModalState extends State<DailyUpdateModal> {
  late TrafficLightStatus _selectedStatus;
  late final TextEditingController _noteController;
  late final TextEditingController _linkController;
  bool _isSaving = false;
  bool _confirmingCompleteForever = false;
  String? _submitErrorMessage;

  @override
  void initState() {
    super.initState();
    final todayLog = widget.displayItem.todayLog;
    _selectedStatus = todayLog?.status ?? TrafficLightStatus.green;
    final initialNote =
        widget.initialNotePrefill ?? todayLog?.note ?? '';
    _noteController = TextEditingController(text: initialNote);
    _linkController = TextEditingController(text: todayLog?.linkUrl ?? '');
    _noteController.addListener(_onFieldChanged);
    _linkController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    setState(() {
      _submitErrorMessage = null;
    });
  }

  @override
  void dispose() {
    _noteController.removeListener(_onFieldChanged);
    _linkController.removeListener(_onFieldChanged);
    _noteController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  bool get _isNoteTooLong => _noteController.text.trim().length > 5000;

  bool get _isNoteValid => DailyUpdateLogModel.isValidNote(_noteController.text);

  bool get _isLinkValid =>
      DailyUpdateLogModel.isValidLinkUrl(_linkController.text);

  bool get _canSave => _isNoteValid && _isLinkValid && !_isSaving;

  void _insertTemplate() {
    final current = _noteController.text.trim();
    final nextText = current.isEmpty
        ? AppConstants.defaultNoteTemplate
        : '$current\n${AppConstants.defaultNoteTemplate}';
    _noteController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
  }

  Future<void> _handleSave() async {
    if (!_canSave) {
      return;
    }
    setState(() {
      _isSaving = true;
      _submitErrorMessage = null;
    });
    try {
      final success = await widget.onSubmit(
        status: _selectedStatus,
        note: _noteController.text,
        linkUrl: _linkController.text,
      );
      if (!mounted) {
        return;
      }
      if (success) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _submitErrorMessage = 'Không thể lưu cập nhật. Vui lòng thử lại.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitErrorMessage = 'Không thể lưu cập nhật. Vui lòng thử lại.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleCompleteForever() async {
    final callback = widget.onMarkUntilDoneCompleted;
    if (callback == null || _isSaving) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      await callback();
      if (mounted) {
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
    final item = widget.displayItem.item;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: bottomInset + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              item.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (item.description.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                item.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Trạng thái (Bắt buộc)',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _StatusChip(
                    label: 'Xanh',
                    subtitle: 'Đúng tiến độ',
                    color: AppTheme.trafficGreen,
                    selected: _selectedStatus == TrafficLightStatus.green,
                    onTap: () => setState(
                      () => _selectedStatus = TrafficLightStatus.green,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatusChip(
                    label: 'Vàng',
                    subtitle: 'Cần lưu ý',
                    color: AppTheme.trafficYellow,
                    selected: _selectedStatus == TrafficLightStatus.yellow,
                    onTap: () => setState(
                      () => _selectedStatus = TrafficLightStatus.yellow,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatusChip(
                    label: 'Đỏ',
                    subtitle: 'Vướng mắc',
                    color: AppTheme.trafficRed,
                    selected: _selectedStatus == TrafficLightStatus.red,
                    onTap: () => setState(
                      () => _selectedStatus = TrafficLightStatus.red,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Ghi chú tiến độ (Bắt buộc)',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton.icon(
                  onPressed: _insertTemplate,
                  icon: const Icon(Icons.playlist_add, size: 18),
                  label: const Text('Mẫu 3 dòng'),
                ),
              ],
            ),
            TextField(
              controller: _noteController,
              maxLines: 5,
              minLines: 3,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: 'Đã chốt / Đang làm / Vướng mắc...',
                errorText: _noteController.text.isNotEmpty && !_isNoteValid
                    ? (_isNoteTooLong
                          ? 'Ghi chú tối đa 5000 ký tự'
                          : 'Ghi chú không được chỉ chứa khoảng trắng')
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _linkController,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'Link tham chiếu (Tùy chọn)',
                hintText: 'https://...',
                prefixIcon: const Icon(Icons.link),
                errorText: !_isLinkValid
                    ? 'Link phải bắt đầu bằng http:// hoặc https:// (tối đa 2000 ký tự)'
                    : null,
              ),
            ),
            if (item.mode == TrackingMode.untilDone &&
                widget.onMarkUntilDoneCompleted != null) ...<Widget>[
              const SizedBox(height: 14),
              if (!_confirmingCompleteForever)
                OutlinedButton.icon(
                  onPressed: _isSaving
                      ? null
                      : () => setState(() => _confirmingCompleteForever = true),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Đánh dấu hoàn thiện vĩnh viễn'),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.trafficGreen.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.trafficGreen.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Xác nhận hoàn thiện vĩnh viễn hạng mục này? Hạng mục sẽ không còn xuất hiện trong danh sách hằng ngày.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          TextButton(
                            onPressed: _isSaving
                                ? null
                                : () => setState(
                                    () => _confirmingCompleteForever = false,
                                  ),
                            child: const Text('Hủy'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed:
                                _isSaving ? null : _handleCompleteForever,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.trafficGreen,
                            ),
                            child: const Text('Xác nhận hoàn thiện'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 16),
            if (_submitErrorMessage != null) ...<Widget>[
              Text(
                _submitErrorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                ),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: _canSave ? _handleSave : null,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('Lưu cập nhật'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.subtitle,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      label: '$label - $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? color
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected ? color : theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ),
    );
  }
}
