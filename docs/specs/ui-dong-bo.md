# Đặc tả: Đồng bộ giao diện theo Material Design 3

Trạng thái: Đã duyệt (03/12/2026: chủ dự án yêu cầu "làm tất cả theo M3 chuẩn", rồi "làm full luôn, đúng chuẩn m3 cho tôi không có ngoại lệ"; Q1–Q5 trả lời theo đó)
Thiết kế UX: [docs/design/ui-dong-bo.md](../design/ui-dong-bo.md)
Thứ tự MVP: mục 99 trong docs/status.md

## Mục tiêu

Mọi màn của app theo một bộ chuẩn chung: **Material Design 3** (M3, của Google). Thành phần dùng đúng hình dạng, kích thước, cỡ chữ, trạng thái và cách dùng của M3. Nhận diện WholeWell giữ ở hai chỗ: màu teal (làm hạt sinh bảng màu M3) và phông Be Vietnam Pro. Chỉ tự dựng thành phần khi M3 không có, và phần tự dựng dùng màu, chữ, khoảng cách của M3. **Không có ngoại lệ** so với M3 bản gốc, trừ một chỗ chủ dự án chọn ngày 04/12/2026: thông báo nhỏ có nút tự đóng sau 3 giây (dòng "Thông báo nhanh").

## Vì sao Material 3

- App đã chạy trên thư viện Material 3 của Flutter (`material_ui`, `useMaterial3: true`): thành phần có sẵn, sẵn trợ năng, chế độ tối và cỡ chữ lớn. Chỉ thêm một gói biểu tượng.
- Sản phẩm ra Android trước.
- **Chuẩn gốc là M3 bản gốc (baseline), không phải M3 Expressive:** [trang Flutter của M3](https://m3.material.io/develop/flutter) ghi Flutter hỗ trợ M3 bản gốc, chưa có Expressive; `material_ui` 1.11.1 mới có một phần ([theo dõi](https://github.com/flutter/flutter/issues/168813)). Một số trang m3.material.io đã viết theo Expressive; khi đó theo bản gốc (đây là phạm vi, không phải ngoại lệ).

## So sánh (dựng thử)

![So sánh hiện tại và Material 3](ui-dong-bo/so-sanh-material3.png)

Cùng một màn mẫu ở 360 dp: **A** theme hiện tại; **B** M3 chuẩn, nền sinh từ màu teal; **C** M3 chuẩn, giữ nền xám nhạt và thẻ trắng hiện tại.

![So sánh ba kiểu danh sách](ui-dong-bo/so-sanh-danh-sach.png)

Danh sách (tab Tôi): **1** hiện tại; **2** M3 trải hết bề ngang; **3** M3 khung nhóm, các dòng ngăn bằng khe nhỏ.

**Chọn: B và kiểu 2.**

## Hiện trạng

Soát ngày 03/12/2026 trên `main` (`e55a460`), máy ảo rộng 360 dp, dữ liệu giả lập 2 năm. Ảnh: [tab chính](ui-dong-bo/tab-chinh.png), [ghi nhật ký](ui-dong-bo/ghi-nhat-ky.png), [bổ sung và tab Tôi](ui-dong-bo/bo-sung-toi.png) (số dưới đây là số trên ảnh). Các màn còn lại (chào mừng, thiết lập, trạng thái dữ liệu, quét mã, DSLD, thông tin sản phẩm, xác nhận thành phần, các bảng, Drive, chính sách) dựng bằng widget test với dữ liệu giả lập cùng ngày.

### Lỗi hiển thị

| # | Lỗi | Ảnh | Nguyên nhân |
|---|---|---|---|
| E1 | **Tiêu đề mọi màn chỉ cao bằng chữ nội dung** (cỡ mặc định 14, M3 là 22) | 05, 06, 08–31 | `design_system/theme.dart` lấy `titleLarge` làm kiểu tiêu đề khi kiểu này chưa có cỡ chữ. Đã đo bằng test: cỡ chữ của tiêu đề không được đặt. |
| E2 | Chữ "Carb" bị bẻ thành "Car / b" | 02 | Bảng đạm, béo, carb không đủ chỗ ở 360 dp |
| E3 | Chữ "Sáng" bị bẻ thành "Sán / g" khi đang chọn | 17 | Thanh chia bốn ô, dấu chọn chiếm chỗ |
| E4 | Nhãn ô "Số khẩu phần (1 khẩu phần = …)" đè lên đường kẻ phía trên | 16 | Nhãn quá dài, ô đặt sát dòng Giờ uống |
| E5 | Hai thẻ ở Lần uống hôm nay chạm nhau | 18 | Khoảng cách trong dòng thời gian tự dựng |
| E6 | Thông báo sau khi ghi bổ sung lặp dòng "Đã vượt giới hạn Magie" hai lần | dựng thử | `supplement_dose_repository.dart` liệt kê mọi cờ (cả trong ngày lẫn trung bình 7 ngày), không khử trùng, không lọc theo chất lần uống góp vào; ghi món thì làm đúng |

### Thiếu đồng bộ hoặc lệch M3

| # | Chỗ lệch | Ảnh |
|---|---|---|
| D1 | Danh sách bốn kiểu: thẻ nhóm có vạch, phẳng, mỗi mục một thẻ, hàng phẳng trộn khung kiểu nút | 04, 06, 08, 15, 19, 20, 31 |
| D2 | Tiêu đề nhóm khác cỡ, đậm, màu | 04, 05, 06, 08, 15 |
| D3 | Nút chính ở ba vị trí: ghim đáy, trong nội dung, trên thanh tiêu đề; Ghi bổ sung có **hai nút "Lưu"** | 11–14, 16, 17, 21, 24, 27, 29 |
| D4 | Chọn giờ, ngày bốn kiểu | 13, 16, 17, 21, 24 |
| D5 | Ô nhập dùng lẫn nhãn nổi và nhãn rời; dấu "*" không có giải thích | 12, 13, 21, 23 |
| D6 | Chọn một trong vài mục dùng lẫn thanh chia ô, thẻ chọn, nút tròn | 08, 11, 23 |
| D7 | Nút "Đã uống" (tông nhạt) trên thẻ xanh nhạt trông như đang tắt | 01, 25 |
| D8 | Khung lưu ý bốn kiểu: nền xám, viền, hổ phách, nền đỏ | 02, 11, 28, 29 |
| D9 | Khoảng cách viết tay: 103 chỗ `EdgeInsets` viết số trong 41 tệp; 240 chỗ `SizedBox` viết số so với 166 chỗ dùng `AppSpacing` | |
| D10 | Nút nổi che nội dung | 02, 04, 05 |
| D11 | Biểu tượng lẫn hai bộ: Lucide trong nội dung, Material ở nút quay lại, mũi tên thả, dấu chọn, menu | 11, 19, 23 |
| D12 | Tên sản phẩm, tên chất, câu dài làm tiêu đề màn; khi tiêu đề đúng cỡ sẽ bị cắt (đo ở 360 dp) | 16, 19, 20, 21, 22 |
| D13 | 12 hộp thoại dùng nút Filled (gồm hộp thêm, sửa hộp ba nút) | |
| D14 | Mũi tên "Cao hơn", "Thấp hơn", vạch giới hạn, thanh sắp hết dùng màu viền cảnh báo: tương phản 1,8:1, cần 3:1 | 02, 05 |
| D15 | Hộp thoại "Xóa toàn bộ dữ liệu" viết hai bản | |

## Người dùng và tình huống

Người dùng hằng ngày trên điện thoại Android, rộng từ 360 dp, cỡ chữ tới 200%, sáng hoặc tối.

## Ràng buộc

- Quy tắc trong AGENTS.md và [docs/design/README.md](../design/README.md): vùng chạm tối thiểu 48 dp, chữ tới 200%, tương phản AA, không dùng riêng màu để truyền nghĩa, ghi tối đa ba lần chạm, "Ẩn số calo" ở mọi màn.
- Không đổi số liệu, quy tắc dinh dưỡng, lược đồ CSDL (chỉ thêm hàm xóa kèm bản chụp và chép lại). Số lần chạm của các luồng ghi không tăng.
- Thư viện thêm duy nhất: [`material_symbols_icons`](https://pub.dev/packages/material_symbols_icons) (Apache-2.0). Đo kích thước APK; vượt ngân sách trong `release.yml` thì dừng, hỏi chủ dự án. Không thêm thư viện giao diện khác; không chép giao diện của một app cụ thể.

## Nguồn

Không có số hay quy tắc dinh dưỡng mới.

Hướng dẫn M3, đọc bằng trình duyệt ngày 03/12/2026: [thanh tiêu đề](https://m3.material.io/components/app-bars/guidelines), [nút](https://m3.material.io/components/buttons/guidelines), [nút nổi mở rộng](https://m3.material.io/components/extended-fab/guidelines), [thẻ](https://m3.material.io/components/cards/guidelines), [danh sách](https://m3.material.io/components/lists/guidelines), [ô nhập](https://m3.material.io/components/text-fields/guidelines), [ô tìm](https://m3.material.io/components/search/guidelines), [thanh chia ô](https://m3.material.io/components/segmented-buttons/guidelines), [thẻ chọn](https://m3.material.io/components/chips/guidelines), [hộp thoại](https://m3.material.io/components/dialogs/guidelines), [bảng đáy](https://m3.material.io/components/bottom-sheets/guidelines), [thông báo nhanh](https://m3.material.io/components/snackbar/guidelines), [thanh điều hướng](https://m3.material.io/components/navigation-bar/guidelines), [chọn ngày](https://m3.material.io/components/date-pickers/guidelines), [chọn giờ](https://m3.material.io/components/time-pickers/guidelines), [màu riêng](https://m3.material.io/styles/color/advanced/define-new-colors), [công tắc](https://m3.material.io/components/switch/guidelines), [tiến trình](https://m3.material.io/components/progress-indicators/guidelines), [menu](https://m3.material.io/components/menus/guidelines), [biểu tượng](https://m3.material.io/styles/icons/overview).

Giá trị mặc định (cỡ chữ, góc, chiều cao) lấy từ mã token của `material_ui` 1.11.1 (`lib/src/generated/*_defaults_m3.g.dart`). Tương phản tính theo công thức WCAG trên màu do `ColorScheme.fromSeed` sinh ra.

## Thiết kế kỹ thuật

- **Dữ liệu:** lược đồ không đổi.
- **Xóa có Hoàn tác:** thông báo M3 có nút ở lại không hạn, nên cách "ẩn trước, xóa thật sau" của [audit-decisions-2026-12](audit-decisions-2026-12.md) (T2) làm kho và lần theo lịch trễ, bản sao lưu còn mục đã xóa, khôi phục xong rồi xóa thật có thể xóa nhầm. Đổi thành **xóa ngay kèm bản chụp mọi hàng** (`journal_db`), "Hoàn tác" chép lại đúng như cũ; hộp đã bị dùng hết thì chỉ trừ lại phần còn trừ được, lần theo lịch đã bị đánh dấu lại thì giữ lần mới. Khôi phục hay xóa toàn bộ dữ liệu thì đóng mọi thông báo và bỏ Hoàn tác đang chờ. (Từ 04/12/2026 thông báo tự đóng sau 3 giây theo ý chủ dự án; vẫn giữ cách xóa ngay, vì khi bật trình đọc màn hình thông báo vẫn ở lại không hạn.)
- **Nơi đặt mã:** theme và thành phần không có chữ, màu riêng của app ở `packages/design_system`; màu miền (nguồn, bổ sung, đạm, béo, carb, cảnh báo) ở `app/lib/ui/design_system/tokens.dart`; thành phần có chữ app ở `app/lib/ui/common/`.
- **E6:** `supplement_dose_repository.dart` chỉ liệt kê chất vượt trong ngày, mỗi chất một lần, chỉ chất lần uống này góp vào, như `food_repository.dart`.

### Nền chung theo M3

| Phần | Chuẩn |
|---|---|
| Chữ | Thang chữ M3 với Be Vietnam Pro: tiêu đề màn `titleLarge` 22; tiêu đề nhóm `titleSmall` 14 đậm (600), màu chữ chính (05/12/2026 đổi từ màu chính vì trông giống nút chữ; 06/12/2026 đổi từ màu chữ phụ vì trông như dòng phụ, chủ dự án góp ý); tên dòng `bodyLarge` 16; dòng phụ `bodyMedium` 14; chú thích `bodySmall` 12. Màn không đặt cỡ chữ. |
| Màu | Vai trò màu M3 sinh từ teal #1B6B5C, một hạt cho cả sáng và tối. Màu riêng (bổ sung, béo, trong khoảng, cảnh báo) sinh theo cách "custom color" của M3 từ màu gốc, đặt trong `ThemeExtension`; bảng và tương phản ở thiết kế. |
| Hình dạng | Mặc định M3: nút bo tròn hẳn, ô nhập góc 4, thẻ chọn góc 8, thẻ góc 12, nút nổi góc 16, hộp thoại và bảng đáy góc 28. |
| Khoảng cách | Lưới 4 dp (`AppSpacing`); lề màn 16; giữa các nhóm 24. |
| Biểu tượng | Material Symbols (outlined) ở mọi chỗ; bảng đổi từ Lucide ở thiết kế. |
| Theme | `design_system` chỉ còn đặt màu, phông, biểu tượng và chọn biến thể M3 (ô nhập viền, thông báo nổi, tiến trình bản mới); không ghi đè hình dạng, kích thước, kiểu chữ của thành phần. |

### Thành phần: chỗ trong app → thành phần M3

| Chỗ trong app (số chỗ) | Thành phần M3 | Quy tắc dùng | Lỗi, chỗ lệch |
|---|---|---|---|
| Thanh tiêu đề (38) | Top app bar nhỏ | Tiêu đề ngắn, không cắt, không xuống dòng; tên dài chuyển vào thân. Tối đa hai hành động; hạn chế menu ⋮ | E1, D12 |
| Biểu mẫu có nhập liệu | Full-screen dialog | ✕ và "Lưu" trên thanh; hỏi bỏ thay đổi khi đóng; lỗi dưới ô, không khóa nút; lưu hỏng thì hộp thoại | D3 |
| Bốn tab | Navigation bar | Giữ bốn tab; tab đang chọn dùng biểu tượng tô đặc; chạm lại tab đang chọn thì cuộn lên đầu | |
| Chọn ngày ở Hôm nay, Nhật ký | *Tự dựng* từ `IconButton`, `TextButton` đặt trên thanh tiêu đề; chạm mở Full-screen date picker | Về hôm nay bằng nút » (đổi 05/12/2026, trước là nhấn giữ ›) | |
| Nút nổi | Extended FAB | Hôm nay, Nhật ký, Bổ sung, Hộp; mỗi màn một nút; nhãn 1–2 từ; thu thành nút tròn khi cuộn xuống; thân chừa đáy | D10 |
| Nút chính (49 `FilledButton`, gồm 11 tông nhạt) | Filled button | Tối đa một nút mỗi màn; nhãn 1–3 từ, không xuống dòng. Việc chính trên thẻ nhấn mạnh dùng Filled | D3, D7 |
| Nút phụ (30 viền) | Filled tonal, Outlined | Cạnh thẻ chọn thì dùng tông nhạt, vì nút viền trông giống thẻ chọn. Nút trong thẻ cảnh báo, lỗi và nút thay mũi tên trên thẻ lần uống kế tiếp là nút viền (05/12/2026) | |
| Nút bậc ba, xóa (58 chữ) | Text button, list item | Nút chữ đứng riêng hay cạnh nội dung có biểu tượng đầu nút; xóa, rút đồng ý ở cuối trang là dòng danh sách màu lỗi có biểu tượng (05/12/2026: chỉ có chữ thì không ai biết bấm được) | |
| Khối tóm tắt (8 `Card`, 37 `SurfaceCard`) | Card | Mỗi thẻ một chủ đề (nước, lần uống, năng lượng); bỏ `SurfaceCard`; không dùng thẻ để gói danh sách | D1 |
| Danh sách (35 dòng) | List trải hết bề ngang | Biểu tượng đầu dòng, tên, dòng phụ tối đa ba dòng, giá trị hoặc mũi tên; không vạch giữa dòng | D1 |
| Tiêu đề nhóm | List subheader | Một kiểu | D2 |
| Ô nhập (38) | Outlined text field | Nhãn ngắn một dòng; đơn vị ở đuôi ô; giải thích ở chữ giúp; lỗi thay chữ giúp, có biểu tượng; bỏ dấu "*" | D5, E4 |
| Ô tìm (ghi món, buổi tập, DSLD, chất) | Search bar + search view toàn màn hình | Ô tìm dưới tiêu đề, chạm mở màn tìm; gợi ý khi chưa gõ | |
| Danh sách thả (10) | Dropdown menu | Thay `DropdownButtonFormField` | |
| Chọn 2–3 mục ngắn | Segmented button | Có dấu chọn; mọi ô một dòng ở 200%; nhiều hơn dùng Filter chip | D6, E3 |
| Lọc, khẩu phần, bữa (15 `ChoiceChip`) | Filter chip | Nhãn khoảng 20 ký tự trở xuống; gợi ý giờ dùng Action chip (riêng Đặt lịch dùng Filter chip để thấy giờ đang chọn, rà soát UX 04/12/2026); không hiện một thẻ lẻ | |
| Chọn một trong danh sách dài | Radio trong list item | Buổi tập, cách bảo vệ, bản Drive | |
| Bật tắt, đồng ý | Switch, Checkbox | Switch chỉ khi có hiệu lực ngay; biểu mẫu có Lưu dùng Checkbox | |
| Chọn giờ, ngày (9) | Time picker, full-screen date picker mở từ list item "nhãn … giá trị" | Một kiểu dòng; ngày có chế độ gõ | D4 |
| Hộp thoại (19 chỗ dựng) | Basic dialog | Tối đa hai nút chữ; xác nhận ở cuối, khóa tới khi chọn hoặc gõ đủ; tiêu đề nói rõ việc; gộp bản trùng; câu hỏi chọn một trong hai cách thì dùng bảng đáy | D13, D15 |
| Bảng đáy | Modal bottom sheet | Có tay kéo; cao theo nội dung, lúc mở tối đa nửa màn, kéo lên mở hết và có ✕; nút chính ghim đáy; cảnh báo lên đầu | |
| Thông báo nhanh | Snackbar | Một lần một thông báo, tối đa hai câu, một nút; có nút thì kèm ✕ và tự đóng sau 3 giây (chủ dự án chọn 04/12/2026; M3 khuyên ở lại), riêng khi bật trình đọc màn hình hoặc nút "Thử lại" lúc đọc lỗi thì ở lại tới khi bấm, đóng hoặc bị thay; không nút thì tự đóng sau 4 giây; không che nút nổi, thanh tab | |
| Đang tải (25) | Progress indicator | Chỉ hiện sau 200 ms; một kiểu vòng quay; bỏ khung xương | |
| Trống, lỗi | *Tự dựng:* `EmptyState`, `ErrorState` | Trống có nút hành động; lỗi có "Thử lại" | |
| Lưu ý, cảnh báo | *Tự dựng:* `NoticeCard` ba mức (thông tin, cảnh báo hổ phách, lỗi) | Một thành phần | D8 |
| Nhãn "ước tính", hạn dùng, "Sắp hết" | *Tự dựng:* `StatusTag` | `labelSmall` | |
| Chuông cảnh báo | Badge | Đã đúng | |
| Vòng năng lượng, thanh vi chất, thanh tỷ lệ, thanh kho | *Tự dựng* (biểu đồ) | Màu và chữ theo M3; luôn kèm chữ | E2, D14 |
| Dòng thời gian Lần uống hôm nay | *Tự dựng:* cột giờ, dấu trạng thái, đường nối (`VerticalDivider`) cạnh list item | M3 không có thành phần này; chủ dự án yêu cầu giữ (04/12/2026, đợt M3 từng thay bằng list nhóm theo giờ). Không dùng `IntrinsicHeight` (gây E5) | E5 |

### Cách làm

Làm cả bốn nhóm màn trong **một lần, một PR** (chủ dự án 03/12/2026: "làm full luôn"): nền (theme, biểu tượng, thành phần chung, E1–E6, D14), rồi Hôm nay, Ghi món, Sản phẩm; các màn ghi; nhóm Bổ sung; Tôi, sao lưu, thiết lập. PR kèm ảnh trước và sau.

- **Lỗi và biên:** chữ 200%, màn 360 dp, ẩn số calo, tên sản phẩm rất dài, danh sách rỗng, ngày của năm khác.

## Tiêu chí đạt

- [ ] Test theme: tiêu đề màn, tiêu đề nhóm, tên dòng, dòng phụ đúng thang chữ M3; theme thành phần không ghi đè hình dạng, kích thước, kiểu chữ.
- [ ] Test tương phản: mọi cặp màu trong bảng thiết kế đạt 4,5:1 (chữ) hoặc 3:1 (đồ họa), sáng và tối.
- [ ] Test kiến trúc cấm: `SurfaceCard`, `DropdownButtonFormField`, `ChoiceChip`, `showDatePicker`, `LoadingSkeletonBox`, nút Filled trong hộp thoại, `fontSize` trong màn; `EdgeInsets` và `SizedBox` viết số có danh sách **chỉ được giảm**.
- [ ] Không còn `LucideIcons` và phụ thuộc `lucide_icons_flutter` trong `app/` và `packages/design_system`; APK prod arm64 trong ngân sách của `release.yml`.
- [ ] Ở 360 × 800 dp, chữ 100%, 130% và 200%, sáng và tối: không màn nào tràn, không bẻ từ giữa chừng (gồm "Carb", "Sáng"), vùng chạm đạt 48 dp. Chữ 100%: không tiêu đề màn nào bị cắt. Chữ 200%: mọi nhãn nút, thẻ chọn, ô thanh chia ô, mục thanh điều hướng nằm một dòng.
- [ ] Mỗi màn tối đa một nút Filled; không màn nào có hai nút "Lưu".
- [ ] Chỗ bấm được trong thân màn, bảng đáy, thẻ không trông như chữ thường (chủ dự án duyệt 05/12/2026, quy tắc ở thiết kế "Nhận ra chỗ bấm được"): nút viền, nút chữ có biểu tượng, dòng xóa màu lỗi có biểu tượng, mũi tên ở dòng mở màn, ⊕ ở dòng ghi ngay, ▾ ở ngày trên thanh ngày; đường dẫn chỉ đọc không dùng màu chính. Mỗi chỗ có test.
- [ ] Thông báo sau khi ghi bổ sung: mỗi chất vượt tối đa một dòng, chỉ chất lần uống góp vào (E6).
- [ ] Biểu mẫu toàn màn hình: đóng khi đã sửa thì hỏi "Bỏ thay đổi?"; lưu thiếu dữ liệu thì báo lỗi dưới ô, không mất dữ liệu đã nhập; lưu hỏng thì hộp thoại.
- [ ] Xóa mục nhật ký: mất ngay khỏi mọi màn, kho và lần theo lịch trả lại ngay; "Hoàn tác" chép lại đúng như cũ (test `journal_db` cho từng loại). Khôi phục dữ liệu thì không còn thông báo Hoàn tác cũ.
- [ ] Thông báo nhỏ có nút tự đóng sau 3 giây, đóng sớm được bằng ✕; khi bật trình đọc màn hình, và nút "Thử lại" lúc đọc lỗi, thì ở lại tới khi bấm, đóng hoặc bị thay; mỗi thông báo một nút, tối đa hai câu.
- [ ] Chuyển màn: trang bị phủ, kể cả màn chính, lùi và mờ đi theo chuyển màn Material; không trang nào mở kiểu `fullscreenDialog`; từ màn đang tải vào màn chính không hiệu ứng.
- [ ] Ảnh mẫu (golden) của bảng thành phần chung, sáng và tối, chạy trên CI.
- [ ] Số lần chạm của các luồng ghi không tăng; test hiện có vẫn qua (sửa test chỉ ở chỗ đổi theo thiết kế).

## Ngoài phạm vi

- Material 3 Expressive (Flutter chưa hỗ trợ).
- Đổi cấu trúc tab, luồng thao tác; đổi lời chữ ngoài bảng "Nội dung chữ" của thiết kế; tính năng mới.
- Dịch tên món, khẩu phần tiếng Anh ("Soup, pho, no meat", "NLEA serving", "RACC") và đổi cách hiện "MET": sửa ở bước dựng thư viện, đặc tả riêng.
- iOS, máy tính bảng, hình minh họa.

## Quyết định (chủ dự án, 03/12/2026)

| # | Câu hỏi | Chọn |
|---|---|---|
| Q1 | Màu nền B hay C | **B**: nền sinh từ teal |
| Q2 | Biểu tượng | **Material Symbols** |
| Q3 | Nút "Lưu" của biểu mẫu | **Hộp thoại toàn màn hình**: ✕ và "Lưu" trên thanh |
| Q4 | Dữ liệu thư viện tiếng Anh | Đặc tả riêng sau đợt này |
| Q5 | Kiểu danh sách | **2**: trải hết bề ngang |
