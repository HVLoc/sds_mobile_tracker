import 'firestore_timestamp_helper.dart';

/// Represents a tracked mobile project (e.g. `SUPERAPP`, `CA`).
class ProjectModel {
  const ProjectModel({
    required this.id,
    required this.name,
    required this.code,
    this.isActive = true,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String code;
  final bool isActive;
  final DateTime createdAt;

  /// Creates a [ProjectModel] from Firestore or JSON map data.
  factory ProjectModel.fromMap(Map<String, dynamic> map, String docId) {
    return ProjectModel(
      id: resolveDocId(map, docId),
      name: map['name'] as String? ?? '',
      code: map['code'] as String? ?? '',
      isActive: map['isActive'] as bool? ?? true,
      createdAt: parseRequiredDateTime(map['createdAt']),
    );
  }

  /// Serializes this project to a Firestore-compatible map.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'code': code,
      'isActive': isActive,
      'createdAt': toFirestoreTimestamp(createdAt),
    };
  }

  /// Returns a copy of this project with the specified fields updated.
  ProjectModel copyWith({
    String? id,
    String? name,
    String? code,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
