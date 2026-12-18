# Mobile Team Tracker Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Xây dựng ứng dụng Flutter (Android & iOS/Apple) giúp Mobile Team Manager theo dõi và nhắc nhở liên tục 10 nhóm đầu việc trọng tâm từ Thứ 2–Thứ 6 với Daily Update Gate, Carry-over, Until-Done, Compliance Score, Firebase Auth/Firestore, Local Notifications + FCM, Telegram Bot và Jira REST API v3.

**Architecture:** Ứng dụng dùng GetX (`get`) cho State Management, DI (`Bindings`) và Routing; Cloud-first backend dùng Firebase Project `sdsmobile-b5062` (Email/Password + Google Sign-In, Cloud Firestore có offline persistence, `firestore.rules` bảo vệ theo `users/{uid}`); token nhạy cảm (Telegram Bot Token, Jira API Token) lưu cục bộ bằng `flutter_secure_storage`. Logic tính ngày làm việc, `Tồn X ngày`, `Compliance Score` và định dạng báo cáo được tách thành pure Dart domain helpers để unit test độc lập.

**Tech Stack:** Flutter 3.35.0 (FVM), Dart 3.9.0, `get`, `firebase_core`, `firebase_auth`, `google_sign_in` (7.x+), `cloud_firestore`, `firebase_messaging`, `flutter_local_notifications`, `timezone`, `dio`, `flutter_secure_storage`, `intl`.

**Spec:** [2026-12-18-mobile-team-tracker-design.md](file:///c:/lochv/flutter_repo/github/sdsmobile/docs/superpowers/specs/2026-12-18-mobile-team-tracker-design.md)

## Global Constraints

- Sử dụng Flutter 3.35.0 (`fvm flutter` nếu global `flutter` khác version).
- Toàn bộ lịch nhắc mặc định chỉ hoạt động từ Thứ 2 đến Thứ 6 (`[1, 2, 3, 4, 5]`), tự động tắt vào Thứ 7, Chủ nhật và các ngày nghỉ lễ trong `ScheduleConfig.holidays`.
- Daily Update Gate: không cho phép lưu hoàn thành nếu `note.trim().isEmpty`.
- Token của Telegram Bot và Jira API Token không bao giờ lưu lên Firestore; chỉ lưu trong `flutter_secure_storage`.
- Liên kết Firebase Project `sdsmobile-b5062` với cả Android và Apple (iOS) app, cấu hình Email/Password và Google Sign-In.
- `google_sign_in` 7.x+ dùng `GoogleSignIn.instance.initialize()` và `GoogleSignIn.instance.authenticate()` (không dùng `signIn()` đã bị gỡ bỏ).

## Review Focus

- **Ngày nghỉ lễ & cuối tuần:** Khi mở app vào Thứ 7/CN hoặc ngày trong `holidays`, `calculateOverdueDays()` không được cộng thêm ngày tồn và Tab 1 phải hiển thị banner ngày nghỉ.
- **Note chỉ có khoảng trắng:** Nhập `"   \n  "` trong Daily Update Gate modal phải bị chặn lưu (vô hiệu hóa nút Lưu và validate ở controller).
- **Chống spam Telegram khi sửa log:** Chỉnh sửa nội dung log `YELLOW`/`RED` đã gửi cảnh báo trong cùng ngày không được gọi lại `TelegramService.sendMessage` nếu `status` không đổi.
- **Hủy lịch 17:30 đúng điều kiện:** Chỉ hủy lịch nhắc 17:30 của *ngày hôm nay* khi *tất cả* item active (chưa `isCompletedPermanently`) đều đã có log hôm nay; không hủy lịch của các ngày tiếp theo.
- **Bảo mật `integrationKey`:** Đổi tên hoặc sắp xếp lại thứ tự mục #6 (`JIRA`) không làm mất widget tóm tắt Jira ở Tab 1.

---

### Task 1: Khởi tạo Flutter Project, Git & Dependencies

**Files:**
- Create: `pubspec.yaml`, `lib/main.dart`, `analysis_options.yaml`, `.gitignore`
- Test: `test/widget_test.dart`

**Interfaces:**
- Consumes: none
- Produces: Flutter project skeleton với đầy đủ dependencies đã resolve (`flutter pub get` pass) và Git repository đã khởi tạo.

- [ ] **Step 1: Khởi tạo Git và tạo Flutter project**

Run:
```powershell
git init
fvm use 3.35.0 --force
fvm flutter create . --org com.sdsmobile --project-name sdsmobile --platforms android,ios
```
Expected: Project Flutter tạo thành công với thư mục `lib/`, `android/`, `ios/`, `test/`.

- [ ] **Step 2: Cấu hình `pubspec.yaml` với các dependencies cần thiết**

Thêm vào `dependencies`: `get`, `firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`, `firebase_messaging`, `flutter_local_notifications`, `timezone`, `flutter_timezone`, `dio`, `flutter_secure_storage`, `intl`.
Thêm vào `dev_dependencies`: `flutter_test`, `flutter_lints`, `mocktail`.

- [ ] **Step 3: Chạy `fvm flutter pub get` và `fvm flutter analyze`**

Run: `fvm flutter pub get && fvm flutter analyze`
Expected: Exit code 0, `No issues found!`.

- [ ] **Step 4: Commit**

```powershell
git add .
git commit -m "chore: initialize Flutter project with GetX and Firebase dependencies"
```

---

### Task 2: Cấu hình Firebase (`sdsmobile-b5062`), Apple App, Auth & Firestore Rules

**Files:**
- Create: `firebase.json`, `firestore.rules`, `lib/firebase_options.dart`
- Modify: `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, `ios/Runner/Info.plist`, `android/app/build.gradle.kts`

**Interfaces:**
- Consumes: Task 1 Flutter project
- Produces: `DefaultFirebaseOptions.currentPlatform` trong `lib/firebase_options.dart`, Apple & Android apps đã đăng ký trên `sdsmobile-b5062`, Email/Password + Google Sign-In đã bật, `firestore.rules` đã validate & deploy.

- [ ] **Step 1: Kiểm tra Firebase CLI / MCP & đăng ký Apple App trên `sdsmobile-b5062`**

Dùng `firebase-mcp-server` (`firebase_get_project`, `firebase_list_apps`, `firebase_create_app` cho Apple bundle ID `com.sdsmobile.sdsmobile`, và Android `com.sdsmobile.sdsmobile` nếu chưa có).
Chạy `flutterfire configure --project=sdsmobile-b5062 --platforms=android,ios --yes` để sinh `lib/firebase_options.dart`, `google-services.json`, và `GoogleService-Info.plist`.

- [ ] **Step 2: Cấu hình `firebase.json` bật Email/Password & Google Sign-In và deploy auth**

Tạo `firebase.json` với `auth.providers.emailPassword: true` và `auth.providers.googleSignIn` (kèm `firestore.rules`), chạy `npx -y firebase-tools@latest deploy --only auth --project sdsmobile-b5062` (nếu CLI yêu cầu xác nhận OAuth brand/support email thì kiểm tra qua MCP/CLI).

- [ ] **Step 3: Viết `firestore.rules` theo skill `firestore-rules-creation`**

Thực hiện đủ Phase 1–4 của `firestore-rules-creation`:
- Default deny; chỉ cho phép `isOwner(userId)` đọc/ghi dưới `users/{userId}/...` (`projects`, `tracking_items`, `daily_update_logs`, `schedule_configs`).
- Validator functions cho từng collection (kiểm tra kiểu dữ liệu, độ dài string, enum `status` in `['GREEN', 'YELLOW', 'RED']`, `mode` in `['RECURRING_DAILY', 'UNTIL_DONE']`, immutable `createdAt`).
- Chạy `npx -y firebase-tools@latest deploy --only firestore:rules --dry-run --project sdsmobile-b5062` rồi deploy thật nếu được phép.

- [ ] **Step 4: Cập nhật `ios/Runner/Info.plist` (URL Scheme cho Google Sign-In) & `android/app/build.gradle.kts` (`minSdk >= 23`, `coreLibraryDesugaringEnabled = true` cho `flutter_local_notifications`)**

- [ ] **Step 5: Commit**

```powershell
git add firebase.json firestore.rules lib/firebase_options.dart android/ ios/
git commit -m "chore: configure Firebase sdsmobile-b5062, Apple/Android apps, Auth and Firestore rules"
```

---

### Task 3: Core Utilities, Theme & Working-Day / Carry-over / Compliance Engine

**Files:**
- Create: `lib/core/constants/app_constants.dart`, `lib/core/theme/app_theme.dart`, `lib/core/utils/working_day_helper.dart`, `lib/core/services/secure_storage_service.dart`
- Test: `test/core/working_day_helper_test.dart`

**Interfaces:**
- Consumes: none
- Produces:
  - `WorkingDayHelper.isWorkingDay(DateTime date, List<int> workingDays, List<String> holidays) -> bool`
  - `WorkingDayHelper.formatDateKey(DateTime date) -> String` (`yyyy-MM-dd`)
  - `WorkingDayHelper.calculateOverdueDays({required DateTime today, required DateTime itemCreatedAt, required Set<String> loggedDateKeys, required List<int> workingDays, required List<String> holidays, int maxLookbackDays = 30}) -> int`
  - `WorkingDayHelper.calculateComplianceScore({required List<DateTime> weekWorkingDays, required Map<String, Set<String>> logsByItemId, required List<ComplianceTargetItem> items}) -> double`
  - `WorkingDayHelper.nextWorkingDaysSchedule({required DateTime from, required int count, required List<int> workingDays, required List<String> holidays}) -> List<DateTime>`
  - `SecureStorageService` (get/set `telegramBotToken`, `jiraApiToken`)

- [ ] **Step 1: Write failing unit tests in `test/core/working_day_helper_test.dart`**

Kiểm tra các case:
- `isWorkingDay` trả `false` cho T7, CN và ngày nằm trong `holidays`; `true` cho T2–T6 không thuộc `holidays`.
- `calculateOverdueDays`: nếu hôm nay có log -> `0`; nếu Thứ 2 kiểm tra mà Thứ 6 tuần trước chưa log -> `1` (bỏ qua T7, CN); nếu Thứ 6 là ngày lễ và Thứ 5 chưa log -> `1`; nếu item mới tạo hôm nay -> `0`; nếu hôm nay là ngày nghỉ -> không cộng ngày nghỉ.
- `calculateComplianceScore`: log `YELLOW`/`RED` vẫn tính 100% đạt gate; item tạo giữa tuần chỉ tính từ ngày tạo; item `UNTIL_DONE` đã hoàn thành chỉ tính đến ngày hoàn thành (hoặc loại nếu inactive).

- [ ] **Step 2: Run test to verify it fails**

Run: `fvm flutter test test/core/working_day_helper_test.dart`
Expected: FAIL (file/symbols not defined).

- [ ] **Step 3: Implement `working_day_helper.dart`, `app_constants.dart`, `app_theme.dart`, `secure_storage_service.dart`**

- [ ] **Step 4: Run tests to verify they pass**

Run: `fvm flutter test test/core/working_day_helper_test.dart`
Expected: PASS (all cases).

- [ ] **Step 5: Commit**

```powershell
git add lib/core/ test/core/
git commit -m "feat: add core theme, secure storage, and working-day/compliance engine"
```

---

### Task 4: Data Models & Default Seed Data (10 Hạng mục + 2 Dự án)

**Files:**
- Create: `lib/data/models/project_model.dart`, `lib/data/models/tracking_item_model.dart`, `lib/data/models/daily_update_log_model.dart`, `lib/data/models/schedule_config_model.dart`, `lib/data/models/jira_summary_model.dart`, `lib/data/seed/default_seed_data.dart`
- Test: `test/data/models_and_seed_test.dart`

**Interfaces:**
- Consumes: `lib/core/constants/app_constants.dart`
- Produces:
  - `ProjectModel` (`id`, `name`, `code`, `isActive`, `createdAt`, `toMap()`, `fromMap()`)
  - `TrackingItemModel` (`id`, `title`, `category`, `description`, `projectScope`, `projectId`, `mode`, `isCompletedPermanently`, `integrationKey`, `picName`, `isActive`, `isDefault`, `sortOrder`, `createdAt`, `updatedAt`)
  - `DailyUpdateLogModel` (`id`, `itemId`, `date`, `status` [`TrafficLightStatus`], `note`, `linkUrl`, `lastNotifiedStatus`, `createdAt`, `updatedAt`, `static bool isValidNote(String note)`)
  - `ScheduleConfigModel` (defaults: `workingDays: [1,2,3,4,5]`, `morningReminderTime: '09:00'`, `eodReminderTime: '17:30'`, `weeklySummaryDay: 5`, `weeklySummaryTime: '15:00'`)
  - `DefaultSeedData.defaultProjects()` (2 dự án: `SUPERAPP`, `CA`) và `DefaultSeedData.defaultItems()` (đủ 10 hạng mục với `integrationKey` `'JIRA'` cho #6 và `'STORE_REVIEW'` cho #10, `UNTIL_DONE` cho #7).

- [ ] **Step 1: Write failing tests in `test/data/models_and_seed_test.dart`**

Assert `DefaultSeedData.defaultItems().length == 10`, item #6 có `integrationKey == 'JIRA'`, item #7 có `mode == TrackingMode.untilDone` và `projectId == 'proj_ca'`, `DailyUpdateLogModel.isValidNote('   \n ') == false`, và round-trip `toMap`/`fromMap` cho các model.

- [ ] **Step 2: Run test to verify it fails**

Run: `fvm flutter test test/data/models_and_seed_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement all models and `default_seed_data.dart`**

- [ ] **Step 4: Run test to verify it passes**

Run: `fvm flutter test test/data/models_and_seed_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add lib/data/models/ lib/data/seed/ test/data/
git commit -m "feat: add data models and 10 default tracking items seed data"
```

---

### Task 5: `AuthService` (Email/Password + Google Sign-In) & `FirestoreService`

**Files:**
- Create: `lib/data/services/auth_service.dart`, `lib/data/services/firestore_service.dart`
- Test: `test/data/firestore_service_test.dart`

**Interfaces:**
- Consumes: Task 4 models & `DefaultSeedData`
- Produces:
  - `AuthService` (extends `GetxService`): `userStream`, `currentUser`, `init()`, `signInWithEmail(email, password)`, `registerWithEmail(email, password, displayName)`, `signInWithGoogle()`, `signOut()`. Dùng `GoogleSignIn.instance.initialize()` và `GoogleSignIn.instance.authenticate()` trên mobile.
  - `FirestoreService` (extends `GetxService`): `seedDefaultDataIfEmpty(uid)`, `watchProjects(uid)`, `saveProject(uid, project)`, `deleteProject(uid, projectId)`, `watchTrackingItems(uid)`, `saveTrackingItem(uid, item)`, `deleteTrackingItem(uid, itemId)`, `watchLogsInRange(uid, startDate, endDate)`, `saveDailyLog(uid, log)`, `watchScheduleConfig(uid)`, `saveScheduleConfig(uid, config)`, `saveFcmToken(uid, token)`.

- [ ] **Step 1: Write failing unit tests for `FirestoreService` helper/batch seeding logic**

Test với mock/fake hoặc pure helper method kiểm tra `buildSeedBatchOperations` tạo đúng 2 projects + 10 tracking items + 1 default schedule config khi rỗng.

- [ ] **Step 2: Implement `AuthService` và `FirestoreService`**

Lưu ý bật `FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);` để đảm bảo offline-first.

- [ ] **Step 3: Run tests & `fvm flutter analyze`**

Run: `fvm flutter test test/data/firestore_service_test.dart && fvm flutter analyze`
Expected: PASS, no analyzer errors.

- [ ] **Step 4: Commit**

```powershell
git add lib/data/services/auth_service.dart lib/data/services/firestore_service.dart test/data/
git commit -m "feat: implement AuthService (Email + Google) and FirestoreService with offline persistence"
```

---

### Task 6: `NotificationService`, `TelegramService`, `JiraService` & Report Formatter

**Files:**
- Create: `lib/data/services/notification_service.dart`, `lib/data/services/telegram_service.dart`, `lib/data/services/jira_service.dart`, `lib/core/utils/report_formatter.dart`
- Test: `test/services/telegram_jira_report_test.dart`

**Interfaces:**
- Consumes: `WorkingDayHelper`, `SecureStorageService`, Task 4 models
- Produces:
  - `NotificationService` (extends `GetxService`): `init()`, `requestPermissions()`, `rescheduleWorkdayNotifications({required ScheduleConfigModel config, required bool isTodayAllDone})`, `cancelTodayEodReminder(DateTime today)`, `getFcmToken()`, `onNotificationTap` callback routing to `/daily` or `/weekly`.
  - `TelegramService` (extends `GetxService`): `sendMessage({required String botToken, required String chatId, required String markdownText}) -> Future<bool>`, `sendYellowRedAlert({required TrackingItemModel item, required DailyUpdateLogModel log, required String chatId}) -> Future<bool>`.
  - `JiraService` (extends `GetxService`): `fetchSummary({required String baseUrl, required String email, required String apiToken, required List<String> projectKeys}) -> Future<JiraSummaryModel>` (gọi `/rest/api/3/search/jql` với 3 JQL queries).
  - `ReportFormatter.formatWeeklyMarkdown(...) -> String` và `ReportFormatter.formatTelegramAlert(...) -> String`.

- [ ] **Step 1: Write failing tests in `test/services/telegram_jira_report_test.dart`**

Dùng `mocktail` mock `Dio`:
- `TelegramService.sendMessage` gửi đúng endpoint `https://api.telegram.org/bot<token>/sendMessage` với `chat_id`, `text`, `parse_mode: 'Markdown'`.
- `JiraService.fetchSummary` parse đúng response từ `/rest/api/3/search/jql` thành `JiraSummaryModel` (blockedCount, dueSoonCount, missingWorklogCount, issues).
- `ReportFormatter.formatWeeklyMarkdown` tạo đầy đủ Compliance Score, danh sách mục Vàng/Đỏ và tóm tắt theo ngày.

- [ ] **Step 2: Run test to verify it fails**

Run: `fvm flutter test test/services/telegram_jira_report_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `NotificationService`, `TelegramService`, `JiraService`, `ReportFormatter`**

- [ ] **Step 4: Run test to verify it passes**

Run: `fvm flutter test test/services/telegram_jira_report_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add lib/data/services/ lib/core/utils/report_formatter.dart test/services/
git commit -m "feat: add NotificationService, TelegramService, JiraService, and ReportFormatter"
```

---

### Task 7: App Bootstrap, GetX Routes, Auth UI & 4-Tab Shell

**Files:**
- Modify: `lib/main.dart`
- Create: `lib/routes/app_routes.dart`, `lib/routes/app_pages.dart`, `lib/modules/auth/auth_controller.dart`, `lib/modules/auth/login_view.dart`, `lib/modules/shell/shell_controller.dart`, `lib/modules/shell/shell_view.dart`

**Interfaces:**
- Consumes: `AuthService`, `FirestoreService`, `NotificationService`, `TelegramService`, `JiraService`
- Produces: Entry point khởi tạo Firebase + Timezone + Services, màn hình Đăng nhập/Đăng ký (Email/Password + Google Sign-In), và `ShellView` với `IndexedStack` 4 tab (Hôm nay, Quản lý, Tổng kết, Cài đặt).

- [ ] **Step 1: Tạo `app_routes.dart` & `app_pages.dart` với GetX Bindings**
- [ ] **Step 2: Implement `AuthController` & `LoginView` (hỗ trợ tab Đăng nhập / Đăng ký Email + nút Đăng nhập bằng Google + hiển thị lỗi thân thiện)**
- [ ] **Step 3: Implement `ShellController` & `ShellView` (lắng nghe `authStateChanges`, tự động gọi `seedDefaultDataIfEmpty` khi vào app, đồng bộ `NotificationService` tap payload chuyển tab)**
- [ ] **Step 4: Cập nhật `lib/main.dart` khởi tạo `WidgetsFlutterBinding`, `Firebase.initializeApp`, `tz.initializeTimeZones()`, đăng ký GetX services**
- [ ] **Step 5: Run `fvm flutter analyze` và commit**

```powershell
git add lib/main.dart lib/routes/ lib/modules/auth/ lib/modules/shell/
git commit -m "feat: add GetX routing, Auth UI (Email + Google), and 4-tab App Shell"
```

---

### Task 8: Tab 1 — Daily Checklist & Daily Update Gate Modal (kèm Jira Card)

**Files:**
- Create: `lib/modules/daily_checklist/daily_checklist_controller.dart`, `lib/modules/daily_checklist/daily_checklist_view.dart`, `lib/modules/daily_checklist/widgets/daily_update_modal.dart`, `lib/modules/daily_checklist/widgets/jira_summary_card.dart`
- Test: `test/modules/daily_checklist_controller_test.dart`

**Interfaces:**
- Consumes: `FirestoreService`, `NotificationService`, `TelegramService`, `JiraService`, `WorkingDayHelper`
- Produces:
  - `DailyChecklistController`: gom nhóm theo 5 category, ưu tiên mục có `overdueDays > 0` lên đầu kèm badge `Tồn X ngày`, banner ngày nghỉ khi `!isWorkingDay`, `submitDailyUpdate(...)` (chặn note rỗng, lưu Firestore, hủy nhắc 17:30 nếu xong hết, gửi Telegram nếu `YELLOW`/`RED` và chưa gửi cho trạng thái đó), `markUntilDoneCompleted(...)`, `refreshJiraSummary()`.

- [ ] **Step 1: Write failing tests in `test/modules/daily_checklist_controller_test.dart`**

Kiểm tra sorting (mục tồn đọng lên đầu), chặn lưu khi `note` rỗng/whitespace, kiểm tra gọi `cancelTodayEodReminder` khi hoàn thành mục cuối cùng, và không gửi trùng Telegram khi sửa typo log Vàng/Đỏ.

- [ ] **Step 2: Implement `DailyChecklistController`, `DailyChecklistView`, `DailyUpdateModal`, `JiraSummaryCard`**

- [ ] **Step 3: Run tests & `fvm flutter analyze`**

Run: `fvm flutter test test/modules/daily_checklist_controller_test.dart && fvm flutter analyze`
Expected: PASS.

- [ ] **Step 4: Commit**

```powershell
git add lib/modules/daily_checklist/ test/modules/
git commit -m "feat: implement Daily Checklist screen, Update Gate modal, and Jira summary card"
```

---

### Task 9: Tab 2 — Quản lý Hạng mục & Dự án (`ItemsManager`)

**Files:**
- Create: `lib/modules/items_manager/items_manager_controller.dart`, `lib/modules/items_manager/items_manager_view.dart`, `lib/modules/items_manager/widgets/item_form_dialog.dart`, `lib/modules/items_manager/widgets/project_form_dialog.dart`

**Interfaces:**
- Consumes: `FirestoreService`, `TrackingItemModel`, `ProjectModel`
- Produces: Màn hình 2 sub-tab (Hạng mục / Dự án) cho phép thêm/sửa/ẩn/xóa hạng mục, gán PIC, chọn Project Scope (`ALL`/`SPECIFIC`), bật/tắt `UNTIL_DONE`, và nút **"Đánh dấu hoàn thiện vĩnh viễn"** (kèm dialog xác nhận) cho các mục `UNTIL_DONE`.

- [ ] **Step 1: Implement `ItemsManagerController` với CRUD projects & tracking items + `completeUntilDonePermanently`**
- [ ] **Step 2: Implement `ItemsManagerView` và 2 form dialog**
- [ ] **Step 3: Run `fvm flutter analyze` và commit**

```powershell
git add lib/modules/items_manager/
git commit -m "feat: implement Items & Projects Manager with Until-Done completion"
```

---

### Task 10: Tab 3 — Tổng kết Thứ 6 & Lịch sử (`WeeklySummary`)

**Files:**
- Create: `lib/modules/weekly_summary/weekly_summary_controller.dart`, `lib/modules/weekly_summary/weekly_summary_view.dart`

**Interfaces:**
- Consumes: `FirestoreService`, `TelegramService`, `WorkingDayHelper`, `ReportFormatter`
- Produces: Chọn tuần (tuần hiện tại hoặc lùi các tuần trước), hiển thị Compliance Score tổng + theo từng dự án + từng hạng mục, danh sách mục `YELLOW`/`RED` cần chú ý, lịch sử log chi tiết theo ngày, nút **Copy báo cáo (Markdown/Text)** vào Clipboard và nút **Gửi báo cáo Telegram**.

- [ ] **Step 1: Implement `WeeklySummaryController` tính toán số liệu tuần từ stream logs & items**
- [ ] **Step 2: Implement `WeeklySummaryView` với thẻ Compliance, danh sách Vàng/Đỏ, lịch sử từng hạng mục, và 2 nút hành động (Copy + Send Telegram)**
- [ ] **Step 3: Run `fvm flutter analyze` và commit**

```powershell
git add lib/modules/weekly_summary/
git commit -m "feat: implement Weekly Summary, Compliance Score, and Telegram/Markdown export"
```

---

### Task 11: Tab 4 — Cài đặt Lịch nhắc & Tích hợp (`Settings`)

**Files:**
- Create: `lib/modules/settings/settings_controller.dart`, `lib/modules/settings/settings_view.dart`

**Interfaces:**
- Consumes: `FirestoreService`, `NotificationService`, `TelegramService`, `JiraService`, `SecureStorageService`, `AuthService`
- Produces: Chỉnh giờ nhắc (09:00, 17:30, Thứ 6 15:00), chọn ngày làm việc T2–CN, thêm/xóa ngày nghỉ lễ (`holidays`), nhập & test **Telegram Bot** (`botToken` lưu SecureStorage, `chatId` lưu Firestore, nút "Gửi tin nhắn thử"), nhập & test **Jira Cloud API** (`baseUrl`, `email`, `projectKeys`, `apiToken` lưu SecureStorage, nút "Kiểm tra kết nối"), thông tin tài khoản & Đăng xuất.

- [ ] **Step 1: Implement `SettingsController` (lưu config -> tự động gọi `NotificationService.rescheduleWorkdayNotifications`)**
- [ ] **Step 2: Implement `SettingsView`**
- [ ] **Step 3: Run `fvm flutter analyze` và commit**

```powershell
git add lib/modules/settings/
git commit -m "feat: implement Settings screen for schedule, holidays, Telegram, and Jira"
```

---

### Task 12: Kiểm thử Toàn diện & Xác minh Build

**Files:**
- Modify: `test/widget_test.dart` (cập nhật smoke test phù hợp với app mới)

**Interfaces:**
- Consumes: Toàn bộ codebase
- Produces: Toàn bộ unit/widget tests pass, `fvm flutter analyze` sạch lỗi, kiểm tra build APK debug thành công.

- [ ] **Step 1: Cập nhật `test/widget_test.dart` và chạy toàn bộ test suite**

Run: `fvm flutter test`
Expected: Tất cả tests PASS.

- [ ] **Step 2: Chạy static analysis**

Run: `fvm flutter analyze`
Expected: `No issues found!`.

- [ ] **Step 3: Kiểm tra build Android APK debug**

Run: `fvm flutter build apk --debug`
Expected: Build thành công (`app-debug.apk`).

- [ ] **Step 4: Commit**

```powershell
git add test/
git commit -m "test: update widget smoke test and verify full test suite"
```
