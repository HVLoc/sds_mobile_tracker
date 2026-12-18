import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/services/secure_storage_service.dart';
import 'package:sds_mobile_tracker/core/utils/report_formatter.dart';
import 'package:sds_mobile_tracker/data/models/daily_update_log_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/services/jira_service.dart';
import 'package:sds_mobile_tracker/data/services/telegram_service.dart';

class MockDio extends Mock implements Dio {}

class MockSecureStorageService extends Mock implements SecureStorageService {}

void main() {
  late MockDio mockDio;
  late MockSecureStorageService mockSecureStorage;

  setUpAll(() {
    registerFallbackValue(Options());
  });

  setUp(() {
    mockDio = MockDio();
    mockSecureStorage = MockSecureStorageService();
  });

  group('TelegramService', () {
    test('sendMessage posts Markdown payload and returns true on 200', () async {
      when(
        () => mockDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: ''),
          statusCode: 200,
          data: {'ok': true},
        ),
      );

      final service = TelegramService(
        dio: mockDio,
        secureStorage: mockSecureStorage,
      );

      final result = await service.sendMessage(
        botToken: 'TOKEN',
        chatId: '-100123456',
        markdownText: '*Hello* world',
      );

      expect(result, isTrue);
      verify(
        () => mockDio.post<dynamic>(
          'https://api.telegram.org/botTOKEN/sendMessage',
          data: {
            'chat_id': '-100123456',
            'text': '*Hello* world',
            'parse_mode': 'Markdown',
          },
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('sendMessage returns false on DioException', () async {
      when(
        () => mockDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenThrow(
        DioException(requestOptions: RequestOptions(path: '')),
      );

      final service = TelegramService(
        dio: mockDio,
        secureStorage: mockSecureStorage,
      );

      final result = await service.sendMessage(
        botToken: 'TOKEN',
        chatId: '-100123456',
        markdownText: 'Test',
      );

      expect(result, isFalse);
    });

    test('sendYellowRedAlert reads botToken from SecureStorageService and sends formatted alert', () async {
      when(() => mockSecureStorage.getTelegramBotToken())
          .thenAnswer((_) async => 'SECRET_BOT_TOKEN');
      when(
        () => mockDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: ''),
          statusCode: 200,
          data: {'ok': true},
        ),
      );

      final service = TelegramService(
        dio: mockDio,
        secureStorage: mockSecureStorage,
      );

      final now = DateTime(2026, 12, 18, 10, 0);
      final item = TrackingItemModel(
        id: 'item_1',
        title: 'Release Checklist',
        category: 'Vận hành & Deadline',
        description: 'Check release',
        picName: 'Lộc',
        createdAt: now,
        updatedAt: now,
      );
      final log = DailyUpdateLogModel(
        id: 'item_1_2026-12-18',
        itemId: 'item_1',
        date: '2026-12-18',
        status: TrafficLightStatus.red,
        note: 'Blocked by Apple review',
        createdAt: now,
        updatedAt: now,
      );

      final result = await service.sendYellowRedAlert(
        item: item,
        log: log,
        chatId: '-100999',
      );

      expect(result, isTrue);
      verify(() => mockSecureStorage.getTelegramBotToken()).called(1);
      final captured = verify(
        () => mockDio.post<dynamic>(
          'https://api.telegram.org/botSECRET_BOT_TOKEN/sendMessage',
          data: captureAny(named: 'data'),
          options: any(named: 'options'),
        ),
      ).captured.single as Map<String, dynamic>;
      expect(captured['chat_id'], '-100999');
      expect(captured['parse_mode'], 'Markdown');
      expect(captured['text'], contains('Release Checklist'));
      expect(captured['text'], contains('RED'));
      expect(captured['text'], contains('Blocked by Apple review'));
    });
  });

  group('JiraService', () {
    test('fetchSummary posts 3 JQL queries with Basic Auth and parses counts and issues', () async {
      final expectedAuth =
          'Basic ${base64Encode(utf8.encode('dev@example.com:jira-token'))}';

      when(
        () => mockDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((invocation) async {
        final data = invocation.namedArguments[#data] as Map<String, dynamic>;
        final jql = data['jql'] as String;

        if (jql.contains('Blocked') || jql.contains('Flagged')) {
          return Response<dynamic>(
            requestOptions: RequestOptions(path: ''),
            statusCode: 200,
            data: {
              'issues': [
                {
                  'key': 'MOB-101',
                  'fields': {
                    'summary': 'Crash on login',
                    'status': {'name': 'Blocked'},
                    'assignee': {'displayName': 'Alice'},
                    'duedate': '2026-12-19',
                  },
                },
              ],
            },
          );
        }

        if (jql.contains('duedate')) {
          return Response<dynamic>(
            requestOptions: RequestOptions(path: ''),
            statusCode: 200,
            data: {
              'issues': [
                {
                  'key': 'MOB-102',
                  'fields': {
                    'summary': 'Push notification fix',
                    'status': {'name': 'In Progress'},
                    'assignee': {'displayName': 'Bob'},
                    'duedate': '2026-12-20',
                  },
                },
                {
                  'key': 'MOB-103',
                  'fields': {
                    'summary': 'Update SDK',
                    'status': {'name': 'To Do'},
                    'duedate': '2026-12-20',
                  },
                },
              ],
            },
          );
        }

        return Response<dynamic>(
          requestOptions: RequestOptions(path: ''),
          statusCode: 200,
          data: {
            'issues': [
              {
                'key': 'MOB-104',
                'fields': {
                  'summary': 'Refactor cache',
                  'status': {'name': 'In Progress'},
                  'assignee': {'displayName': 'Charlie'},
                },
              },
            ],
          },
        );
      });

      final service = JiraService(dio: mockDio);
      final summary = await service.fetchSummary(
        baseUrl: 'https://company.atlassian.net/',
        email: 'dev@example.com',
        apiToken: 'jira-token',
        projectKeys: const ['MOB', 'CORE'],
      );

      expect(summary.hasError, isFalse);
      expect(summary.blockedCount, 1);
      expect(summary.dueSoonCount, 2);
      expect(summary.missingWorklogCount, 1);
      expect(summary.blockedIssues.first.key, 'MOB-101');
      expect(
        summary.blockedIssues.first.browseUrl,
        'https://company.atlassian.net/browse/MOB-101',
      );
      expect(summary.dueSoonIssues.length, 2);
      expect(summary.missingWorklogIssues.first.key, 'MOB-104');

      final verified = verify(
        () => mockDio.post<dynamic>(
          'https://company.atlassian.net/rest/api/3/search/jql',
          data: captureAny(named: 'data'),
          options: captureAny(named: 'options'),
        ),
      );
      verified.called(3);

      final firstOptions = verified.captured[1] as Options;
      expect(firstOptions.headers?['Authorization'], expectedAuth);
    });

    test('fetchSummary returns JiraSummaryModel with errorMessage on DioException', () async {
      when(
        () => mockDio.post<dynamic>(
          any(),
          data: any(named: 'data'),
          options: any(named: 'options'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: ''),
          message: '401 Unauthorized',
        ),
      );

      final service = JiraService(dio: mockDio);
      final summary = await service.fetchSummary(
        baseUrl: 'https://company.atlassian.net',
        email: 'dev@example.com',
        apiToken: 'bad-token',
        projectKeys: const ['MOB'],
      );

      expect(summary.hasError, isTrue);
      expect(summary.errorMessage, isNotEmpty);
    });
  });

  group('ReportFormatter', () {
    test('formatTelegramAlert includes item title, status (YELLOW/RED), and note', () {
      final now = DateTime(2026, 12, 18, 9, 30);
      final item = TrackingItemModel(
        id: 'item_2',
        title: 'Monitor Crash-free Rate',
        category: 'Vận hành & Chất lượng',
        description: 'Check Firebase Crashlytics',
        picName: 'Minh',
        createdAt: now,
        updatedAt: now,
      );
      final log = DailyUpdateLogModel(
        id: 'item_2_2026-12-18',
        itemId: 'item_2',
        date: '2026-12-18',
        status: TrafficLightStatus.yellow,
        note: 'Crash-free dropped to 98.7% on iOS 18',
        linkUrl: 'https://console.firebase.google.com',
        createdAt: now,
        updatedAt: now,
      );

      final text = ReportFormatter.formatTelegramAlert(item: item, log: log);

      expect(text, contains('Monitor Crash-free Rate'));
      expect(text, contains('YELLOW'));
      expect(text, contains('Crash-free dropped to 98.7% on iOS 18'));
    });

    test('formatTelegramAlert escapes Markdown characters in linkUrl, title, picName, and note', () {
      final now = DateTime(2026, 12, 18, 9, 30);
      final item = TrackingItemModel(
        id: 'item_esc',
        title: 'API_v2 *check* [prod]',
        category: 'Vận hành & Chất lượng',
        description: 'Desc',
        picName: 'loc_dev',
        createdAt: now,
        updatedAt: now,
      );
      final log = DailyUpdateLogModel(
        id: 'item_esc_2026-12-18',
        itemId: 'item_esc',
        date: '2026-12-18',
        status: TrafficLightStatus.red,
        note: 'Error in `auth_service`',
        linkUrl: 'https://example.com/my_path?a=1&b=foo_bar*baz[1]',
        createdAt: now,
        updatedAt: now,
      );

      final text = ReportFormatter.formatTelegramAlert(item: item, log: log);

      expect(text, contains(r'API\_v2 \*check\* \[prod]'));
      expect(text, contains(r'loc\_dev'));
      expect(text, contains(r'Error in \`auth\_service\`'));
      expect(
        text,
        contains(r'https://example.com/my\_path?a=1&b=foo\_bar\*baz\[1]'),
      );
    });

    test('formatWeeklyTelegram uses Telegram Markdown v1, escapes fields, and caps under 4096 chars', () {
      final weekStart = DateTime(2026, 12, 14);
      final weekEnd = DateTime(2026, 12, 18);
      final items = <TrackingItemModel>[];
      final logsByKey = <String, DailyUpdateLogModel>{};
      final yellowRedEntries =
          <({TrackingItemModel item, DailyUpdateLogModel log})>[];

      for (var i = 0; i < 60; i++) {
        final item = TrackingItemModel(
          id: 'item_$i',
          title: 'Item_${i}_*check* `[tag]',
          category: 'Vận hành & Deadline',
          description: 'Desc',
          createdAt: weekStart,
          updatedAt: weekStart,
        );
        final log = DailyUpdateLogModel(
          id: 'item_${i}_2026-12-18',
          itemId: 'item_$i',
          date: '2026-12-18',
          status: i == 0 ? TrafficLightStatus.red : TrafficLightStatus.green,
          note: 'Note_$i ${'x' * 80}',
          createdAt: weekEnd,
          updatedAt: weekEnd,
        );
        items.add(item);
        logsByKey[item.id] = log;
        if (i == 0) {
          yellowRedEntries.add((item: item, log: log));
        }
      }

      final telegramReport = ReportFormatter.formatWeeklyTelegram(
        weekStart: weekStart,
        weekEnd: weekEnd,
        overallCompliance: 92.5,
        items: items,
        latestOrAllLogsByKey: logsByKey,
        yellowRedEntries: yellowRedEntries,
      );

      expect(telegramReport.length, lessThanOrEqualTo(4096));
      expect(telegramReport, contains('*Báo cáo Tuần (2026-12-14 → 2026-12-18)*'));
      expect(telegramReport, contains(r'Item\_0\_\*check\* \`\[tag]'));
      expect(telegramReport, contains('... (đã rút gọn)'));
      expect(telegramReport.contains('**'), isFalse);
    });

    test('formatWeeklyMarkdown includes compliance %, Yellow/Red highlights, and item titles', () {
      final weekStart = DateTime(2026, 12, 14);
      final weekEnd = DateTime(2026, 12, 18);
      final item1 = TrackingItemModel(
        id: '1',
        title: 'Sprint Jira Cleanup',
        category: 'Vận hành & Deadline',
        description: 'Sync Jira',
        createdAt: weekStart,
        updatedAt: weekStart,
      );
      final item2 = TrackingItemModel(
        id: '2',
        title: 'Release Build 2.4.0',
        category: 'Dự án trọng điểm',
        description: 'Release',
        createdAt: weekStart,
        updatedAt: weekStart,
      );

      final log1 = DailyUpdateLogModel(
        id: '1_2026-12-18',
        itemId: '1',
        date: '2026-12-18',
        status: TrafficLightStatus.green,
        note: 'All tickets updated',
        createdAt: weekEnd,
        updatedAt: weekEnd,
      );
      final log2 = DailyUpdateLogModel(
        id: '2_2026-12-18',
        itemId: '2',
        date: '2026-12-18',
        status: TrafficLightStatus.red,
        note: 'Waiting for QA sign-off',
        createdAt: weekEnd,
        updatedAt: weekEnd,
      );

      final markdown = ReportFormatter.formatWeeklyMarkdown(
        weekStart: weekStart,
        weekEnd: weekEnd,
        overallCompliance: 87.5,
        items: [item1, item2],
        latestOrAllLogsByKey: {
          '1': log1,
          '2': log2,
        },
        yellowRedEntries: [
          (item: item2, log: log2),
        ],
      );

      expect(markdown, contains('87.5%'));
      expect(markdown, contains('Sprint Jira Cleanup'));
      expect(markdown, contains('Release Build 2.4.0'));
      expect(markdown, contains('RED'));
      expect(markdown, contains('Waiting for QA sign-off'));
    });
  });
}
