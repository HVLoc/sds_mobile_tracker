import '../../core/constants/app_constants.dart';
import '../models/project_model.dart';
import '../models/tracking_item_model.dart';

/// Default seed projects and 10 tracking items provisioned for new users.
abstract final class DefaultSeedData {
  static const String superAppProjectId = 'proj_superapp';
  static const String caProjectId = 'proj_ca';

  /// Returns the 2 default projects (`SUPERAPP` and `CA`).
  static List<ProjectModel> defaultProjects(DateTime now) {
    return <ProjectModel>[
      ProjectModel(
        id: superAppProjectId,
        name: 'Super APP',
        code: 'SUPERAPP',
        isActive: true,
        createdAt: now,
      ),
      ProjectModel(
        id: caProjectId,
        name: 'Dự án CA',
        code: 'CA',
        isActive: true,
        createdAt: now,
      ),
    ];
  }

  /// Returns the 10 default tracking items defined in the team specification.
  static List<TrackingItemModel> defaultItems(DateTime now) {
    return <TrackingItemModel>[
      TrackingItemModel(
        id: 'item_01',
        title: 'Audit code',
        category: AppConstants.categoryQualityTech,
        description:
            'Nợ kỹ thuật (P0/P1/P2), kiến trúc, performance, coding convention, ticket refactor.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 1,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_02',
        title: 'Kiểm tra bảo mật',
        category: AppConstants.categoryQualityTech,
        description:
            'Checklist OWASP MASVS, lưu trữ local, API, SSL pinning, obfuscation, vá lỗi Critical/High.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 2,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_03',
        title: 'Hiện trạng Auto test',
        category: AppConstants.categoryQualityTech,
        description:
            '% Coverage luồng core, tỉ lệ pass/fail trên CI/CD, danh sách test flaky cần xử lý.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 3,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_04',
        title: 'Tiến độ Super APP',
        category: AppConstants.categoryKeyProject,
        description:
            'Tích hợp mini-app, core SDK, quy chuẩn giao tiếp Host–MiniApp, hiệu năng & dung lượng app.',
        projectScope: ProjectScope.specific,
        projectId: superAppProjectId,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 4,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_05',
        title: 'Áp dụng Superpowers',
        category: AppConstants.categoryStandardAi,
        description:
            'Triển khai obra/superpowers (plan, TDD, systematic debugging, code review) đồng bộ cho team.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 5,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_06',
        title: 'Jira, Worklog & Deadline',
        category: AppConstants.categoryOpsDeadline,
        description:
            'Trạng thái ticket, log worklog đầy đủ cuối ngày, lọc sớm task Blocked hoặc có nguy cơ chậm deadline.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        integrationKey: AppConstants.integrationJira,
        isDefault: true,
        sortOrder: 6,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_07',
        title: 'Dự án CA',
        category: AppConstants.categoryKeyProject,
        description:
            'Lộ trình báo cáo bảo mật, audit SDK/BE/API với bên thứ 3 & kiểm soát chất lượng SDK chặt chẽ hơn.',
        projectScope: ProjectScope.specific,
        projectId: caProjectId,
        mode: TrackingMode.untilDone,
        isDefault: true,
        sortOrder: 7,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_08',
        title: 'Rule code Mobile chuẩn',
        category: AppConstants.categoryStandardAi,
        description:
            'Viết bộ rule code Mobile theo chuẩn, cập nhật liên tục từ lỗi lặp lại và đồng bộ vào lint/CI/AI agent.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 8,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_09',
        title: 'Tài liệu nghiệp vụ bằng AI',
        category: AppConstants.categoryStandardAi,
        description:
            'Dùng AI trích xuất và cập nhật full tài liệu nghiệp vụ cho toàn bộ dự án theo các thay đổi mới.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        isDefault: true,
        sortOrder: 9,
        createdAt: now,
        updatedAt: now,
      ),
      TrackingItemModel(
        id: 'item_10',
        title: 'Kiểm tra đánh giá (Rate & Review) ứng dụng hằng ngày',
        category: AppConstants.categoryOpsQuality,
        description:
            'Theo dõi điểm rating App Store & Google Play, đọc review 1–2 sao mới, tạo ticket xử lý lỗi.',
        projectScope: ProjectScope.all,
        mode: TrackingMode.recurringDaily,
        integrationKey: AppConstants.integrationStoreReview,
        isDefault: true,
        sortOrder: 10,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
