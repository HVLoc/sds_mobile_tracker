import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/jira_summary_model.dart';
import 'settings_controller.dart';

/// Tab 4: Workday Reminder Schedule, Holidays, Telegram Bot, Jira Cloud API,
/// and Account Settings.
class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  static const Map<int, String> _weekdayLabels = <int, String>{
    DateTime.monday: 'T2',
    DateTime.tuesday: 'T3',
    DateTime.wednesday: 'T4',
    DateTime.thursday: 'T5',
    DateTime.friday: 'T6',
    DateTime.saturday: 'T7',
    DateTime.sunday: 'CN',
  };

  static const Map<int, String> _weekdayFullLabels = <int, String>{
    DateTime.monday: 'Thứ 2',
    DateTime.tuesday: 'Thứ 3',
    DateTime.wednesday: 'Thứ 4',
    DateTime.thursday: 'Thứ 5',
    DateTime.friday: 'Thứ 6',
    DateTime.saturday: 'Thứ 7',
    DateTime.sunday: 'Chủ nhật',
  };

  late final SettingsController _controller;
  late final TextEditingController _telegramBotTokenController;
  late final TextEditingController _telegramChatIdController;
  late final TextEditingController _jiraBaseUrlController;
  late final TextEditingController _jiraEmailController;
  late final TextEditingController _jiraProjectKeysController;
  late final TextEditingController _jiraApiTokenController;

  String _lastSyncedTelegramToken = '';
  String _lastSyncedTelegramChatId = '';
  String _lastSyncedJiraBaseUrl = '';
  String _lastSyncedJiraEmail = '';
  String _lastSyncedJiraProjectKeys = '';
  String _lastSyncedJiraApiToken = '';

  bool _obscureTelegramToken = true;
  bool _obscureJiraToken = true;
  Worker? _configRevisionWorker;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<SettingsController>();

    _lastSyncedTelegramToken = _controller.telegramBotToken.value;
    _lastSyncedTelegramChatId = _controller.telegramChatId.value;
    _lastSyncedJiraBaseUrl = _controller.jiraBaseUrl.value;
    _lastSyncedJiraEmail = _controller.jiraEmail.value;
    _lastSyncedJiraProjectKeys = SettingsController.formatProjectKeys(
      _controller.jiraProjectKeys,
    );
    _lastSyncedJiraApiToken = _controller.jiraApiToken.value;

    _telegramBotTokenController = TextEditingController(
      text: _lastSyncedTelegramToken,
    );
    _telegramChatIdController = TextEditingController(
      text: _lastSyncedTelegramChatId,
    );
    _jiraBaseUrlController = TextEditingController(
      text: _lastSyncedJiraBaseUrl,
    );
    _jiraEmailController = TextEditingController(text: _lastSyncedJiraEmail);
    _jiraProjectKeysController = TextEditingController(
      text: _lastSyncedJiraProjectKeys,
    );
    _jiraApiTokenController = TextEditingController(
      text: _lastSyncedJiraApiToken,
    );

    _configRevisionWorker = ever<int>(_controller.configRevision, (_) {
      _syncControllersIfUnmodified();
    });
  }

  void _syncControllersIfUnmodified() {
    if (!mounted) {
      return;
    }

    final nextTelegramToken = _controller.telegramBotToken.value;
    if (_telegramBotTokenController.text == _lastSyncedTelegramToken) {
      _telegramBotTokenController.text = nextTelegramToken;
    }
    _lastSyncedTelegramToken = nextTelegramToken;

    final nextTelegramChatId = _controller.telegramChatId.value;
    if (_telegramChatIdController.text == _lastSyncedTelegramChatId) {
      _telegramChatIdController.text = nextTelegramChatId;
    }
    _lastSyncedTelegramChatId = nextTelegramChatId;

    final nextJiraBaseUrl = _controller.jiraBaseUrl.value;
    if (_jiraBaseUrlController.text == _lastSyncedJiraBaseUrl) {
      _jiraBaseUrlController.text = nextJiraBaseUrl;
    }
    _lastSyncedJiraBaseUrl = nextJiraBaseUrl;

    final nextJiraEmail = _controller.jiraEmail.value;
    if (_jiraEmailController.text == _lastSyncedJiraEmail) {
      _jiraEmailController.text = nextJiraEmail;
    }
    _lastSyncedJiraEmail = nextJiraEmail;

    final nextJiraProjectKeys = SettingsController.formatProjectKeys(
      _controller.jiraProjectKeys,
    );
    if (_jiraProjectKeysController.text == _lastSyncedJiraProjectKeys) {
      _jiraProjectKeysController.text = nextJiraProjectKeys;
    }
    _lastSyncedJiraProjectKeys = nextJiraProjectKeys;

    final nextJiraApiToken = _controller.jiraApiToken.value;
    if (_jiraApiTokenController.text == _lastSyncedJiraApiToken) {
      _jiraApiTokenController.text = nextJiraApiToken;
    }
    _lastSyncedJiraApiToken = nextJiraApiToken;
  }

  @override
  void dispose() {
    _configRevisionWorker?.dispose();
    _telegramBotTokenController.dispose();
    _telegramChatIdController.dispose();
    _jiraBaseUrlController.dispose();
    _jiraEmailController.dispose();
    _jiraProjectKeysController.dispose();
    _jiraApiTokenController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) {
      return;
    }
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colorScheme.error : null,
      ),
    );
  }

  Future<void> _pickTime({
    required String currentValue,
    required ValueChanged<String> onSelected,
  }) async {
    final initial = _parseTimeOfDay(currentValue);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) {
      return;
    }
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    onSelected('$hh:$mm');
  }

  Future<void> _pickHolidayDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked != null) {
      _controller.addHoliday(picked);
    }
  }

  Future<void> _handleSaveSchedule() async {
    final ok = await _controller.saveScheduleAndReschedule(
      workingDays: _controller.workingDays.toList(),
      holidays: _controller.holidays.toList(),
      morningTime: _controller.morningTime.value,
      eodTime: _controller.eodTime.value,
      weeklyDay: _controller.weeklyDay.value,
      weeklyTime: _controller.weeklyTime.value,
    );
    if (ok) {
      _showSnackBar('Đã lưu lịch nhắc & cập nhật thông báo 14 ngày tới.');
    } else {
      _showSnackBar(
        _controller.lastErrorMessage.value ?? 'Không thể lưu lịch nhắc.',
        isError: true,
      );
    }
  }

  Future<void> _handleSaveTelegram() async {
    final ok = await _controller.saveTelegramConfig(
      enabled: _controller.telegramEnabled.value,
      chatId: _telegramChatIdController.text,
      notifyOnYellowRed: _controller.notifyOnYellowRed.value,
      botToken: _telegramBotTokenController.text,
    );
    if (ok) {
      _lastSyncedTelegramToken = _controller.telegramBotToken.value;
      _lastSyncedTelegramChatId = _controller.telegramChatId.value;
      _showSnackBar('Đã lưu cấu hình Telegram (Bot Token lưu an toàn trên thiết bị).');
    } else {
      _showSnackBar(
        _controller.lastErrorMessage.value ?? 'Không thể lưu cấu hình Telegram.',
        isError: true,
      );
    }
  }

  Future<void> _handleTestTelegram() async {
    final ok = await _controller.testTelegramConnection(
      botToken: _telegramBotTokenController.text,
      chatId: _telegramChatIdController.text,
    );
    if (ok) {
      _showSnackBar('Gửi tin nhắn thử Telegram thành công!');
    } else {
      _showSnackBar(
        'Gửi tin nhắn thử thất bại. Kiểm tra lại Bot Token & Chat ID.',
        isError: true,
      );
    }
  }

  Future<void> _handleSaveJira() async {
    final keys = SettingsController.parseProjectKeys(
      _jiraProjectKeysController.text,
    );
    final ok = await _controller.saveJiraConfig(
      enabled: _controller.jiraEnabled.value,
      baseUrl: _jiraBaseUrlController.text,
      email: _jiraEmailController.text,
      projectKeys: keys,
      apiToken: _jiraApiTokenController.text,
    );
    if (ok) {
      _lastSyncedJiraBaseUrl = _controller.jiraBaseUrl.value;
      _lastSyncedJiraEmail = _controller.jiraEmail.value;
      _lastSyncedJiraProjectKeys = SettingsController.formatProjectKeys(
        _controller.jiraProjectKeys,
      );
      _lastSyncedJiraApiToken = _controller.jiraApiToken.value;
      _showSnackBar('Đã lưu cấu hình Jira (API Token lưu an toàn trên thiết bị).');
    } else {
      _showSnackBar(
        _controller.lastErrorMessage.value ?? 'Không thể lưu cấu hình Jira.',
        isError: true,
      );
    }
  }

  Future<void> _handleTestJira() async {
    final keys = SettingsController.parseProjectKeys(
      _jiraProjectKeysController.text,
    );
    final summary = await _controller.testJiraConnection(
      baseUrl: _jiraBaseUrlController.text,
      email: _jiraEmailController.text,
      apiToken: _jiraApiTokenController.text,
      projectKeys: keys,
    );
    if (!summary.hasError) {
      _showSnackBar('Kết nối Jira Cloud thành công!');
    } else {
      _showSnackBar(
        summary.errorMessage ?? 'Kết nối Jira thất bại.',
        isError: true,
      );
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận đăng xuất'),
        content: const Text(
          'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản hiện tại?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: Obx(() {
        final workingDays = _controller.workingDays.toList();
        final holidays = _controller.holidays.toList();
        final morningTime = _controller.morningTime.value;
        final eodTime = _controller.eodTime.value;
        final weeklyDay = _controller.weeklyDay.value;
        final weeklyTime = _controller.weeklyTime.value;
        final telegramEnabled = _controller.telegramEnabled.value;
        final notifyYellowRed = _controller.notifyOnYellowRed.value;
        final jiraEnabled = _controller.jiraEnabled.value;
        final user = _controller.currentUser;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: <Widget>[
            _SectionHeader(
              title: 'Lịch nhắc (Thứ 2–Thứ 6)',
              icon: Icons.notifications_active_outlined,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _TimePickerTile(
                      label: 'Nhắc đầu ngày',
                      subtitle: 'Mở app rà soát checklist hôm nay',
                      timeValue: morningTime,
                      icon: Icons.wb_sunny_outlined,
                      onTap: () => _pickTime(
                        currentValue: morningTime,
                        onSelected: (v) => _controller.morningTime.value = v,
                      ),
                    ),
                    const Divider(height: 16),
                    _TimePickerTile(
                      label: 'Nhắc cuối ngày (EOD)',
                      subtitle: 'Tự hủy nếu đã cập nhật đủ trong ngày',
                      timeValue: eodTime,
                      icon: Icons.nightlight_outlined,
                      onTap: () => _pickTime(
                        currentValue: eodTime,
                        onSelected: (v) => _controller.eodTime.value = v,
                      ),
                    ),
                    const Divider(height: 16),
                    _TimePickerTile(
                      label: 'Giờ tổng kết tuần',
                      subtitle: 'Nhắc xem báo cáo & xuất tuần',
                      timeValue: weeklyTime,
                      icon: Icons.analytics_outlined,
                      onTap: () => _pickTime(
                        currentValue: weeklyTime,
                        onSelected: (v) => _controller.weeklyTime.value = v,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey<int>(weeklyDay),
                      initialValue: weeklyDay,
                      decoration: const InputDecoration(
                        labelText: 'Ngày tổng kết tuần',
                        prefixIcon: Icon(Icons.event_repeat_outlined),
                      ),
                      items: _weekdayFullLabels.entries
                          .map(
                            (entry) => DropdownMenuItem<int>(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          _controller.weeklyDay.value = value;
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Ngày làm việc trong tuần',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _weekdayLabels.entries.map((entry) {
                        final selected = workingDays.contains(entry.key);
                        return FilterChip(
                          label: Text(entry.value),
                          selected: selected,
                          onSelected: (_) =>
                              _controller.toggleWorkingDay(entry.key),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Ngày nghỉ lễ (${holidays.length})',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickHolidayDate,
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          label: const Text('Thêm ngày nghỉ'),
                        ),
                      ],
                    ),
                    if (holidays.isEmpty)
                      Text(
                        'Chưa có ngày nghỉ lễ nào được thêm.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: holidays.map((dateKey) {
                          return InputChip(
                            key: ValueKey<String>('holiday_chip_$dateKey'),
                            label: Text(_formatHolidayLabel(dateKey)),
                            onDeleted: () =>
                                _controller.removeHoliday(dateKey),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _controller.isSavingSchedule.value
                            ? null
                            : _handleSaveSchedule,
                        icon: _controller.isSavingSchedule.value
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined, size: 18),
                        label: Text(
                          _controller.isSavingSchedule.value
                              ? 'Đang lưu...'
                              : 'Lưu lịch nhắc',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _SectionHeader(
              title: 'Telegram Bot',
              icon: Icons.send_outlined,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Bật tích hợp Telegram'),
                      subtitle: const Text(
                        'Gửi cảnh báo Vàng/Đỏ và báo cáo tổng kết tuần',
                      ),
                      value: telegramEnabled,
                      onChanged: (value) {
                        _controller.telegramEnabled.value = value;
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _telegramBotTokenController,
                      obscureText: _obscureTelegramToken,
                      decoration: InputDecoration(
                        labelText: 'Bot Token',
                        hintText: '123456:ABC-DEF...',
                        helperText:
                            'Lưu riêng trong SecureStorage trên thiết bị (không đồng bộ Firestore)',
                        prefixIcon: const Icon(Icons.vpn_key_outlined),
                        suffixIcon: IconButton(
                          tooltip: _obscureTelegramToken
                              ? 'Hiện token'
                              : 'Ẩn token',
                          onPressed: () {
                            setState(() {
                              _obscureTelegramToken = !_obscureTelegramToken;
                            });
                          },
                          icon: Icon(
                            _obscureTelegramToken
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _telegramChatIdController,
                      decoration: const InputDecoration(
                        labelText: 'Chat ID',
                        hintText: '-1001234567890 hoặc ID cá nhân',
                        prefixIcon: Icon(Icons.chat_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Cảnh báo khi trạng thái Vàng / Đỏ'),
                      subtitle: const Text(
                        'Tự động báo Telegram ngay khi log Vàng hoặc Đỏ',
                      ),
                      value: notifyYellowRed,
                      onChanged: (value) {
                        _controller.notifyOnYellowRed.value = value;
                      },
                    ),
                    if (_controller.lastTelegramTestSuccess.value !=
                        null) ...<Widget>[
                      const SizedBox(height: 6),
                      _StatusBanner(
                        isSuccess: _controller.lastTelegramTestSuccess.value!,
                        message: _controller.lastTelegramTestSuccess.value!
                            ? 'Kết nối Telegram thành công.'
                            : 'Không thể gửi tin nhắn thử tới Telegram.',
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _controller.isTestingTelegram.value
                                ? null
                                : _handleTestTelegram,
                            icon: _controller.isTestingTelegram.value
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.mark_chat_read_outlined, size: 18),
                            label: const Text(
                              'Gửi tin nhắn thử',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _controller.isSavingTelegram.value
                                ? null
                                : _handleSaveTelegram,
                            icon: _controller.isSavingTelegram.value
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined, size: 18),
                            label: const Text(
                              'Lưu Telegram',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _SectionHeader(
              title: 'Jira Cloud API',
              icon: Icons.integration_instructions_outlined,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Bật tích hợp Jira Cloud'),
                      subtitle: const Text(
                        'Hiển thị thẻ tóm tắt Jira tại hạng mục #6',
                      ),
                      value: jiraEnabled,
                      onChanged: (value) {
                        _controller.jiraEnabled.value = value;
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _jiraBaseUrlController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Base URL',
                        hintText: 'https://your-domain.atlassian.net',
                        prefixIcon: Icon(Icons.link_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _jiraEmailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        hintText: 'name@company.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _jiraProjectKeysController,
                      decoration: const InputDecoration(
                        labelText: 'Project Keys',
                        hintText: 'SDS, CA, MOBILE (phân tách bằng dấu phẩy)',
                        prefixIcon: Icon(Icons.folder_copy_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _jiraApiTokenController,
                      obscureText: _obscureJiraToken,
                      decoration: InputDecoration(
                        labelText: 'API Token',
                        hintText: 'Atlassian API Token',
                        helperText:
                            'Lưu riêng trong SecureStorage trên thiết bị (không đồng bộ Firestore)',
                        prefixIcon: const Icon(Icons.key_outlined),
                        suffixIcon: IconButton(
                          tooltip: _obscureJiraToken
                              ? 'Hiện token'
                              : 'Ẩn token',
                          onPressed: () {
                            setState(() {
                              _obscureJiraToken = !_obscureJiraToken;
                            });
                          },
                          icon: Icon(
                            _obscureJiraToken
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    if (_controller.lastJiraTestSummary.value !=
                        null) ...<Widget>[
                      const SizedBox(height: 12),
                      _JiraTestResultBanner(
                        summary: _controller.lastJiraTestSummary.value!,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _controller.isTestingJira.value
                                ? null
                                : _handleTestJira,
                            icon: _controller.isTestingJira.value
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.wifi_tethering, size: 18),
                            label: const Text(
                              'Kiểm tra kết nối',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _controller.isSavingJira.value
                                ? null
                                : _handleSaveJira,
                            icon: _controller.isSavingJira.value
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined, size: 18),
                            label: const Text(
                              'Lưu Jira',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _SectionHeader(
              title: 'Tài khoản',
              icon: Icons.person_outline,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        CircleAvatar(
                          backgroundColor: colorScheme.primaryContainer,
                          foregroundColor: colorScheme.onPrimaryContainer,
                          child: const Icon(Icons.person),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                (user?.displayName?.trim().isNotEmpty ?? false)
                                    ? user!.displayName!.trim()
                                    : 'Tài khoản SDS Tracker',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                (user?.email?.trim().isNotEmpty ?? false)
                                    ? user!.email!.trim()
                                    : 'Chưa có email',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _controller.isSigningOut.value
                            ? null
                            : _confirmSignOut,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.error,
                          side: BorderSide(
                            color: colorScheme.error.withValues(alpha: 0.5),
                          ),
                        ),
                        icon: _controller.isSigningOut.value
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.logout),
                        label: Text(
                          _controller.isSigningOut.value
                              ? 'Đang đăng xuất...'
                              : 'Đăng xuất',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  TimeOfDay _parseTimeOfDay(String hhMm) {
    final parts = hhMm.split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        return TimeOfDay(hour: h, minute: m);
      }
    }
    return const TimeOfDay(hour: 9, minute: 0);
  }

  String _formatHolidayLabel(String dateKey) {
    final parsed = DateTime.tryParse(dateKey);
    if (parsed == null) {
      return dateKey;
    }
    return DateFormat('dd/MM/yyyy').format(parsed);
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

class _TimePickerTile extends StatelessWidget {
  const _TimePickerTile({
    required this.label,
    required this.subtitle,
    required this.timeValue,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final String timeValue;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Icon(icon, color: colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                timeValue,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.isSuccess, required this.message});

  final bool isSuccess;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isSuccess ? AppTheme.trafficGreen : AppTheme.trafficRed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isSuccess ? Icons.check_circle_outline : Icons.error_outline,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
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

class _JiraTestResultBanner extends StatelessWidget {
  const _JiraTestResultBanner({required this.summary});

  final JiraSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    if (summary.hasError) {
      return _StatusBanner(
        isSuccess: false,
        message: summary.errorMessage ?? 'Kết nối Jira thất bại.',
      );
    }

    return _StatusBanner(
      isSuccess: true,
      message:
          'Kết nối OK — Blocked: ${summary.blockedCount} • Sắp hạn: ${summary.dueSoonCount} • Thiếu worklog: ${summary.missingWorklogCount}',
    );
  }
}
