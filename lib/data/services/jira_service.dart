import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../models/jira_summary_model.dart';

/// Fetches issue health metrics from Jira Cloud REST API v3 (`/search/jql`).
class JiraService extends GetxService {
  JiraService({Dio? dio})
    : _dio = dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );

  final Dio _dio;

  static const List<String> _defaultFields = <String>[
    'summary',
    'status',
    'assignee',
    'duedate',
  ];

  /// Queries Jira for Blocked/Flagged, Due Soon (<= 2d), and In Progress
  /// issues missing worklogs this week.
  Future<JiraSummaryModel> fetchSummary({
    required String baseUrl,
    required String email,
    required String apiToken,
    required List<String> projectKeys,
  }) async {
    final cleanBaseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanEmail = email.trim();
    final cleanToken = apiToken.trim();

    if (cleanBaseUrl.isEmpty || cleanEmail.isEmpty || cleanToken.isEmpty) {
      return JiraSummaryModel(
        fetchedAt: DateTime.now(),
        errorMessage: 'Missing Jira credentials or base URL.',
      );
    }

    final authHeader =
        'Basic ${base64Encode(utf8.encode('$cleanEmail:$cleanToken'))}';
    final sanitizedKeys = projectKeys
        .map((key) => key.trim())
        .where((key) => key.isNotEmpty)
        .toList();
    final projectClause = sanitizedKeys.isEmpty
        ? ''
        : 'project IN (${sanitizedKeys.join(', ')}) AND ';

    final blockedJql =
        '$projectClause(status = Blocked OR Flagged = Impediment) AND resolution = Unresolved';
    final dueSoonJql =
        '${projectClause}duedate <= 2d AND resolution = Unresolved';
    final missingWorklogJql =
        '${projectClause}status = "In Progress" AND timespent is EMPTY AND updated >= startOfWeek()';

    try {
      final results = await Future.wait<List<JiraIssueItem>>(<Future<List<JiraIssueItem>>>[
        _runJqlSearch(
          cleanBaseUrl: cleanBaseUrl,
          authHeader: authHeader,
          jql: blockedJql,
        ),
        _runJqlSearch(
          cleanBaseUrl: cleanBaseUrl,
          authHeader: authHeader,
          jql: dueSoonJql,
        ),
        _runJqlSearch(
          cleanBaseUrl: cleanBaseUrl,
          authHeader: authHeader,
          jql: missingWorklogJql,
        ),
      ]);

      final blockedIssues = results[0];
      final dueSoonIssues = results[1];
      final missingWorklogIssues = results[2];

      return JiraSummaryModel(
        blockedCount: blockedIssues.length,
        dueSoonCount: dueSoonIssues.length,
        missingWorklogCount: missingWorklogIssues.length,
        blockedIssues: blockedIssues,
        dueSoonIssues: dueSoonIssues,
        missingWorklogIssues: missingWorklogIssues,
        fetchedAt: DateTime.now(),
      );
    } on DioException catch (e) {
      return JiraSummaryModel(
        fetchedAt: DateTime.now(),
        errorMessage: e.message ?? 'Jira request failed.',
      );
    } catch (e) {
      return JiraSummaryModel(
        fetchedAt: DateTime.now(),
        errorMessage: e.toString(),
      );
    }
  }

  Future<List<JiraIssueItem>> _runJqlSearch({
    required String cleanBaseUrl,
    required String authHeader,
    required String jql,
  }) async {
    final response = await _dio.post<dynamic>(
      '$cleanBaseUrl/rest/api/3/search/jql',
      data: <String, dynamic>{
        'jql': jql,
        'maxResults': 50,
        'fields': _defaultFields,
      },
      options: Options(
        headers: <String, dynamic>{
          'Authorization': authHeader,
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    final body = response.data;
    if (body is! Map<String, dynamic>) {
      return const <JiraIssueItem>[];
    }

    final rawIssues = body['issues'];
    if (rawIssues is! List) {
      return const <JiraIssueItem>[];
    }

    return rawIssues
        .whereType<Map<String, dynamic>>()
        .map((issue) => JiraIssueItem.fromJiraJson(issue, baseUrl: cleanBaseUrl))
        .toList();
  }
}
