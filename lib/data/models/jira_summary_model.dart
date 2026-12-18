/// Lightweight representation of a Jira issue returned by Jira search APIs.
class JiraIssueItem {
  const JiraIssueItem({
    required this.key,
    required this.summary,
    required this.status,
    this.assignee,
    this.dueDate,
    this.browseUrl,
  });

  final String key;
  final String summary;
  final String status;
  final String? assignee;
  final String? dueDate;
  final String? browseUrl;

  /// Parses an issue object from Jira Cloud REST API v3 `/rest/api/3/search/jql`.
  factory JiraIssueItem.fromJiraJson(
    Map<String, dynamic> json, {
    String? baseUrl,
  }) {
    final key = json['key'] as String? ?? '';
    final fields = json['fields'] as Map<String, dynamic>? ?? const {};
    final statusMap = fields['status'] as Map<String, dynamic>?;
    final assigneeMap = fields['assignee'] as Map<String, dynamic>?;

    final normalizedBaseUrl = baseUrl?.replaceAll(RegExp(r'/+$'), '');
    final browseUrl =
        normalizedBaseUrl != null &&
            normalizedBaseUrl.isNotEmpty &&
            key.isNotEmpty
        ? '$normalizedBaseUrl/browse/$key'
        : null;

    return JiraIssueItem(
      key: key,
      summary: fields['summary'] as String? ?? '',
      status: statusMap?['name'] as String? ?? '',
      assignee: assigneeMap?['displayName'] as String?,
      dueDate: fields['duedate'] as String?,
      browseUrl: browseUrl,
    );
  }

  /// Creates a [JiraIssueItem] from a flat map representation.
  factory JiraIssueItem.fromMap(Map<String, dynamic> map) {
    return JiraIssueItem(
      key: map['key'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      status: map['status'] as String? ?? '',
      assignee: map['assignee'] as String?,
      dueDate: map['dueDate'] as String?,
      browseUrl: map['browseUrl'] as String?,
    );
  }

  /// Serializes this issue item to a map.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'key': key,
      'summary': summary,
      'status': status,
      'assignee': assignee,
      'dueDate': dueDate,
      'browseUrl': browseUrl,
    };
  }

  /// Returns a copy of this issue item with the specified fields updated.
  JiraIssueItem copyWith({
    String? key,
    String? summary,
    String? status,
    String? assignee,
    String? dueDate,
    String? browseUrl,
  }) {
    return JiraIssueItem(
      key: key ?? this.key,
      summary: summary ?? this.summary,
      status: status ?? this.status,
      assignee: assignee ?? this.assignee,
      dueDate: dueDate ?? this.dueDate,
      browseUrl: browseUrl ?? this.browseUrl,
    );
  }
}

/// Aggregated Jira health snapshot displayed on tracking item #6.
class JiraSummaryModel {
  const JiraSummaryModel({
    this.blockedCount = 0,
    this.dueSoonCount = 0,
    this.missingWorklogCount = 0,
    this.blockedIssues = const <JiraIssueItem>[],
    this.dueSoonIssues = const <JiraIssueItem>[],
    this.missingWorklogIssues = const <JiraIssueItem>[],
    required this.fetchedAt,
    this.errorMessage,
  });

  final int blockedCount;
  final int dueSoonCount;
  final int missingWorklogCount;
  final List<JiraIssueItem> blockedIssues;
  final List<JiraIssueItem> dueSoonIssues;
  final List<JiraIssueItem> missingWorklogIssues;
  final DateTime fetchedAt;
  final String? errorMessage;

  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;

  int get totalAttentionCount =>
      blockedCount + dueSoonCount + missingWorklogCount;

  /// Returns a copy of this summary with the specified fields updated.
  JiraSummaryModel copyWith({
    int? blockedCount,
    int? dueSoonCount,
    int? missingWorklogCount,
    List<JiraIssueItem>? blockedIssues,
    List<JiraIssueItem>? dueSoonIssues,
    List<JiraIssueItem>? missingWorklogIssues,
    DateTime? fetchedAt,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return JiraSummaryModel(
      blockedCount: blockedCount ?? this.blockedCount,
      dueSoonCount: dueSoonCount ?? this.dueSoonCount,
      missingWorklogCount: missingWorklogCount ?? this.missingWorklogCount,
      blockedIssues: blockedIssues ?? this.blockedIssues,
      dueSoonIssues: dueSoonIssues ?? this.dueSoonIssues,
      missingWorklogIssues: missingWorklogIssues ?? this.missingWorklogIssues,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }
}
