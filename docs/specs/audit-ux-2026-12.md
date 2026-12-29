# Đặc tả: Sửa trải nghiệm theo rà soát 03/12/2026 (ghi nhiều lần, nút Quay lại, lúc mở app, thư viện món hỏng, đèn pin khi quét)

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/audit-ux-2026-12.md](../design/audit-ux-2026-12.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: mục 92 trong docs/status.md

## Mục tiêu

Sửa năm chỗ trong [báo cáo rà soát 03/12/2026](../audit-flow-perf-ux-2026-12-03.md) có đổi hành vi nên cần đặc tả:

| Mục | Việc |
|---|---|
| A (L2) | Ghi nhiều lần uống một lúc: một phản hồi chung, Hoàn tác gỡ cả nhóm. |
| B (L3) | Nút Quay lại lùi từng bước onboarding và đưa tab khác về Hôm nay. Form đã sửa thì hỏi trước khi bỏ. |
| C (L5) | Lúc mở app: màn chờ cùng màu nền với app, không nháy vòng xoay, không có hiệu ứng chuyển trang. |
| D (T3) | Thư viện món hỏng thì màn Ghi món vẫn dùng được món gần đây, món tự tạo, Nhập theo nhãn. |
| E (T5) | Màn quét mã có đèn pin và khung ngắm. |

Nhóm sửa lỗi không cần đặc tả (L1, L4, L6, H1, H4, H7, H8, T4, phần tắt camera của T5) đã làm ở PR #132.

## Người dùng và tình huống

- **A:** người uống 3 viên lúc 8 giờ bấm "Đã uống cả 3" ở Hôm nay, hoặc "Ghi đã chọn (3)" trên bảng nhắc giờ. Bấm nhầm thì bấm Hoàn tác và mong cả 3 lần được gỡ.
- **B:** người dùng Android bấm nút Quay lại của hệ thống, hoặc vuốt từ mép màn hình.
  - Ở bước Đồng ý trong onboarding, họ mong về bước trước, không mong thoát app.
  - Ở tab Nhật ký, họ mong về Hôm nay.
  - Đang nhập dở nhãn sản phẩm mà lỡ vuốt, họ không muốn mất hết.
- **C:** mỗi lần mở app, người dùng thấy màn chờ trắng rồi tới vòng xoay rồi tới Hôm nay. Các màn này nhảy màu và có hiệu ứng.
- **D:** tệp thư viện món hỏng (hiếm, nhất là sau sửa H1). Người dùng vẫn muốn ghi lại món gần đây.
- **E:** quét chai lọ bóng ở chỗ tối.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md.
- Không đổi engine, gói dữ liệu hay cách tính giới hạn.
- **A:** chỉ đổi cách ghi và cách phản hồi khi ghi nhiều lần. Ghi một lần giữ như cũ.
- **E:** đèn pin là tính năng của camera trên máy. Không thêm quyền mới, vì quyền camera đã có.

## Nguồn

Không có số hay quy tắc dinh dưỡng mới.

- **B:** theo [nguyên tắc điều hướng của Android](https://developer.android.com/guide/navigation/principles): Quay lại về màn bắt đầu trước khi thoát app.
- **Tối đa 3 lần chạm** và **vùng chạm 48 dp:** nguyên tắc thiết kế của app.

## Thiết kế kỹ thuật

### A. Ghi nhiều lần uống một lúc (L2)

**Repository:** `SupplementDoseRepository` thêm `recordScheduledDoses({required List<({Schedule schedule, String day})> items, required DateTime at, ExpiredBoxChoice expiredBoxes = ask})`.

1. Đọc báo cáo của ngày một lần, trước khi ghi.
2. **Kiểm kho trước khi ghi.** Nếu có sản phẩm chỉ còn hộp hết hạn và `expiredBoxes == ask`, trả `DoseNeedsExpiredChoice` và không ghi gì.
3. **Ghi cả nhóm trong một giao dịch** (`JournalRepository.transaction`). Một lần hỏng thì không lần nào được ghi.
4. Đọc báo cáo sau khi ghi một lần, rồi so với báo cáo trước.
5. **Trả một `FoodLogFeedback` chung:**
   - `savedDoseIds` là danh sách mới;
   - câu tóm tắt mới `ScheduledGroupSummary(count, outOfStock)`, ví dụ "Đã ghi 3 lần uống";
   - cờ vượt giới hạn mới của cả nhóm;
   - thiếu kho theo từng sản phẩm.

**ViewModel và luồng** (`scheduled_dose_flow.dart`):

- **Nơi dùng:** nút "Đã uống cả N" ở thẻ lần uống kế tiếp, và nút "Ghi đã chọn (N)" trên bảng nhắc giờ (mở từ màn hoặc từ thông báo).
- **N = 1:** giữ luồng cũ.
- **Hộp hết hạn:** hỏi một lần cho cả nhóm, bằng hộp thoại đã có. Lựa chọn áp cho mọi sản phẩm chỉ còn hộp hết hạn.
- **Hoàn tác:** gỡ cả nhóm trong một giao dịch. Dùng `ScheduledDoseActions.undoGroup(ids)`, không giữ ViewModel đã hủy (như P1-2).
- **Phản hồi:**
  - **Không vượt:** thông báo nhỏ "Đã ghi N lần uống", nút Hoàn tác. Có sản phẩm hết kho thì thêm "· Kho đã hết"; mọi sản phẩm thiếu kho đều chưa có hộp nào thì thêm "· Chưa có hộp" (29/12/2026). Nút "Thêm hộp" chỉ có khi đúng một sản phẩm hết kho.
  - **Vượt giới hạn mới:** một bảng cảnh báo cho cả nhóm, liệt kê mọi chất vừa vượt. Nút "Hoàn tác lần ghi" gỡ cả nhóm.

### B. Nút Quay lại (L3)

**Onboarding** (`_ConsentFlow`):

- Dùng `PopScope(canPop: bước == welcome)`. Quay lại thì về bước trước:
  - Đồng ý → Điều kiện;
  - Chưa đủ điều kiện → Điều kiện;
  - Điều kiện → Chào mừng.
- Ở bước Chào mừng thì thoát app như mặc định.
- Màn hồ sơ cơ thể (`/body-profile`) là route riêng, nên giữ hành vi của route.

**Màn chính** (`HomeScreen`): dùng `PopScope(canPop: tab == Hôm nay)`. Đang ở tab khác thì Quay lại đưa về Hôm nay. Ở Hôm nay thì thoát app.

**Form có dữ liệu chưa lưu:**

- **Các form áp dụng:**
  - Nhập theo nhãn (món);
  - Thông tin sản phẩm và thành phần, khi thêm hoặc sửa;
  - Đặt và sửa lịch;
  - Mật khẩu sao lưu ra tệp và lên Drive.
- **"Đã sửa"** là giá trị khác lúc mở form. ViewModel có `bool get hasUnsavedChanges`.
- **Khi đã sửa:** Quay lại, vuốt từ mép hay nút ← trên thanh tiêu đề đều hỏi "Bỏ thay đổi?". Hộp thoại có hai nút "Ở lại" và "Bỏ thay đổi"; chữ chốt ở bước thiết kế. Chưa sửa gì thì đóng ngay.
- **Cách làm:** dùng `PopScope(canPop: !hasUnsavedChanges, onPopInvokedWithResult: …)`. Cách này chạy được với cử chỉ Quay lại dự đoán của Android 14 trở lên.
- **Helper dùng chung:** đặt ở `ui/core/` (`confirmDiscardChanges(context)`).

### C. Lúc mở app (L5)

- **Màu nền màn chờ của Android:** `LaunchTheme`, `NormalTheme` và `launch_background` dùng màu nền của app. Chế độ sáng là #F7F9F8 (`values/`), chế độ tối là #111413 (`values-night/`).
  - Android 12 trở lên tự hiện màn chờ của hệ thống, gồm icon app trên nền `windowSplashScreenBackground`. Thêm `values-v31/`, `values-night-v31/` để đặt cùng màu.
- **Màn `/status/loading`:** 300 ms đầu chỉ có màu nền, sau đó mới hiện vòng xoay. Mở nhanh thì không thấy vòng xoay.
- **Bỏ hiệu ứng chuyển trang** khi chuyển giữa màn trạng thái và màn chính (`RootPage` cho route gốc, từ 04/12/2026 thay `NoTransitionPage`: trang kiểu đó làm màn chính đứng yên dưới màn con đang mở, ripple trên thẻ vừa chạm chạy tới hết). Mở màn con từ màn chính vẫn có hiệu ứng như cũ, màn chính lùi và mờ đi.
- **iOS:** chưa có thư mục `ios/`, nên làm khi thêm iOS.

### D. Thư viện món hỏng (T3)

- **`AddFoodScreen`:** bỏ màn lỗi toàn trang. Ô tìm, món gần đây, món tự tạo và nút Nhập theo nhãn vẫn như thường.
- **Khi tìm:** kết quả món tự tạo vẫn hiện. Chỗ kết quả thư viện thay bằng dải báo lỗi, dùng chữ đã có "Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng."
- **Màn khác dùng thư viện** (chi tiết món, khẩu phần): giữ báo lỗi như hiện nay.

### E. Đèn pin và khung ngắm khi quét (T5)

**Bộ điều khiển camera** (`BarcodeService`):

- `buildLivePreview` dựng một widget có trạng thái, tự giữ `MobileScannerController(formats: EAN-13, EAN-8, UPC-A, UPC-E)`.
- Widget tự dừng camera khi app vào nền, chạy lại khi app trở lại. Hủy thì `dispose`.
- Phần lọc theo loại mã ở PR #132 vẫn giữ.

**Đèn pin:**

- Nút tròn 48 dp ở góc khung camera, đổi icon theo trạng thái.
- Trình đọc màn hình đọc "Bật đèn pin" hoặc "Tắt đèn pin".
- Máy không có đèn thì không có nút.
- Đèn tự tắt khi khung camera đóng.

**Khung ngắm:** viền chữ nhật ở giữa khung camera (từ 04/12/2026 khung camera cao 208 dp trong thẻ, thay 180 dp). `scanWindow` giới hạn vùng nhận mã trong khung, nên mã nằm ngoài khung không được nhận.

**Bản giả:** `FakeBarcodeService` có đèn pin giả để test.

## Tiêu chí đạt

**A. Ghi nhiều lần**

- [x] "Đã uống cả 3" ghi 3 lần uống cùng giờ, trong một giao dịch, và hiện một thông báo nhỏ "Đã ghi 3 lần uống". Hoàn tác gỡ cả 3 và trả lại kho.
- [x] Ghi cả nhóm mà có lần hỏng thì không lần nào được ghi, và báo "Chưa lưu được. Thử lại".
- [x] Nhóm làm vượt giới hạn: một bảng cảnh báo liệt kê mọi chất vừa vượt. "Hoàn tác lần ghi" gỡ cả nhóm.
- [x] Có sản phẩm chỉ còn hộp hết hạn: hỏi một lần, trước khi ghi. Đóng hộp thoại thì không ghi.
- [x] "Ghi đã chọn (N)" trên bảng nhắc giờ chạy giống hệt.

**B. Nút Quay lại**

- [x] Onboarding: Quay lại ở bước Đồng ý thì về bước Điều kiện, ở bước Điều kiện thì về Chào mừng, ở Chào mừng thì thoát.
- [x] Màn chính: Quay lại ở tab Nhật ký, Bổ sung, Tôi thì về Hôm nay. Ở Hôm nay thì thoát.
- [x] Bốn form ở mục B: đã sửa thì Quay lại, vuốt hay nút ← đều hỏi. "Ở lại" giữ nguyên dữ liệu, "Bỏ thay đổi" thì đóng. Chưa sửa thì đóng ngay.

**C. Lúc mở app**

- [x] Màu nền màn chờ đúng màu nền app ở cả chế độ sáng và tối (kiểm tệp tài nguyên).
- [x] Màn đang tải không hiện vòng xoay trong 300 ms đầu.
- [x] Chuyển từ màn trạng thái sang màn chính không có hiệu ứng.

**D. Thư viện món hỏng**

- [x] Màn Ghi món vẫn hiện món gần đây, món tự tạo và Nhập theo nhãn.
- [x] Khi tìm thì hiện dải báo lỗi ở chỗ kết quả thư viện.

**E. Đèn pin và khung ngắm**

- [x] Có nút đèn pin 48 dp với nhãn đọc đúng trạng thái. Máy không có đèn thì không có nút.
- [x] Khung ngắm hiện ở giữa; mã ngoài khung không được nhận.
- [x] Camera dừng khi app vào nền và chạy lại khi trở lại. Phần này kiểm trên máy thật.

**Chung**

- [x] Chữ 200% ở màn 360 dp không tràn ở mọi màn có thay đổi.

## Ngoài phạm vi

- T1 (nhắc sao lưu, tự sao lưu), T2 (một cách xóa chung), T6 (giờ theo bữa): chờ chủ dự án quyết.
- H2, H3, H5, H6, H9: cần đo trước.
- iOS (mục C).
- Hỏi "Bỏ thay đổi?" ở form ngắn: Ghi nước, buổi tập, sửa món. Các form này đã có Hoàn tác hoặc chỉ có ít ô.

## Quyết định (chủ dự án, 03/12/2026: làm theo đề xuất)

1. **A:** ghi cả nhóm trong một giao dịch. Một lần hỏng thì không lần nào được ghi.
2. **B:** đang xem ngày khác ở Hôm nay thì Quay lại vẫn thoát app, không về hôm nay trước. Nút "Hôm nay" trên thanh ngày đã làm việc này.
3. **C:** trước Android 12, màn chờ chỉ có màu nền, không có icon. Android 12 trở lên hệ thống tự hiện icon.
4. **E:** khung ngắm giới hạn vùng nhận mã.
