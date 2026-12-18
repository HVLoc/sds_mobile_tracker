import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../core/services/secure_storage_service.dart';
import '../../core/utils/report_formatter.dart';
import '../models/daily_update_log_model.dart';
import '../models/tracking_item_model.dart';

/// Sends Markdown alerts and weekly summaries to Telegram Bot API.
class TelegramService extends GetxService {
  TelegramService({
    Dio? dio,
    SecureStorageService? secureStorage,
  }) : _dio = dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 15),
             ),
           ),
       _secureStorage = secureStorage;

  final Dio _dio;
  final SecureStorageService? _secureStorage;

  SecureStorageService? get _resolvedSecureStorage {
    if (_secureStorage != null) {
      return _secureStorage;
    }
    if (Get.isRegistered<SecureStorageService>()) {
      return Get.find<SecureStorageService>();
    }
    return null;
  }

  /// Sends [markdownText] to [chatId] using [botToken] via Telegram Bot API.
  Future<bool> sendMessage({
    required String botToken,
    required String chatId,
    required String markdownText,
    String? parseMode = 'Markdown',
  }) async {
    final cleanToken = botToken.trim();
    final cleanChatId = chatId.trim();
    if (cleanToken.isEmpty ||
        cleanChatId.isEmpty ||
        markdownText.trim().isEmpty) {
      return false;
    }

    try {
      final payload = <String, dynamic>{
        'chat_id': cleanChatId,
        'text': markdownText,
        if (parseMode != null && parseMode.isNotEmpty) 'parse_mode': parseMode,
      };
      final response = await _dio.post<dynamic>(
        'https://api.telegram.org/bot$cleanToken/sendMessage',
        data: payload,
        options: Options(
          contentType: Headers.jsonContentType,
        ),
      );
      final statusCode = response.statusCode ?? 0;
      return statusCode >= 200 && statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Formats and sends a Yellow/Red status alert using the stored bot token.
  Future<bool> sendYellowRedAlert({
    required TrackingItemModel item,
    required DailyUpdateLogModel log,
    required String chatId,
  }) async {
    final storage = _resolvedSecureStorage;
    if (storage == null) {
      return false;
    }

    final botToken = await storage.getTelegramBotToken();
    if (botToken == null || botToken.trim().isEmpty) {
      return false;
    }

    final markdownText = ReportFormatter.formatTelegramAlert(
      item: item,
      log: log,
    );
    return sendMessage(
      botToken: botToken,
      chatId: chatId,
      markdownText: markdownText,
    );
  }
}
