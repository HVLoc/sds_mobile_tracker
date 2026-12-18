import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';

/// Stores sensitive integration credentials locally via platform secure storage
/// instead of persisting plaintext secrets in Firestore.
class SecureStorageService extends GetxService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _telegramBotTokenKey = 'telegram_bot_token';
  static const String _jiraApiTokenKey = 'jira_api_token';

  final FlutterSecureStorage _storage;

  Future<String?> getTelegramBotToken() =>
      _storage.read(key: _telegramBotTokenKey);

  Future<void> setTelegramBotToken(String? token) =>
      _writeOrDelete(_telegramBotTokenKey, token);

  Future<String?> getJiraApiToken() => _storage.read(key: _jiraApiTokenKey);

  Future<void> setJiraApiToken(String? token) =>
      _writeOrDelete(_jiraApiTokenKey, token);

  Future<void> _writeOrDelete(String key, String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _storage.delete(key: key);
    }
    return _storage.write(key: key, value: trimmed);
  }
}
