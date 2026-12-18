import 'package:get/get.dart';

import '../../core/constants/app_constants.dart';
import '../../data/models/project_model.dart';
import '../../data/models/tracking_item_model.dart';
import '../../data/services/firestore_service.dart';
import '../daily_checklist/daily_checklist_controller.dart';
import '../shell/shell_controller.dart';

/// Controller for Tab 2: Managing Tracking Items (including Until-Done mode and
/// permanent completion) and Projects.
class ItemsManagerController extends GetxController {
  ItemsManagerController({
    ShellController? shellController,
    FirestoreService? firestoreService,
    DateTime Function()? nowProvider,
  }) : _shellController = shellController ?? Get.find<ShellController>(),
       _firestoreService = firestoreService ?? Get.find<FirestoreService>(),
       _nowProvider = nowProvider ?? DateTime.now;

  final ShellController _shellController;
  final FirestoreService _firestoreService;
  final DateTime Function() _nowProvider;

  /// Active sub-tab index: `0` = Hạng mục, `1` = Dự án.
  final RxInt selectedSubTab = 0.obs;

  /// Search keyword filtering both tracking items and projects.
  final RxString searchQuery = ''.obs;

  final RxBool isSaving = false.obs;
  int _idSequence = 0;

  List<TrackingItemModel> get allItems => _shellController.trackingItems;

  List<ProjectModel> get allProjects => _shellController.projects;

  /// Tracking items filtered by [searchQuery] (title, category, description,
  /// PIC, or resolved project name/code).
  List<TrackingItemModel> get filteredItems {
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isEmpty) {
      return List<TrackingItemModel>.unmodifiable(allItems);
    }

    return allItems.where((item) {
      final project = resolveProject(item.projectId);
      return item.title.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          item.description.toLowerCase().contains(query) ||
          item.picName.toLowerCase().contains(query) ||
          (project?.name.toLowerCase().contains(query) ?? false) ||
          (project?.code.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  /// Projects filtered by [searchQuery] (name or code).
  List<ProjectModel> get filteredProjects {
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isEmpty) {
      return List<ProjectModel>.unmodifiable(allProjects);
    }

    return allProjects.where((project) {
      return project.name.toLowerCase().contains(query) ||
          project.code.toLowerCase().contains(query);
    }).toList();
  }

  /// Resolves the [ProjectModel] matching [projectId], or returns `null`.
  ProjectModel? resolveProject(String? projectId) {
    if (projectId == null || projectId.isEmpty) {
      return null;
    }
    for (final project in allProjects) {
      if (project.id == projectId) {
        return project;
      }
    }
    return null;
  }

  /// Switches between the Hạng mục (`0`) and Dự án (`1`) sub-tabs.
  void setSubTab(int index) {
    if (index < 0 || index > 1) {
      return;
    }
    selectedSubTab.value = index;
  }

  /// Updates [searchQuery].
  void setSearchQuery(String query) {
    searchQuery.value = query;
  }

  /// Creates or updates a [ProjectModel] in Firestore.
  ///
  /// Returns `true` if validation passed and persistence succeeded.
  Future<bool> saveProject({
    String? existingId,
    required String name,
    required String code,
    required bool isActive,
  }) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      return false;
    }

    final trimmedName = name.trim();
    final trimmedCode = code.trim();
    if (trimmedName.isEmpty ||
        trimmedName.length > 100 ||
        trimmedCode.isEmpty ||
        trimmedCode.length > 30) {
      return false;
    }

    isSaving.value = true;
    try {
      final now = _nowProvider();
      final existingProject = existingId != null
          ? resolveProject(existingId)
          : null;
      final id = (existingId != null && existingId.trim().isNotEmpty)
          ? existingId.trim()
          : _generateId('proj', now);

      final project = ProjectModel(
        id: id,
        name: trimmedName,
        code: trimmedCode,
        isActive: isActive,
        createdAt: existingProject?.createdAt ?? now,
      );

      await _firestoreService.saveProject(uid, project);
      return true;
    } finally {
      isSaving.value = false;
    }
  }

  /// Deletes a project by [projectId].
  Future<void> deleteProject(String projectId) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty || projectId.trim().isEmpty) {
      return;
    }
    await _firestoreService.deleteProject(uid, projectId);
  }

  /// Creates or updates a [TrackingItemModel] in Firestore.
  ///
  /// Returns `true` if validation passed and persistence succeeded.
  Future<bool> saveTrackingItem({
    TrackingItemModel? existing,
    required String title,
    required String category,
    required String description,
    required ProjectScope projectScope,
    String? projectId,
    required TrackingMode mode,
    required String picName,
    required bool isActive,
  }) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      return false;
    }

    final trimmedTitle = title.trim();
    final trimmedCategory = category.trim();
    final trimmedDescription = description.trim();
    final trimmedPic = picName.trim();

    if (trimmedTitle.isEmpty ||
        trimmedTitle.length > 200 ||
        !AppConstants.categories.contains(trimmedCategory) ||
        trimmedDescription.length > 2000 ||
        trimmedPic.length > 100) {
      return false;
    }

    final resolvedProjectId = projectScope == ProjectScope.specific
        ? ((projectId != null && projectId.trim().isNotEmpty)
              ? projectId.trim()
              : null)
        : null;

    if (projectScope == ProjectScope.specific && resolvedProjectId == null) {
      return false;
    }

    isSaving.value = true;
    try {
      final now = _nowProvider();
      final isUntilDone = mode == TrackingMode.untilDone;
      final keepCompleted =
          isUntilDone && (existing?.isCompletedPermanently ?? false);

      final item = TrackingItemModel(
        id: existing?.id ?? _generateId('item', now),
        title: trimmedTitle,
        category: trimmedCategory,
        description: trimmedDescription,
        projectScope: projectScope,
        projectId: resolvedProjectId,
        mode: mode,
        isCompletedPermanently: keepCompleted,
        completedAt: keepCompleted ? existing?.completedAt : null,
        integrationKey: existing?.integrationKey,
        picName: trimmedPic,
        isActive: isActive,
        isDefault: existing?.isDefault ?? false,
        sortOrder: existing?.sortOrder ?? _nextSortOrder(),
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      await _firestoreService.saveTrackingItem(uid, item);
      return true;
    } finally {
      isSaving.value = false;
    }
  }

  /// Toggles an item between [TrackingMode.untilDone] and
  /// [TrackingMode.recurringDaily], clearing permanent completion flags.
  Future<void> toggleUntilDoneMode(TrackingItemModel item) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      return;
    }

    final nextMode = item.mode == TrackingMode.untilDone
        ? TrackingMode.recurringDaily
        : TrackingMode.untilDone;

    final updated = item.copyWith(
      mode: nextMode,
      isCompletedPermanently: false,
      clearCompletedAt: true,
      updatedAt: _nowProvider(),
    );
    await _firestoreService.saveTrackingItem(uid, updated);
    if (Get.isRegistered<DailyChecklistController>()) {
      await Get.find<DailyChecklistController>().checkAndCancelTodayEodReminder(
        retiredItemId: updated.id,
      );
    }
  }

  /// Permanently completes an [TrackingMode.untilDone] item so it is retired
  /// from the daily checklist and excluded from future compliance targets.
  Future<void> completeUntilDonePermanently(TrackingItemModel item) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty) {
      return;
    }
    if (item.mode != TrackingMode.untilDone || item.isCompletedPermanently) {
      return;
    }

    final now = _nowProvider();
    final updated = item.copyWith(
      isCompletedPermanently: true,
      completedAt: now,
      updatedAt: now,
    );
    await _firestoreService.saveTrackingItem(uid, updated);
    if (Get.isRegistered<DailyChecklistController>()) {
      await Get.find<DailyChecklistController>().checkAndCancelTodayEodReminder(
        retiredItemId: updated.id,
      );
    }
  }

  /// Deletes a tracking item by [itemId].
  Future<void> deleteTrackingItem(String itemId) async {
    final uid = _shellController.currentUser.value?.uid;
    if (uid == null || uid.isEmpty || itemId.trim().isEmpty) {
      return;
    }
    await _firestoreService.deleteTrackingItem(uid, itemId);
  }

  int _nextSortOrder() {
    var maxOrder = 0;
    for (final item in allItems) {
      if (item.sortOrder > maxOrder) {
        maxOrder = item.sortOrder;
      }
    }
    return (maxOrder + 1).clamp(0, 10000);
  }

  String _generateId(String prefix, DateTime now) {
    _idSequence += 1;
    return '${prefix}_${now.millisecondsSinceEpoch}_$_idSequence';
  }
}
