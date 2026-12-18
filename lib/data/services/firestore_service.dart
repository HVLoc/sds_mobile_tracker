import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

import '../models/daily_update_log_model.dart';
import '../models/project_model.dart';
import '../models/schedule_config_model.dart';
import '../models/tracking_item_model.dart';
import '../seed/default_seed_data.dart';

/// Firestore persistence and real-time stream service for user-scoped data.
class FirestoreService extends GetxService {
  FirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String _usersCollection = 'users';
  static const String _projectsCollection = 'projects';
  static const String _trackingItemsCollection = 'tracking_items';
  static const String _dailyLogsCollection = 'daily_update_logs';
  static const String _scheduleConfigsCollection = 'schedule_configs';
  static const String _defaultConfigDocId = 'default';

  /// Enables Firestore local offline persistence.
  void enableOfflinePersistence() {
    _firestore.settings = const Settings(persistenceEnabled: true);
  }

  DocumentReference<Map<String, dynamic>> _userDocRef(String uid) =>
      _firestore.collection(_usersCollection).doc(uid);

  CollectionReference<Map<String, dynamic>> _projectsRef(String uid) =>
      _userDocRef(uid).collection(_projectsCollection);

  CollectionReference<Map<String, dynamic>> _trackingItemsRef(String uid) =>
      _userDocRef(uid).collection(_trackingItemsCollection);

  CollectionReference<Map<String, dynamic>> _logsRef(String uid) =>
      _userDocRef(uid).collection(_dailyLogsCollection);

  CollectionReference<Map<String, dynamic>> _scheduleConfigsRef(String uid) =>
      _userDocRef(uid).collection(_scheduleConfigsCollection);

  /// Creates or updates the user's root profile document while preserving
  /// immutable `createdAt` on updates to satisfy `firestore.rules`.
  Future<void> ensureUserProfile(User user) async {
    final docRef = _userDocRef(user.uid);
    final snapshot = await docRef.get();

    final trimmedEmail = user.email?.trim();
    final email = (trimmedEmail != null && trimmedEmail.isNotEmpty)
        ? trimmedEmail
        : null;
    final rawName = user.displayName?.trim() ?? '';
    final displayName = rawName.length > 100
        ? rawName.substring(0, 100)
        : rawName;

    final payload = <String, dynamic>{
      'uid': user.uid,
      'email': email,
      'displayName': displayName,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (!snapshot.exists) {
      payload['createdAt'] = FieldValue.serverTimestamp();
      await docRef.set(payload);
    } else {
      await docRef.update(payload);
    }
  }

  /// Seeds 2 default projects, 10 default tracking items, and default schedule
  /// configuration in a single [WriteBatch] when `tracking_items` is empty.
  Future<void> seedDefaultDataIfEmpty(String uid, {DateTime? now}) async {
    final existing = await _trackingItemsRef(uid).limit(1).get();
    if (existing.docs.isNotEmpty) {
      return;
    }

    final timestamp = now ?? DateTime.now();
    final batch = _firestore.batch();

    for (final project in DefaultSeedData.defaultProjects(timestamp)) {
      batch.set(_projectsRef(uid).doc(project.id), project.toMap());
    }

    for (final item in DefaultSeedData.defaultItems(timestamp)) {
      batch.set(_trackingItemsRef(uid).doc(item.id), item.toMap());
    }

    final defaultConfig = ScheduleConfigModel(
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    batch.set(
      _scheduleConfigsRef(uid).doc(_defaultConfigDocId),
      defaultConfig.toMap(),
    );

    await batch.commit();
  }

  /// Watches all projects for [uid], sorted client-side by `createdAt`.
  Stream<List<ProjectModel>> watchProjects(String uid) {
    return _projectsRef(uid).snapshots().map((snapshot) {
      final projects = snapshot.docs
          .map((doc) => ProjectModel.fromMap(doc.data(), doc.id))
          .toList();
      projects.sort((a, b) {
        final dateCmp = a.createdAt.compareTo(b.createdAt);
        return dateCmp != 0 ? dateCmp : a.name.compareTo(b.name);
      });
      return projects;
    });
  }

  /// Creates or updates a project document.
  Future<void> saveProject(String uid, ProjectModel project) {
    return _projectsRef(uid).doc(project.id).set(project.toMap());
  }

  /// Deletes a project document by [projectId].
  Future<void> deleteProject(String uid, String projectId) {
    return _projectsRef(uid).doc(projectId).delete();
  }

  /// Watches all tracking items for [uid], sorted client-side by `sortOrder`.
  Stream<List<TrackingItemModel>> watchTrackingItems(String uid) {
    return _trackingItemsRef(uid).snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => TrackingItemModel.fromMap(doc.data(), doc.id))
          .toList();
      items.sort((a, b) {
        final orderCmp = a.sortOrder.compareTo(b.sortOrder);
        return orderCmp != 0 ? orderCmp : a.createdAt.compareTo(b.createdAt);
      });
      return items;
    });
  }

  /// Creates or updates a tracking item document.
  Future<void> saveTrackingItem(String uid, TrackingItemModel item) {
    return _trackingItemsRef(uid).doc(item.id).set(item.toMap());
  }

  /// Deletes a tracking item document by [itemId].
  Future<void> deleteTrackingItem(String uid, String itemId) {
    return _trackingItemsRef(uid).doc(itemId).delete();
  }

  /// Watches daily update logs within `[startDateKey, endDateKey]` inclusive,
  /// sorted client-side by `date` then `itemId`.
  Stream<List<DailyUpdateLogModel>> watchLogsInRange(
    String uid,
    String startDateKey,
    String endDateKey,
  ) {
    return _logsRef(uid)
        .where('date', isGreaterThanOrEqualTo: startDateKey)
        .where('date', isLessThanOrEqualTo: endDateKey)
        .snapshots()
        .map((snapshot) {
          final logs = snapshot.docs
              .map((doc) => DailyUpdateLogModel.fromMap(doc.data(), doc.id))
              .toList();
          logs.sort((a, b) {
            final dateCmp = a.date.compareTo(b.date);
            return dateCmp != 0 ? dateCmp : a.itemId.compareTo(b.itemId);
          });
          return logs;
        });
  }

  /// Watches daily update logs from [startDateKey] onward (inclusive),
  /// sorted client-side by `date` then `itemId`.
  Stream<List<DailyUpdateLogModel>> watchLogsFrom(
    String uid,
    String startDateKey,
  ) {
    return _logsRef(uid)
        .where('date', isGreaterThanOrEqualTo: startDateKey)
        .snapshots()
        .map((snapshot) {
          final logs = snapshot.docs
              .map((doc) => DailyUpdateLogModel.fromMap(doc.data(), doc.id))
              .toList();
          logs.sort((a, b) {
            final dateCmp = a.date.compareTo(b.date);
            return dateCmp != 0 ? dateCmp : a.itemId.compareTo(b.itemId);
          });
          return logs;
        });
  }

  /// Saves a daily update log after enforcing the Daily Update Gate note check.
  ///
  /// Throws [ArgumentError] if [log.note] is empty or whitespace-only.
  Future<void> saveDailyLog(String uid, DailyUpdateLogModel log) {
    if (!DailyUpdateLogModel.isValidNote(log.note)) {
      throw ArgumentError.value(
        log.note,
        'log.note',
        'Daily update note must not be empty or whitespace-only.',
      );
    }
    return _logsRef(uid).doc(log.id).set(log.toMap());
  }

  /// Watches the user's schedule configuration, falling back to defaults when
  /// the document has not been created yet.
  Stream<ScheduleConfigModel> watchScheduleConfig(String uid) {
    return _scheduleConfigsRef(uid).doc(_defaultConfigDocId).snapshots().map((
      doc,
    ) {
      final data = doc.data();
      if (!doc.exists || data == null) {
        return const ScheduleConfigModel();
      }
      return ScheduleConfigModel.fromMap(data, doc.id);
    });
  }

  /// Saves the user's schedule configuration using merge semantics so
  /// immutable server fields such as `createdAt` are preserved.
  Future<void> saveScheduleConfig(String uid, ScheduleConfigModel config) {
    final docId = config.id.isNotEmpty ? config.id : _defaultConfigDocId;
    return _scheduleConfigsRef(
      uid,
    ).doc(docId).set(config.toMap(), SetOptions(merge: true));
  }

  /// Persists the device FCM token onto the user's profile document.
  Future<void> saveFcmToken(String uid, String token) {
    return _userDocRef(uid).set(<String, dynamic>{
      'uid': uid,
      'fcmToken': token,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
