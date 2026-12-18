import 'firestore_timestamp_helper.dart';

/// Scope determining whether a tracking item applies across all projects or one.
enum ProjectScope {
  all('ALL'),
  specific('SPECIFIC');

  const ProjectScope(this.value);

  final String value;

  /// Parses a serialized scope string, defaulting to [ProjectScope.all].
  static ProjectScope fromValue(String? value) {
    for (final scope in ProjectScope.values) {
      if (scope.value == value) {
        return scope;
      }
    }
    return ProjectScope.all;
  }
}

/// Tracking cadence for a checklist item.
enum TrackingMode {
  recurringDaily('RECURRING_DAILY'),
  untilDone('UNTIL_DONE');

  const TrackingMode(this.value);

  final String value;

  /// Parses a serialized tracking mode string, defaulting to
  /// [TrackingMode.recurringDaily].
  static TrackingMode fromValue(String? value) {
    for (final mode in TrackingMode.values) {
      if (mode.value == value) {
        return mode;
      }
    }
    return TrackingMode.recurringDaily;
  }
}

/// Represents one tracked work item in the team's daily checklist.
class TrackingItemModel {
  const TrackingItemModel({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    this.projectScope = ProjectScope.all,
    this.projectId,
    this.mode = TrackingMode.recurringDaily,
    this.isCompletedPermanently = false,
    this.completedAt,
    this.integrationKey,
    this.picName = '',
    this.isActive = true,
    this.isDefault = false,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final ProjectScope projectScope;
  final String? projectId;
  final TrackingMode mode;
  final bool isCompletedPermanently;
  final DateTime? completedAt;
  final String? integrationKey;
  final String picName;
  final bool isActive;
  final bool isDefault;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Creates a [TrackingItemModel] from Firestore or JSON map data.
  factory TrackingItemModel.fromMap(Map<String, dynamic> map, String docId) {
    final createdAt = parseRequiredDateTime(map['createdAt']);
    return TrackingItemModel(
      id: resolveDocId(map, docId),
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? '',
      description: map['description'] as String? ?? '',
      projectScope: ProjectScope.fromValue(map['projectScope'] as String?),
      projectId: emptyToNull(map['projectId'] as String?),
      mode: TrackingMode.fromValue(map['mode'] as String?),
      isCompletedPermanently: map['isCompletedPermanently'] as bool? ?? false,
      completedAt: parseOptionalDateTime(map['completedAt']),
      integrationKey: emptyToNull(map['integrationKey'] as String?),
      picName: map['picName'] as String? ?? '',
      isActive: map['isActive'] as bool? ?? true,
      isDefault: map['isDefault'] as bool? ?? false,
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
      updatedAt: parseRequiredDateTime(map['updatedAt'], fallback: createdAt),
    );
  }

  /// Serializes this tracking item to a Firestore-compatible map.
  Map<String, dynamic> toMap() {
    final normalizedCompletedAt = completedAt;
    return <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'description': description,
      'projectScope': projectScope.value,
      'projectId': emptyToNull(projectId),
      'mode': mode.value,
      'isCompletedPermanently': isCompletedPermanently,
      'completedAt': normalizedCompletedAt != null
          ? toFirestoreTimestamp(normalizedCompletedAt)
          : null,
      'integrationKey': emptyToNull(integrationKey),
      'picName': picName,
      'isActive': isActive,
      'isDefault': isDefault,
      'sortOrder': sortOrder,
      'createdAt': toFirestoreTimestamp(createdAt),
      'updatedAt': toFirestoreTimestamp(updatedAt),
    };
  }

  /// Returns a copy of this item with the specified fields updated.
  TrackingItemModel copyWith({
    String? id,
    String? title,
    String? category,
    String? description,
    ProjectScope? projectScope,
    String? projectId,
    bool clearProjectId = false,
    TrackingMode? mode,
    bool? isCompletedPermanently,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? integrationKey,
    bool clearIntegrationKey = false,
    String? picName,
    bool? isActive,
    bool? isDefault,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TrackingItemModel(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      description: description ?? this.description,
      projectScope: projectScope ?? this.projectScope,
      projectId: clearProjectId ? null : (projectId ?? this.projectId),
      mode: mode ?? this.mode,
      isCompletedPermanently:
          isCompletedPermanently ?? this.isCompletedPermanently,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      integrationKey: clearIntegrationKey
          ? null
          : (integrationKey ?? this.integrationKey),
      picName: picName ?? this.picName,
      isActive: isActive ?? this.isActive,
      isDefault: isDefault ?? this.isDefault,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
