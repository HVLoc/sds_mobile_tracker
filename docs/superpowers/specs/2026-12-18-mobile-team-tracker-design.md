# Tài liệu Thiết kế: Ứng dụng Theo dõi & Thông báo Công việc Team Mobile

**Ngày:** 2026-12-18  
**Trạng thái:** Đã duyệt (Firebase Project: `sdsmobile-b5062`)  
**Nền tảng:** Flutter (Android & iOS/Apple) — Flutter 3.35.0 (Dart 3.9.0)

---

## 1. Mục tiêu & Lý do (Intent & Why)

Quản lý team Mobile (Mobile Team Manager / Tech Lead) phụ trách nhiều dự án song song cần một cơ chế nhắc nhở có kỷ luật, liên tục để đảm bảo 10 nhóm đầu việc trọng tâm không bị trôi, không bị làm đối phó ("tick cho có"), và không bị bỏ quên giữa các dự án.

Ứng dụng giải quyết vấn đề bằng 4 cơ chế cốt lõi:
1. **Daily Update Gate:** Không cho phép đánh dấu hoàn thành suông — bắt buộc chọn trạng thái đèn giao thông (`Xanh` / `Vàng` / `Đỏ`) và nhập nội dung cập nhật thực tế trong ngày.
2. **Carry-over:** Mục chưa cập nhật ở ngày làm việc trước tự động đẩy lên đầu danh sách ngày làm việc tiếp theo kèm badge `Tồn X ngày`.
3. **Until-Done:** Các hạng mục đặc thù theo dự án (như Dự án CA) duy trì nhắc liên tục đến khi quản lý xác nhận hoàn thiện vĩnh viễn.
4. **Hệ thống thông báo đa tầng & Tích hợp:** Kết hợp Local Notification đúng giờ làm việc (T2–T6), Firebase Cloud Messaging (FCM), cảnh báo/báo cáo qua Telegram Bot API, và đồng bộ dữ liệu ticket từ Jira REST API.

---

## 2. Phạm vi (Goals, Non-goals, Anti-goals)

### Goals (Trong phạm vi)
- Đầy đủ 4 màn hình chính dùng **GetX** (`get`) cho State Management, Dependency Injection và Routing.
- Lưu trữ **Cloud-first** trên **Firebase** (Firebase Auth + Cloud Firestore có offline persistence) để đồng bộ đa thiết bị.
- Khởi tạo sẵn **10 hạng mục mặc định** (và 2 dự án mẫu `SUPERAPP`, `CA`) theo đặc tả, cho phép CRUD hạng mục, dự án, gán PIC, quản lý chế độ `UNTIL_DONE`.
- Tính toán chính xác `Tồn X ngày` (chỉ đếm ngày làm việc T2–T6, trừ ngày nghỉ lễ) và `Compliance Score` theo tuần/hạng mục/dự án.
- Hệ thống thông báo đầy đủ:
  - Local Notification: 09:00 sáng (T2–T6), 17:30 chiều (T2–T6, tự động hủy nếu mọi mục trong ngày đã cập nhật xong), 15:00 Thứ 6 (Tổng kết tuần).
  - FCM client integration (`firebase_messaging`): xin quyền, lưu token vào `users/{uid}`, xử lý foreground/background/tap navigation (phục vụ push từ Firebase Console hoặc Cloud Functions khi nâng cấp sau; lịch nhắc tự động hàng ngày không cần server trả phí do đã có Local Notification + Telegram Bot).
  - Telegram Bot API: tự động gửi cảnh báo khi có log `YELLOW` / `RED` mới (hoặc chuyển trạng thái sang Vàng/Đỏ), và gửi báo cáo Tổng kết Thứ 6 bằng 1 chạm.
- Tích hợp Jira REST API v3 (GĐ 2) cho mục #6 (`Jira, Worklog & Deadline`): kéo ticket Blocked, sắp trễ hạn, thiếu worklog.
- Xuất báo cáo nhanh dạng Markdown/Text (copy clipboard hoặc gửi thẳng Telegram).

### Non-goals (Chưa làm trong đợt này)
- Kết nối trực tiếp App Store Connect API & Google Play Developer API (mục #10 giữ cấu trúc mở rộng sẵn để gắn sau).
- Tóm tắt và phân tích tự động bằng AI (GĐ 3).
- Quản lý phân quyền nhiều vai trò phức tạp cho cả team (đây là công cụ cá nhân/quản lý của Tech Lead).

### Anti-goals
- Không cho phép tick hoàn thành nhanh mà bỏ qua form cập nhật (vi phạm nguyên tắc Daily Update Gate).
- Không gửi thông báo làm phiền vào Thứ 7, Chủ nhật hoặc ngày nghỉ lễ đã khai báo.

---

## 3. Ràng buộc kỹ thuật (Constraints)

- **Flutter SDK:** 3.35.0 (quản lý qua FVM nếu cần, Dart 3.9.0).
- **Bảo mật credential:** Token của Telegram Bot và Jira API Token **không lưu lên Firestore** dưới dạng plaintext; lưu cục bộ an toàn bằng `flutter_secure_storage`.
- **Hoạt động Offline:** Nhờ Firestore offline persistence, người dùng vẫn xem và cập nhật checklist khi mất mạng; dữ liệu tự đồng bộ khi có mạng trở lại.
- **Lịch 17:30 thông minh:** Thay vì chạy background service liên tục (dễ bị Android/iOS kill), app lập lịch sẵn cho các ngày làm việc và **chủ động hủy notification ID của 17:30 ngày hôm đó** ngay khi hạng mục cuối cùng trong ngày được lưu log.

---

## 4. Các phương án đã cân nhắc (Approaches)

1. **Phương án 1 — Local-first (Riverpod + Drift/SQLite):** Nhanh, không cần backend, nhưng không đồng bộ được giữa nhiều thiết bị.
2. **Phương án 2 — Nhẹ tối đa (Provider + Hive):** Khởi tạo nhanh nhưng thiếu truy vấn quan hệ và không đồng bộ cloud.
3. **Phương án 3 (Đã chọn) — Cloud-first (GetX + Firebase + Đầy đủ thông báo):**
   - Dùng **GetX** (`GetxController`, `GetMaterialApp`, `Bindings`) giúp tổ chức code gọn, reactive UI nhanh.
   - Dùng **Firebase** (Auth + Firestore + FCM) để đồng bộ đa thiết bị và nhận push notification.
   - Kết hợp **Local Notifications + Telegram Bot + Jira API** để đáp ứng trọn vẹn GĐ 1 và phần lõi GĐ 2 mà không cần dựng thêm server trung gian.

---

## 5. Thiết kế Kiến trúc & Mô hình Dữ liệu

### 5.1. Cấu trúc Module (GetX Pattern)
- `lib/core/`: constants, theme (Material 3), date/working-day helpers, secure storage wrapper.
- `lib/data/models/`: `ProjectModel`, `TrackingItemModel`, `DailyUpdateLogModel`, `ScheduleConfigModel`, `JiraSummaryModel`.
- `lib/data/services/`:
  - `AuthService` (Firebase Auth — **Email/Password** + **Google Sign-In** trên project `sdsmobile-b5062`).
  - `FirestoreService` (CRUD `projects`, `tracking_items`, `daily_update_logs`, `schedule_config` dưới `users/{uid}/...`, kèm `firestore.rules` bảo mật theo `request.auth.uid == userId`).
  - `NotificationService` (`flutter_local_notifications` + `timezone` + `firebase_messaging`).
  - `TelegramService` (`Dio` gọi `https://api.telegram.org/bot<token>/sendMessage`).
  - `JiraService` (`Dio` gọi Jira REST API v3 Search & Worklog check).
- `lib/modules/`:
  - `auth/` (Login / Register / Quick Start)
  - `shell/` (BottomNavigationBar 4 tab chính)
  - `daily_checklist/` (Tab 1: Hôm nay + Modal Update Gate + Widget Jira mục #6)
  - `items_manager/` (Tab 2: Quản lý Hạng mục & Dự án + Until-Done)
  - `weekly_summary/` (Tab 3: Tổng kết Thứ 6, Compliance Score, Lịch sử, Copy/Telegram)
  - `settings/` (Tab 4: Cài đặt lịch nhắc, ngày lễ, Telegram Bot, Jira API)

### 5.2. Mô hình Dữ liệu trên Firestore (`users/{uid}/...`)

1. **`projects/{projectId}`**
   - `id`, `name`, `code` (vd: `SUPERAPP`, `CA`), `isActive` (bool), `createdAt`.
2. **`tracking_items/{itemId}`**
   - `id`, `title`, `category` (5 giá trị: `Vận hành & Deadline`, `Vận hành & Chất lượng`, `Dự án trọng điểm`, `Chất lượng & Kỹ thuật`, `Chuẩn hóa & AI`)
   - `description`, `projectScope` (`ALL` | `SPECIFIC`), `projectId` (nullable)
   - `mode` (`RECURRING_DAILY` | `UNTIL_DONE`), `isCompletedPermanently` (bool)
   - `integrationKey` (String? — giá trị `'JIRA'` cho mục #6, `'STORE_REVIEW'` cho mục #10, giúp giữ liên kết tích hợp dù user sửa tên/thứ tự)
   - `picName`, `isActive` (bool), `isDefault` (bool), `sortOrder` (int), `createdAt`, `updatedAt`.
   - *Seed tự động (10 hạng mục mặc định + 2 dự án `SUPERAPP`, `CA`):*
     1. **Audit code** (`Chất lượng & Kỹ thuật`, `RECURRING_DAILY`, `ALL`) — Nợ kỹ thuật (P0/P1/P2), kiến trúc, performance, coding convention, ticket refactor.
     2. **Kiểm tra bảo mật** (`Chất lượng & Kỹ thuật`, `RECURRING_DAILY`, `ALL`) — Checklist OWASP MASVS, lưu trữ local, API, SSL pinning, obfuscation, vá lỗi Critical/High.
     3. **Hiện trạng Auto test** (`Chất lượng & Kỹ thuật`, `RECURRING_DAILY`, `ALL`) — % Coverage luồng core, tỉ lệ pass/fail trên CI/CD, danh sách test flaky cần xử lý.
     4. **Tiến độ Super APP** (`Dự án trọng điểm`, `RECURRING_DAILY`, `SPECIFIC: SUPERAPP`) — Tích hợp mini-app, core SDK, quy chuẩn giao tiếp Host–MiniApp, hiệu năng & dung lượng app.
     5. **Áp dụng Superpowers** (`Chuẩn hóa & AI`, `RECURRING_DAILY`, `ALL`) — Triển khai `obra/superpowers` (plan, TDD, systematic debugging, code review) đồng bộ cho team.
     6. **Jira, Worklog & Deadline** (`Vận hành & Deadline`, `RECURRING_DAILY`, `ALL`, `integrationKey: 'JIRA'`) — Trạng thái ticket, log worklog đầy đủ cuối ngày, lọc sớm task Blocked hoặc có nguy cơ chậm deadline.
     7. **Dự án CA** (`Dự án trọng điểm`, `UNTIL_DONE`, `SPECIFIC: CA`) — Lộ trình báo cáo bảo mật, audit SDK/BE/API với bên thứ 3 & kiểm soát chất lượng SDK chặt chẽ hơn.
     8. **Rule code Mobile chuẩn** (`Chuẩn hóa & AI`, `RECURRING_DAILY`, `ALL`) — Viết bộ rule code Mobile theo chuẩn, cập nhật liên tục từ lỗi lặp lại và đồng bộ vào lint/CI/AI agent.
     9. **Tài liệu nghiệp vụ bằng AI** (`Chuẩn hóa & AI`, `RECURRING_DAILY`, `ALL`) — Dùng AI trích xuất và cập nhật full tài liệu nghiệp vụ cho toàn bộ dự án theo các thay đổi mới.
     10. **Kiểm tra đánh giá (Rate & Review) ứng dụng hằng ngày** (`Vận hành & Chất lượng`, `RECURRING_DAILY`, `ALL`, `integrationKey: 'STORE_REVIEW'`) — Theo dõi điểm rating App Store & Google Play, đọc review 1–2 sao mới, tạo ticket xử lý lỗi.
3. **`daily_update_logs/{itemId}_{yyyy-MM-dd}`**
   - `id`, `itemId`, `date` (`YYYY-MM-DD`), `status` (`GREEN` | `YELLOW` | `RED`), `note` (String, bắt buộc non-empty), `linkUrl` (String?), `lastNotifiedStatus` (String? — chống gửi trùng Telegram khi sửa typo), `createdAt`, `updatedAt`.
4. **`schedule_configs/default`**
   - `workingDays` (`List<int>`, mặc định `[1, 2, 3, 4, 5]` theo `DateTime.monday..friday`)
   - `holidays` (`List<String>`, định dạng `YYYY-MM-DD`)
   - `morningReminderTime` (`"09:00"`), `eodReminderTime` (`"17:30"`)
   - `weeklySummaryDay` (`5`), `weeklySummaryTime` (`"15:00"`)
   - `telegramEnabled` (bool), `telegramChatId` (String), `notifyOnYellowRed` (bool)
   - `jiraEnabled` (bool), `jiraBaseUrl` (String), `jiraEmail` (String), `jiraProjectKeys` (`List<String>`)

### 5.3. Logic Nghiệp vụ Cốt lõi

- **Tính `Tồn X ngày` (Carry-over) & Ngày nghỉ:**
  - Chỉ tính với item `isActive == true` và `!(mode == UNTIL_DONE && isCompletedPermanently)`.
  - Nếu hôm nay là ngày nghỉ (Thứ 7/CN hoặc nằm trong `holidays`), Tab 1 hiển thị banner "Hôm nay là ngày nghỉ", giữ trạng thái đọc/xem lại và vẫn cho phép nhập bù nếu quản lý muốn, nhưng **không tính thêm ngày tồn** cho ngày nghỉ.
  - Nếu hôm nay chưa có log: đếm ngược các ngày làm việc (thuộc `workingDays`, không thuộc `holidays`, và `>= createdAt` của item) liền kề trước hôm nay (tối đa 30 ngày) mà không có log. Nếu số ngày thiếu >= 1 -> gắn badge `Tồn X ngày` và đẩy lên đầu danh sách.
- **Tính `Compliance Score` (Điểm kỷ luật tuần):**
  - *Quyết định thiết kế:* Đạt Daily Update Gate (có log hợp lệ, bất kể Xanh/Vàng/Đỏ) tính là 100% hoàn thành cho ngày đó (vì Vàng/Đỏ phản ánh rủi ro dự án chứ không phải lỗi kỷ luật).
  - Trong tuần làm việc (từ Thứ 2 đến ngày làm việc hiện tại hoặc Thứ 6): `Compliance (%) = (Tổng số log thực tế / Tổng số slot ngày làm việc hợp lệ của item đang active) * 100`.
  - Theo dự án: tính trên các item `projectScope == SPECIFIC && projectId == X` cộng với các item `projectScope == ALL`.
- **Daily Update Gate:**
  - Modal nhập nhanh gồm: chọn đèn `Xanh` / `Vàng` / `Đỏ`, ô nhập nội dung (có nút chèn nhanh mẫu 3 dòng: `Đã chốt: ...\nĐang làm: ...\nVướng mắc: ...`), ô đính kèm link Jira/PR (tùy chọn). Với item `UNTIL_DONE`, có thêm công tắc/nút phụ "Đánh dấu hoàn thiện vĩnh viễn" (xác nhận 2 bước).
  - Nút Lưu bị vô hiệu hóa nếu nội dung sau khi `trim()` rỗng.
  - Sau khi lưu thành công:
    1. Kiểm tra nếu tất cả item cần theo dõi hôm nay đã có log -> hủy lịch nhắc 17:30 hôm nay.
    2. Nếu `status` là `YELLOW` hoặc `RED`, Telegram đang bật (`telegramEnabled && notifyOnYellowRed`), và `lastNotifiedStatus != status` (chỉ bắn khi tạo mới hoặc đổi trạng thái cảnh báo, tránh spam khi sửa chính tả) -> gửi cảnh báo qua `TelegramService` và cập nhật `lastNotifiedStatus`.
- **Notification Engine:**
  - Mỗi khi mở app hoặc thay đổi `ScheduleConfig`, tính lại lịch thông báo local cho 14 ngày làm việc tiếp theo (tránh vượt giới hạn số lượng pending notifications trên iOS/Android) cho 3 mốc: Sáng (`09:00`), Cuối ngày (`17:30` — bỏ qua ngày hôm nay nếu hôm nay đã xong hết), và Tổng kết tuần (`Thứ 6 15:00`).
  - Payload của mỗi notification chứa `route` để khi tap mở thẳng màn hình tương ứng (`daily_checklist` hoặc `weekly_summary`).
- **Tích hợp Jira (Mục #6 — Jira Cloud REST API v3 `/rest/api/3/search/jql`):**
  - Kéo tối đa 3 nhóm JQL theo `jiraProjectKeys`:
    1. **Blocked / Flagged:** `project in (...) AND (status = "Blocked" OR "Flagged" is not EMPTY) AND statusCategory != Done`
    2. **Sắp trễ hạn:** `project in (...) AND duedate <= 2d AND statusCategory != Done`
    3. **In Progress thiếu worklog:** `project in (...) AND statusCategory = "In Progress" AND (timespent is EMPTY OR timespent = 0) AND updated >= startOfWeek()`
  - Hiển thị tóm tắt số lượng + danh sách rút gọn ngay trong card của mục #6, có nút "Chèn tóm tắt vào ghi chú" để điền nhanh vào Daily Update Gate.
- **Tài khoản & Chuyển đổi Anonymous (AuthService):**
  - Hỗ trợ chế độ Demo/Anonymous để dùng ngay; nếu người dùng đăng ký/đăng nhập Email sau đó, thực hiện `linkWithCredential` để giữ nguyên toàn bộ dữ liệu đã nhập.

---

## 6. Phần để lại cho người triển khai (What's left to the builder)

- Chi tiết giao diện Material 3 (bảng màu, typography, spacing, card layout).
- Cấu hình cụ thể `firebase_options.dart` / `google-services.json` (tạo cấu trúc sẵn hoặc placeholder hướng dẫn gắn project Firebase thật nếu chưa có file config).
- Viết unit test cho các logic cốt lõi: tính `Tồn X ngày` (qua cuối tuần, qua ngày lễ), tính `Compliance Score`, validate Daily Update Gate, và format báo cáo Markdown/Telegram.
