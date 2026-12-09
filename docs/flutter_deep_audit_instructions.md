# HƯỚNG DẪN RÀ SOÁT CHUYÊN SÂU DỰ ÁN FLUTTER (DEEP CODE AUDIT)

## VAI TRÒ
Đóng vai **Principal Flutter Engineer**. Hãy thực hiện một cuộc rà soát chuyên sâu (Deep Code Audit) toàn bộ dự án Flutter hiện tại để đánh giá khả năng mở rộng, hiệu năng thực tế (production), bảo mật và chi phí bảo trì dài hạn.

---

## QUY TẮC BẮT BUỘC
1. **CHẾ ĐỘ CHỈ ĐỌC (READ-ONLY):** Tuyệt đối KHÔNG tự ý chỉnh sửa bất kỳ file source code nào trong dự án. Chỉ được phép tạo mới file báo cáo `AUDIT_REPORT.md` ở thư mục gốc.
2. **DẪN CHỨNG CỤ THỂ:** Mọi vấn đề phát hiện ra PHẢI kèm theo đường dẫn file (`lib/...`), số dòng (hoặc tên class/hàm) và giải thích ngắn gọn tác động thực tế.
3. **KHÔNG BỎ SÓT:** Đọc kỹ `pubspec.yaml`, `analysis_options.yaml`, các file cấu hình nền tảng (`android/`, `ios/` nếu liên quan) và quét toàn bộ thư mục `lib/`.
4. **CHẠY CÔNG CỤ TĨNH (NẾU CÓ QUYỀN TERMINAL):** Trước khi đọc code, hãy chạy `dart analyze` và `flutter pub outdated` (hoặc đọc `analyze_report.txt` nếu đã có sẵn) để tổng hợp các lỗi lint/dependency.
5. **PHÂN LOẠI MỨC ĐỘ NGHIÊM TRỌNG:**
   - **[P0 - Critical]:** Gây crash app, memory leak, rò rỉ bảo mật, sai logic dữ liệu, nguy cơ bị từ chối khi lên Store.
   - **[P1 - High]:** Gây giật lag (jank), rebuild thừa diện rộng, kiến trúc rối khó bảo trì, thiếu xử lý lỗi/offline.
   - **[P2 - Medium]:** Vi phạm chuẩn Effective Dart, dead code, trùng lặp UI, khó viết unit/widget test.

---

## PHẠM VI RÀ SOÁT (THỰC HIỆN LẦN LƯỢT 4 PHA)

### Pha 1: Kiến trúc, Quản lý Trạng thái & Memory Leak
- **Tách biệt trách nhiệm:** Kiểm tra xem Widget (UI) có chứa business logic, gọi trực tiếp API hoặc truy vấn local DB không.
- **Quản lý phụ thuộc (DI):** Kiểm tra việc khởi tạo cứng (`new Class()`) bên trong Widget/Controller làm khó viết test.
- **Nhất quán State Management & Immutability:** Kiểm tra xem dự án có trộn lẫn nhiều cơ chế quản lý state gây rối không; State/Model có bất biến (`freezed`, `equatable`, `const`) không.
- **Memory Leak (Cực kỳ quan trọng):** Tìm tất cả `StreamSubscription`, `TextEditingController`, `AnimationController`, `ScrollController`, `FocusNode`, `Timer` bị quên `dispose()` hoặc `cancel()`.
- **Xử lý bất đồng bộ & An toàn kiểu dữ liệu:**
  - Kiểm tra xem các luồng tải dữ liệu có xử lý đủ 4 trạng thái: *Loading, Success, Empty, Error (kèm retry)* không.
  - Quét các toán tử `!` (null assertion), kiểu `dynamic`, và ép kiểu `as` có nguy cơ gây crash runtime.

### Pha 2: Hiệu năng Rendering (Performance) & UI/UX
- **Danh sách lớn:** Tìm các `ListView` không dùng `.builder` cho danh sách động, hoặc dùng `SingleChildScrollView` + `Column` cho dữ liệu dài.
- **Phạm vi Rebuild:** Tìm các điểm đặt listener/watch ở cấp quá cao làm rebuild cả màn hình; kiểm tra việc dùng hàm helper trả về Widget (`Widget _buildHeader()`) thay vì tách thành `StatelessWidget` + `const`.
- **Nghẽn UI Thread (Jank):** Kiểm tra các tác vụ nặng chạy trên Main Isolate (parse JSON lớn, nén/xử lý ảnh, mã hóa) chưa đưa vào `Isolate.run` / `compute`.
- **Hình ảnh & Animation:** Kiểm tra ảnh mạng có cache và giới hạn kích thước bộ nhớ (`memCacheWidth`/`memCacheHeight`) không; vùng animation liên tục có cân nhắc `RepaintBoundary` không.
- **Responsive & A11y:** Kiểm tra nguy cơ lỗi tràn chữ (`RenderFlex overflow`) khi người dùng tăng cỡ chữ hệ thống (`textScaler`), màn hình nhỏ, hoặc thiếu `SafeArea`.

### Pha 3: Bảo mật, Lưu trữ & Vòng đời Ứng dụng
- **Lưu trữ nhạy cảm:** Quét tìm API key, token, secret hardcode trong source code; kiểm tra xem token/thông tin nhạy cảm có đang bị lưu plain-text trong `SharedPreferences` hay SQLite thường thay vì `flutter_secure_storage` không.
- **An toàn mạng:** Kiểm tra link `http://` không bảo mật, cấu hình HTTP timeout, và cơ chế xử lý refresh token tập trung (Interceptor).
- **Vòng đời & Điều hướng:** Kiểm tra xử lý khi app vào background/resumed, nút Back trên Android, và chiến lược schema migration nếu có sử dụng local database (Drift, Isar, Sqflite, Hive...).

### Pha 4: Sẵn sàng Production, Testing & Dọn dẹp
- **Quan sát & Bắt lỗi (Observability):** Tìm các lệnh `print()` còn sót lại trong code; kiểm tra cơ chế bắt lỗi toàn cục (`FlutterError.onError`, `PlatformDispatcher.instance.onError`) và tích hợp Crashlytics/Sentry.
- **Môi trường & Build:** Kiểm tra việc tách biệt Flavor (`dev`, `staging`, `prod`) và cấu hình build release.
- **Testing:** Đánh giá hiện trạng thư mục `test/` (có bao phủ business logic cốt lõi không).
- **Dead Code:** Liệt kê các package trong `pubspec.yaml`, file, biến hoặc asset không còn được sử dụng.

---

## ĐẦU RA YÊU CẦU
Tạo file `AUDIT_REPORT.md` ở thư mục gốc của dự án theo đúng cấu trúc sau:

1. **Tổng quan sức khỏe dự án:** Bảng chấm điểm (thang điểm `/10`) cho từng nhóm (Kiến trúc, State & Memory, Hiệu năng, Bảo mật, Sẵn sàng Production) kèm nhận xét ngắn gọn.
2. **Danh sách chi tiết vấn đề:** Gom theo thứ tự ưu tiên từ **[P0]** -> **[P1]** -> **[P2]**. Mỗi mục ghi rõ:
   - Vị trí (`đường dẫn file : dòng / hàm`)
   - Mô tả vấn đề & tác động
   - Hướng khắc phục cụ thể
3. **Lộ trình Refactor đề xuất:** Chia thành các bước nhỏ, an toàn (Bước 1 sửa P0, Bước 2 sửa P1...) để lập trình viên/agent có thể xử lý dần mà không làm vỡ ứng dụng.