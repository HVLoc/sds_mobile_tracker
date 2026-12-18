import 'package:cloud_firestore/cloud_firestore.dart';

/// Parses a Firestore [Timestamp], [DateTime], ISO-8601 [String], or epoch
/// milliseconds [int] into a [DateTime], or returns `null` if unavailable.
DateTime? parseOptionalDateTime(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value);
  }
  return null;
}

/// Parses a required timestamp field, falling back to [fallback] or Unix epoch.
DateTime parseRequiredDateTime(dynamic value, {DateTime? fallback}) {
  return parseOptionalDateTime(value) ??
      fallback ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

/// Converts [date] to a Firestore [Timestamp].
Timestamp toFirestoreTimestamp(DateTime date) => Timestamp.fromDate(date);

/// Resolves a document ID preferring an explicit non-empty [docId].
String resolveDocId(Map<String, dynamic> map, String docId) {
  if (docId.isNotEmpty) {
    return docId;
  }
  return map['id'] as String? ?? '';
}

/// Normalizes blank optional strings to `null` to satisfy Firestore rules.
String? emptyToNull(String? value) {
  if (value == null) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
