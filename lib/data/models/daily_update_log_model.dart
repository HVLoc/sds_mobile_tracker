import 'firestore_timestamp_helper.dart';

/// Traffic-light health status required for every daily update log.
enum TrafficLightStatus {
  green('GREEN'),
  yellow('YELLOW'),
  red('RED');

  const TrafficLightStatus(this.value);

  final String value;

  /// Parses a serialized status string, defaulting to [TrafficLightStatus.green].
  static TrafficLightStatus fromValue(String? value) {
    return fromNullableValue(value) ?? TrafficLightStatus.green;
  }

  /// Parses a nullable serialized status string.
  static TrafficLightStatus? fromNullableValue(String? value) {
    if (value == null) {
      return null;
    }
    for (final status in TrafficLightStatus.values) {
      if (status.value == value) {
        return status;
      }
    }
    return null;
  }
}

/// Daily update entry enforcing the Daily Update Gate for a tracking item.
class DailyUpdateLogModel {
  const DailyUpdateLogModel({
    required this.id,
    required this.itemId,
    required this.date,
    required this.status,
    required this.note,
    this.linkUrl,
    this.lastNotifiedStatus,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String itemId;
  final String date;
  final TrafficLightStatus status;
  final String note;
  final String? linkUrl;
  final TrafficLightStatus? lastNotifiedStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Builds the canonical document ID `${itemId}_$date`.
  static String buildId(String itemId, String date) => '${itemId}_$date';

  static final RegExp _httpUrlPattern = RegExp(r'^https?://.+');

  /// Validates that [note] contains meaningful non-whitespace content within
  /// the 5000-character Firestore limit.
  static bool isValidNote(String note) {
    final trimmed = note.trim();
    return trimmed.isNotEmpty && trimmed.length <= 5000;
  }

  /// Validates that [linkUrl] is either empty/null or an `http://`/`https://`
  /// URL up to 2000 characters (matching `firestore.rules`).
  static bool isValidLinkUrl(String? linkUrl) {
    if (linkUrl == null) {
      return true;
    }
    final trimmed = linkUrl.trim();
    if (trimmed.isEmpty) {
      return true;
    }
    return trimmed.length <= 2000 && _httpUrlPattern.hasMatch(trimmed);
  }

  /// Creates a [DailyUpdateLogModel] from Firestore or JSON map data.
  factory DailyUpdateLogModel.fromMap(Map<String, dynamic> map, String docId) {
    final createdAt = parseRequiredDateTime(map['createdAt']);
    return DailyUpdateLogModel(
      id: resolveDocId(map, docId),
      itemId: map['itemId'] as String? ?? '',
      date: map['date'] as String? ?? '',
      status: TrafficLightStatus.fromValue(map['status'] as String?),
      note: map['note'] as String? ?? '',
      linkUrl: emptyToNull(map['linkUrl'] as String?),
      lastNotifiedStatus: TrafficLightStatus.fromNullableValue(
        map['lastNotifiedStatus'] as String?,
      ),
      createdAt: createdAt,
      updatedAt: parseRequiredDateTime(map['updatedAt'], fallback: createdAt),
    );
  }

  /// Serializes this daily log to a Firestore-compatible map.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'itemId': itemId,
      'date': date,
      'status': status.value,
      'note': note,
      'linkUrl': emptyToNull(linkUrl),
      'lastNotifiedStatus': lastNotifiedStatus?.value,
      'createdAt': toFirestoreTimestamp(createdAt),
      'updatedAt': toFirestoreTimestamp(updatedAt),
    };
  }

  /// Returns a copy of this log with the specified fields updated.
  DailyUpdateLogModel copyWith({
    String? id,
    String? itemId,
    String? date,
    TrafficLightStatus? status,
    String? note,
    String? linkUrl,
    bool clearLinkUrl = false,
    TrafficLightStatus? lastNotifiedStatus,
    bool clearLastNotifiedStatus = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DailyUpdateLogModel(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      date: date ?? this.date,
      status: status ?? this.status,
      note: note ?? this.note,
      linkUrl: clearLinkUrl ? null : (linkUrl ?? this.linkUrl),
      lastNotifiedStatus: clearLastNotifiedStatus
          ? null
          : (lastNotifiedStatus ?? this.lastNotifiedStatus),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
