import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/constants/app_constants.dart';
import 'package:sds_mobile_tracker/core/theme/app_theme.dart';
import 'package:sds_mobile_tracker/data/models/project_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';
import 'package:sds_mobile_tracker/modules/items_manager/items_manager_controller.dart';
import 'package:sds_mobile_tracker/modules/items_manager/items_manager_view.dart';
import 'package:sds_mobile_tracker/modules/shell/shell_controller.dart';

class _MockShellController extends GetxController
    with Mock
    implements ShellController {
  @override
  final Rxn<User> currentUser = Rxn<User>();

  @override
  final RxList<ProjectModel> projects = <ProjectModel>[].obs;

  @override
  final RxList<TrackingItemModel> trackingItems = <TrackingItemModel>[].obs;

  @override
  final Rx<ScheduleConfigModel> scheduleConfig =
      const ScheduleConfigModel().obs;
}

class _MockUser extends Mock implements User {}

class _MockFirestoreService extends Mock implements FirestoreService {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      ProjectModel(
        id: 'fallback_proj',
        name: 'Fallback',
        code: 'FB',
        createdAt: DateTime(2026, 12, 18),
      ),
    );
    registerFallbackValue(
      TrackingItemModel(
        id: 'fallback_item',
        title: 'Fallback',
        category: AppConstants.categoryOpsDeadline,
        description: '',
        createdAt: DateTime(2026, 12, 18),
        updatedAt: DateTime(2026, 12, 18),
      ),
    );
  });

  late _MockShellController mockShell;
  late _MockUser mockUser;
  late _MockFirestoreService mockFirestore;
  final now = DateTime(2026, 12, 18, 10, 30);

  ProjectModel makeProject({
    String id = 'proj_1',
    String name = 'Super APP',
    String code = 'SUPERAPP',
    bool isActive = true,
    DateTime? createdAt,
  }) {
    return ProjectModel(
      id: id,
      name: name,
      code: code,
      isActive: isActive,
      createdAt: createdAt ?? DateTime(2026, 12, 1),
    );
  }

  TrackingItemModel makeItem({
    String id = 'item_1',
    String title = 'Audit code',
    String category = AppConstants.categoryQualityTech,
    String description = 'Tech debt audit',
    ProjectScope projectScope = ProjectScope.all,
    String? projectId,
    TrackingMode mode = TrackingMode.recurringDaily,
    bool isCompletedPermanently = false,
    DateTime? completedAt,
    String picName = 'An',
    bool isActive = true,
    int sortOrder = 1,
    String? integrationKey,
    bool isDefault = false,
    DateTime? createdAt,
  }) {
    final created = createdAt ?? DateTime(2026, 12, 1);
    return TrackingItemModel(
      id: id,
      title: title,
      category: category,
      description: description,
      projectScope: projectScope,
      projectId: projectId,
      mode: mode,
      isCompletedPermanently: isCompletedPermanently,
      completedAt: completedAt,
      integrationKey: integrationKey,
      picName: picName,
      isActive: isActive,
      isDefault: isDefault,
      sortOrder: sortOrder,
      createdAt: created,
      updatedAt: created,
    );
  }

  setUp(() {
    Get.testMode = true;
    mockShell = _MockShellController();
    mockUser = _MockUser();
    mockFirestore = _MockFirestoreService();

    when(() => mockUser.uid).thenReturn('uid_1');
    mockShell.currentUser.value = mockUser;

    when(
      () => mockFirestore.saveProject(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => mockFirestore.deleteProject(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => mockFirestore.saveTrackingItem(any(), any()),
    ).thenAnswer((_) async {});
    when(
      () => mockFirestore.deleteTrackingItem(any(), any()),
    ).thenAnswer((_) async {});
  });

  tearDown(() {
    Get.reset();
  });

  ItemsManagerController createController() {
    return ItemsManagerController(
      shellController: mockShell,
      firestoreService: mockFirestore,
      nowProvider: () => now,
    );
  }

  group('ItemsManagerController unit tests', () {
    test('saveProject creates new project and preserves createdAt on edit', () async {
      final existingCreatedAt = DateTime(2026, 11, 20);
      mockShell.projects.assignAll(<ProjectModel>[
        makeProject(id: 'proj_ca', name: 'CA', code: 'CA', createdAt: existingCreatedAt),
      ]);
      final controller = createController();

      final createdOk = await controller.saveProject(
        name: '  New App  ',
        code: ' NEWAPP ',
        isActive: true,
      );
      expect(createdOk, isTrue);

      final createCaptor = verify(
        () => mockFirestore.saveProject('uid_1', captureAny()),
      ).captured;
      final savedNew = createCaptor.single as ProjectModel;
      expect(savedNew.name, 'New App');
      expect(savedNew.code, 'NEWAPP');
      expect(savedNew.isActive, isTrue);
      expect(savedNew.createdAt, now);

      final updatedOk = await controller.saveProject(
        existingId: 'proj_ca',
        name: 'Dự án CA v2',
        code: 'CA2',
        isActive: false,
      );
      expect(updatedOk, isTrue);

      final updateCaptor = verify(
        () => mockFirestore.saveProject('uid_1', captureAny()),
      ).captured;
      final savedEdit = updateCaptor.single as ProjectModel;
      expect(savedEdit.id, 'proj_ca');
      expect(savedEdit.name, 'Dự án CA v2');
      expect(savedEdit.code, 'CA2');
      expect(savedEdit.isActive, isFalse);
      expect(savedEdit.createdAt, existingCreatedAt);

      final invalidOk = await controller.saveProject(
        name: '   ',
        code: 'X',
        isActive: true,
      );
      expect(invalidOk, isFalse);
    });

    test('saveTrackingItem handles create, update, scope, and Until-Done mode', () async {
      mockShell.projects.assignAll(<ProjectModel>[makeProject(id: 'proj_1')]);
      final existing = makeItem(
        id: 'item_7',
        sortOrder: 7,
        mode: TrackingMode.untilDone,
        isCompletedPermanently: true,
        completedAt: DateTime(2026, 12, 10),
        integrationKey: AppConstants.integrationJira,
        isDefault: true,
        createdAt: DateTime(2026, 12, 1),
      );
      mockShell.trackingItems.assignAll(<TrackingItemModel>[existing]);
      final controller = createController();

      // Specific scope without projectId fails validation
      final invalidSpecific = await controller.saveTrackingItem(
        title: 'Task X',
        category: AppConstants.categoryKeyProject,
        description: 'Desc',
        projectScope: ProjectScope.specific,
        projectId: null,
        mode: TrackingMode.untilDone,
        picName: 'Binh',
        isActive: true,
      );
      expect(invalidSpecific, isFalse);

      // Create valid item
      final createdOk = await controller.saveTrackingItem(
        title: '  New Task  ',
        category: AppConstants.categoryKeyProject,
        description: '  Detail  ',
        projectScope: ProjectScope.specific,
        projectId: 'proj_1',
        mode: TrackingMode.untilDone,
        picName: '  Binh  ',
        isActive: true,
      );
      expect(createdOk, isTrue);

      final createCaptor = verify(
        () => mockFirestore.saveTrackingItem('uid_1', captureAny()),
      ).captured;
      final createdItem = createCaptor.single as TrackingItemModel;
      expect(createdItem.title, 'New Task');
      expect(createdItem.projectScope, ProjectScope.specific);
      expect(createdItem.projectId, 'proj_1');
      expect(createdItem.mode, TrackingMode.untilDone);
      expect(createdItem.picName, 'Binh');
      expect(createdItem.sortOrder, 8);
      expect(createdItem.createdAt, now);

      // Update existing UNTIL_DONE item switching back to RECURRING_DAILY clears completion
      final editOk = await controller.saveTrackingItem(
        existing: existing,
        title: 'Updated Item 7',
        category: AppConstants.categoryOpsDeadline,
        description: 'Updated desc',
        projectScope: ProjectScope.all,
        projectId: 'proj_1',
        mode: TrackingMode.recurringDaily,
        picName: 'Cuong',
        isActive: true,
      );
      expect(editOk, isTrue);

      final editCaptor = verify(
        () => mockFirestore.saveTrackingItem('uid_1', captureAny()),
      ).captured;
      final editedItem = editCaptor.single as TrackingItemModel;
      expect(editedItem.id, 'item_7');
      expect(editedItem.projectId, isNull);
      expect(editedItem.isCompletedPermanently, isFalse);
      expect(editedItem.completedAt, isNull);
      expect(editedItem.integrationKey, AppConstants.integrationJira);
      expect(editedItem.isDefault, isTrue);
      expect(editedItem.createdAt, DateTime(2026, 12, 1));
    });

    test('toggleUntilDoneMode and completeUntilDonePermanently update Firestore properly', () async {
      final recurring = makeItem(id: 'item_a', mode: TrackingMode.recurringDaily);
      final untilDone = makeItem(id: 'item_b', mode: TrackingMode.untilDone);
      final controller = createController();

      await controller.toggleUntilDoneMode(recurring);
      final toggled =
          verify(
            () => mockFirestore.saveTrackingItem('uid_1', captureAny()),
          ).captured.single as TrackingItemModel;
      expect(toggled.mode, TrackingMode.untilDone);
      expect(toggled.isCompletedPermanently, isFalse);

      // Recurring item is ignored by completeUntilDonePermanently
      await controller.completeUntilDonePermanently(recurring);
      verifyNever(() => mockFirestore.saveTrackingItem(any(), any()));

      // Until-Done item is marked permanently completed with completedAt
      await controller.completeUntilDonePermanently(untilDone);
      final completed =
          verify(
            () => mockFirestore.saveTrackingItem('uid_1', captureAny()),
          ).captured.single as TrackingItemModel;
      expect(completed.isCompletedPermanently, isTrue);
      expect(completed.completedAt, now);
    });

    test('filteredItems and filteredProjects filter by searchQuery and delete calls Firestore', () async {
      final p1 = makeProject(id: 'proj_1', name: 'Super APP', code: 'SUPERAPP');
      final p2 = makeProject(id: 'proj_2', name: 'Dự án CA', code: 'CA');
      mockShell.projects.assignAll(<ProjectModel>[p1, p2]);
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(
          id: 'item_1',
          title: 'Audit code',
          picName: 'Minh',
          projectScope: ProjectScope.all,
        ),
        makeItem(
          id: 'item_2',
          title: 'Triển khai SDK',
          picName: 'Lan',
          projectScope: ProjectScope.specific,
          projectId: 'proj_2',
        ),
      ]);

      final controller = createController();
      controller.setSearchQuery('CA');
      expect(controller.filteredProjects.map((e) => e.id), <String>['proj_2']);
      expect(controller.filteredItems.map((e) => e.id), <String>['item_2']);

      controller.setSearchQuery('Minh');
      expect(controller.filteredItems.map((e) => e.id), <String>['item_1']);

      await controller.deleteTrackingItem('item_1');
      verify(() => mockFirestore.deleteTrackingItem('uid_1', 'item_1')).called(1);

      await controller.deleteProject('proj_2');
      verify(() => mockFirestore.deleteProject('uid_1', 'proj_2')).called(1);
    });
  });

  group('ItemsManagerView widget tests', () {
    Future<void> pumpManagerView(WidgetTester tester) async {
      final controller = createController();
      Get.put<ShellController>(mockShell);
      Get.put<ItemsManagerController>(controller);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const ItemsManagerView(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('displays item badges and executes 2-step Until-Done completion', (
      WidgetTester tester,
    ) async {
      mockShell.projects.assignAll(<ProjectModel>[
        makeProject(id: 'proj_ca', name: 'Dự án CA', code: 'CA'),
      ]);
      mockShell.trackingItems.assignAll(<TrackingItemModel>[
        makeItem(
          id: 'item_ca',
          title: 'Audit bảo mật CA',
          category: AppConstants.categoryKeyProject,
          projectScope: ProjectScope.specific,
          projectId: 'proj_ca',
          mode: TrackingMode.untilDone,
          picName: 'Hùng',
        ),
        makeItem(
          id: 'item_done',
          title: 'Chốt guideline',
          mode: TrackingMode.untilDone,
          isCompletedPermanently: true,
          completedAt: DateTime(2026, 12, 15),
          picName: 'Vy',
        ),
      ]);

      await pumpManagerView(tester);

      expect(find.text('Audit bảo mật CA'), findsOneWidget);
      expect(find.text(AppConstants.categoryKeyProject), findsOneWidget);
      expect(find.text('Dự án: Dự án CA (CA)'), findsOneWidget);
      expect(find.text('PIC: Hùng'), findsOneWidget);
      expect(find.text('Until-Done'), findsNWidgets(2));
      expect(
        find.text('Đã hoàn thiện vĩnh viễn (15/12/2026)'),
        findsOneWidget,
      );

      // Tap 2-step completion button -> AlertDialog appears
      await tester.tap(find.text('Đánh dấu hoàn thiện vĩnh viễn'));
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận hoàn thiện vĩnh viễn'), findsOneWidget);

      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      final saved =
          verify(
            () => mockFirestore.saveTrackingItem('uid_1', captureAny()),
          ).captured.single as TrackingItemModel;
      expect(saved.id, 'item_ca');
      expect(saved.isCompletedPermanently, isTrue);
      expect(saved.completedAt, now);
    });

    testWidgets('switches to Dự án sub-tab and creates a new project via ProjectFormDialog', (
      WidgetTester tester,
    ) async {
      mockShell.projects.assignAll(<ProjectModel>[
        makeProject(id: 'proj_1', name: 'Super APP', code: 'SUPERAPP'),
      ]);

      await pumpManagerView(tester);

      await tester.tap(find.text('Dự án'));
      await tester.pumpAndSettle();

      expect(find.text('Super APP'), findsOneWidget);
      expect(find.text('SUPERAPP'), findsOneWidget);
      expect(find.text('Đang hoạt động'), findsOneWidget);
      expect(find.text('Thêm dự án'), findsOneWidget);

      await tester.tap(find.text('Thêm dự án'));
      await tester.pumpAndSettle();

      expect(find.text('Thêm dự án mới'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên dự án *'),
        'Ví điện tử',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mã dự án *'),
        'EWALLET',
      );
      await tester.tap(find.text('Thêm mới'));
      await tester.pumpAndSettle();

      final savedProject =
          verify(
            () => mockFirestore.saveProject('uid_1', captureAny()),
          ).captured.single as ProjectModel;
      expect(savedProject.name, 'Ví điện tử');
      expect(savedProject.code, 'EWALLET');
      expect(savedProject.isActive, isTrue);
    });

    testWidgets('creates a new tracking item via ItemFormDialog', (
      WidgetTester tester,
    ) async {
      mockShell.projects.assignAll(<ProjectModel>[
        makeProject(id: 'proj_1', name: 'Super APP', code: 'SUPERAPP'),
      ]);

      await pumpManagerView(tester);

      await tester.tap(find.text('Thêm hạng mục'));
      await tester.pumpAndSettle();

      expect(find.text('Thêm hạng mục mới'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tên hạng mục *'),
        'Kiểm tra crashlytics',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Người phụ trách (PIC)'),
        'Toàn',
      );
      await tester.ensureVisible(find.text('Until-Done'));
      await tester.tap(find.text('Until-Done'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Thêm mới'));
      await tester.tap(find.text('Thêm mới'));
      await tester.pumpAndSettle();

      final savedItem =
          verify(
            () => mockFirestore.saveTrackingItem('uid_1', captureAny()),
          ).captured.single as TrackingItemModel;
      expect(savedItem.title, 'Kiểm tra crashlytics');
      expect(savedItem.picName, 'Toàn');
      expect(savedItem.mode, TrackingMode.untilDone);
      expect(savedItem.projectScope, ProjectScope.all);
    });
  });
}
