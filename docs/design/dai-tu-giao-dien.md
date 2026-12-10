# Thiết kế UX: Đại tu giao diện, mật độ cao (bỏ khuôn Material 3)

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: không có đặc tả tính năng. Chỉ đổi hình thức: không đổi tính năng, số liệu, chữ hay luồng. Phần kỹ thuật và thứ tự làm nằm ở cuối tệp.

Nguồn ý tưởng: tài liệu đại tu giao diện chủ dự án đưa ngày 10/12/2026, chỉnh theo các quyết định bên dưới. Không chép mã mẫu của tài liệu, vì mã đó dùng `package:flutter/material.dart` và bỏ vùng chạm.

## Quyết định của chủ dự án (10/12/2026)

1. **Không theo Material 3 nữa.** App cần hiện nhiều thông tin, nên dùng mật độ cao.
2. **Vùng chạm 32–36 dp** theo tài liệu, không còn tối thiểu 48 dp. Mức này vẫn trên mức tối thiểu 24 dp của WCAG 2.2 AA (tiêu chí 2.5.8).
3. **Bộ icon Phosphor, kiểu hai tông** (duotone). Giấy phép MIT, không cần ghi công.
4. **Bảng màu của tài liệu.** Ở chế độ sáng, chỗ nào màu dùng cho chữ thì lấy tông đậm hơn để đạt tương phản 4,5:1.
5. **Vi chất dưới mức khuyến nghị giữ màu trung tính.** Hổ phách chỉ dùng cho "sắp hết" kho; đỏ dùng cho vượt giới hạn an toàn và hết hạn.

Các quyết định này thay những quyết định cũ sau:
- [README thiết kế](README.md): "Material 3 qua `package:material_ui`, màu gốc teal" và "vùng chạm tối thiểu 48 dp".
- [ui-dong-bo](ui-dong-bo.md) (03/12/2026):
  - danh sách toàn chiều rộng, không bọc thẻ;
  - chữ chỉ đậm 400 và 500;
  - nút chọn có dấu ✓.
- Mốc M3 của [rà M3 06/12](audit-m3-2026-12-06.md) và [rà mật độ 09/12](audit-density-2026-12-09.md); việc bỏ bản đại tu ngày 09/12/2026.

## Nguyên tắc

1. **Phân lớp bằng sắc nền thay cho đổ bóng.** Nền màn tối hơn (chế độ tối) hoặc xám hơn (chế độ sáng) nền thẻ; thẻ có viền 1 px mờ; không đổ bóng dày.
2. **Mật độ cao trên lưới 4/8 dp.** Bỏ phần đệm ẩn quanh chip, nút chọn; dòng danh sách gọn.
3. **Mỗi trụ cột một màu**, dùng cho icon, thanh tiến độ, biểu đồ: thực phẩm và vi chất (mint, màu thương hiệu), bổ sung (xanh dương), nước (xanh da trời), năng lượng (cam), tập luyện (hồng).
4. **Bo góc đồng tâm:** góc ngoài bằng góc trong cộng đệm (vd. thẻ bo 20, đệm 10 thì phần tử con bo 10).

## Màu

### Bề mặt

| Vai | Tối | Sáng | Dùng cho |
|---|---|---|---|
| Nền màn | #0B0E0D | #F4F6F5 | nền chính |
| Nền thẻ | #151B19 | #FFFFFF | thẻ nhóm, thẻ vi chất |
| Nền nổi | #1E2623 | #FFFFFF | thanh tab nổi, bảng đáy, nút chọn viên thuốc |
| Phần đang chọn | #24312C | #E6F4EE | nền phần đang chọn của nút chọn, mục tab |
| Viền mờ | trắng 7% | đen 6% | viền 1 px, vạch chia |
| Chữ chính | #F2F5F3 | #111815 | tiêu đề, tên chất, số chính |
| Chữ phụ | #8E9B95 | #64726C | nhãn phụ, mức ("/420 mg"), mô tả; cả chất dưới mức khuyến nghị |
| Tiêu đề nhóm | #8FA89E | #52665E | Lịch, Kho, Quản lý, Sao lưu… |

### Trụ cột và trạng thái

| Vai | Tối | Sáng (icon, thanh, nền) | Sáng (chữ) | Dùng cho |
|---|---|---|---|---|
| Thương hiệu, thực phẩm | #34D399 | #059669 | #047857 | nút chính, phần thực phẩm của thanh vi chất |
| Bổ sung | #60A5FA | #2563EB | #2563EB | phần bổ sung của thanh vi chất |
| Nước | #38BDF8 | #0284C7 | #0369A1 | thẻ, biểu đồ, icon nước |
| Năng lượng | #FB923C | #EA580C | #C2410C | thẻ Năng lượng, đạm béo carb |
| Tập luyện | #FB7185 | #E11D48 | #BE123C | buổi tập, tiêu hao |
| Sắp hết | #FBBF24 | #D97706 | #B45309 | kho sắp hết |
| Vượt giới hạn, hết hạn | #F87171 | #DC2626 | #B91C1C | vượt giới hạn an toàn, quá hạn dùng |

Tông chữ ở chế độ sáng đạt từ 4,6:1 trở lên trên cả nền thẻ (#FFFFFF) lẫn nền màn (#F4F6F5). Chế độ tối dùng một màu cho cả hình và chữ, đạt từ 6,3:1 trên nền thẻ.

## Chữ

Phông Be Vietnam Pro (đã có). Mọi số đo dùng số thẳng hàng (đã có).

| Vai | Cỡ | Đậm | Màu |
|---|---|---|---|
| Tiêu đề màn | 22 sp | 700 | chữ chính |
| Tiêu đề nhóm | 13 sp | 600 | tiêu đề nhóm |
| Tên dòng, tên chất | 15 sp | 500 | chữ chính |
| Chữ phụ, mô tả | 13 sp | 400 | chữ phụ |
| Số nổi bật | 28 sp | 700 | chữ chính |

## Khoảng cách và cỡ

| Thành phần | Giá trị |
|---|---|
| Lề màn | 16 dp (giữ) |
| Giữa các nhóm | 16 dp |
| Tiêu đề nhóm đến thẻ | 8 dp |
| Bo góc thẻ nhóm | 20 dp |
| Đệm trong thẻ, trong dòng | dọc 10 dp, ngang 14 dp |
| Giữa các dòng vi chất | 10–12 dp |
| Tên chất đến thanh | 6 dp; thanh cao 8 dp, bo tròn hai đầu |
| Chip, nút chọn | cao 32–36 dp |
| Thanh tab nổi | cao 60 dp, cách đáy 12 dp, bo tròn hết |
| Đáy danh sách | chừa thanh tab và nút tròn (giữ cách tính hiện nay) |

## Thành phần

1. **Thẻ nhóm.**
   - Nền thẻ, bo 20 dp, viền 1 px mờ; vạch chia 1 px giữa các dòng, lùi 60 dp.
   - Dùng cho: tab Tôi, Chi tiết sản phẩm (Lịch, Kho, Quản lý), Nhắc giờ, Hiển thị, Sao lưu.
2. **Ô biểu tượng.**
   - Ô 36×36 dp, bo 10 dp, nền cùng màu icon ở độ mờ 12–15%; icon Phosphor hai tông 20 dp.
   - Danh sách cài đặt và chi tiết không còn icon trần màu xám.
3. **Nút chọn viên thuốc** (thay nút chọn đoạn hiện nay):
   - khung nền thẻ, bo tròn hết, đệm 3–4 dp, cao 36 dp;
   - phần đang chọn là khối nền "phần đang chọn", chữ đậm 600;
   - không ✓, không viền ngoài;
   - trình đọc màn hình vẫn đọc phần đang chọn là "đã chọn".
4. **Thẻ lọc viên thuốc** (thay thẻ lọc hiện nay):
   - cao 32 dp, bo tròn hết, không ✓;
   - đang chọn: nền màu thương hiệu 18%, chữ màu thương hiệu (tông chữ);
   - thường: nền thẻ, chữ phụ, viền mờ.
5. **Dòng vi chất.**
   - Thanh hai đoạn thực phẩm (mint) và bổ sung (xanh dương) trên rãnh trắng 8% (tối) hoặc đen 6% (sáng).
   - Số bên phải: phần đã đạt ("140") đậm, sáng; phần mức ("/420 mg · 33%") mờ 55%.
   - Chất vượt giới hạn vẫn đánh dấu màu nguy hiểm và chữ như hiện nay.
6. **Bảng đáy:** giữ bảng hiện có (đã có tay kéo, cao theo nội dung), bo góc trên 28 dp.
7. **Rung nhẹ:** giữ như hiện nay (đổi tab, ghi lần uống, ghi món); thêm khi đổi bộ lọc.

## Màn hình

### Hôm nay

- Nút chọn "Hôm nay · 7 ngày" cùng hàng tiêu đề "Vi chất" đã làm ở PR #205; đổi sang kiểu viên thuốc.
- Thẻ lọc kiểu viên thuốc, một hàng cuộn ngang (đã cuộn ngang).
- Dòng vi chất cách nhau 10–12 dp, số nhấn phần đã đạt.
- Thẻ Nước, Năng lượng, Lần uống tới: nền thẻ, viền mờ, bo 20 dp; icon trong ô biểu tượng theo màu trụ cột.

### Chi tiết sản phẩm

```
┌──────────────────────────────────────┐
│ ← Vitamin C 500                    ⋮ │
├──────────────────────────────────────┤
│ Lịch                                 │  ← tiêu đề nhóm 13 sp, đậm 600
│ ╭──────────────────────────────────╮ │
│ │ [▣] 12:00 · 1 viên mỗi ngày    › │ │  ← [▣] ô biểu tượng xanh dương
│ │ ──────────────────────────────── │ │
│ │ [▣] Thêm giờ uống              › │ │
│ ╰──────────────────────────────────╯ │
│ Kho                                  │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Còn 3 viên · HSD 06/2028   › │ │  ← ô biểu tượng hổ phách
│ ╰──────────────────────────────────╯ │
│ Quản lý                              │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Sửa thông tin              › │ │  ← ô biểu tượng trung tính
│ │ [▣] Lưu trữ sản phẩm             │ │
│ ╰──────────────────────────────────╯ │
│░░░░░░░░ dải mờ từ nền lên ░░░░░░░░░░░│
│ [          Ghi lần uống           ]  │
└──────────────────────────────────────┘
```

- Nội dung chừa đáy cho nút "Ghi lần uống". Dải mờ từ màu nền lên trong suốt, nên dòng cuối không dính sát nút.

### Tôi

```
Tôi                                      ← tiêu đề màn 22 sp, đậm 700
Hồ sơ và lịch sinh hoạt
╭────────────────────────────────────╮
│ [▣] Hồ sơ                        › │
│     Nam · 35 tuổi · 170 cm · 65 kg │
│ ────────────────────────────────── │
│ [▣] Giờ trong ngày               › │
╰────────────────────────────────────╯
Nhắc giờ và hiển thị
╭────────────────────────────────────╮
│ [▣] Nhắc giờ                     › │
│ [▣] Hiển thị                     › │
│ [▣] Giao diện   ( ◐ | ☀ | ☾ )      │  ← nút chọn viên thuốc cao 36 dp
╰────────────────────────────────────╯
Sao lưu
╭────────────────────────────────────╮
│ [▣] Sao lưu và khôi phục         › │
╰────────────────────────────────────╯
```

### Bổ sung, Nhật ký và các màn khác

Dùng màu, chữ, khoảng cách và thành phần ở trên; không đổi bố cục, trừ việc bọc nhóm dòng vào thẻ nhóm.

## Icon chính (Phosphor, hai tông)

Đây là ánh xạ dự kiến; tên chốt lúc làm. Các icon còn lại thay bằng icon Phosphor tương đương.

| Chỗ | Hiện nay (Material Symbols) | Phosphor |
|---|---|---|
| Tab Hôm nay | `today` | `CalendarDots` |
| Tab Bổ sung, viên uống | `pill` | `Pill` |
| Tab Tôi, Hồ sơ | `person` | `User` |
| Nước | `water_drop` | `Drop` |
| Món ăn | `restaurant` | `ForkKnife` |
| Buổi tập | `fitness_center` | `Barbell` |
| Kho | `package_2` | `Package` |
| Nhắc giờ, chuông | `notifications` | `Bell` |
| Giờ, lịch | `schedule`, `calendar_clock` | `Clock`, `CalendarCheck` |
| Sao lưu | `backup` | `CloudArrowUp` |
| Quyền riêng tư | `lock` | `Lock` |
| Nguồn số liệu | `menu_book` | `BookOpen` |
| Hiển thị | `visibility` | `Eye` |
| Giao diện | `contrast` | `CircleHalf` |
| Cảnh báo | `warning` | `Warning` |
| ‹ › » | `chevron_left`, `chevron_right`, `keyboard_double_arrow_right` | `CaretLeft`, `CaretRight`, `CaretDoubleRight` |

## Trạng thái

Nội dung các trạng thái không đổi. Khung "Cảnh báo hôm nay" và dấu vượt giới hạn dùng màu vượt giới hạn, vẫn nổi bật nhất màn; nền thẻ mới không làm cảnh báo nhạt đi.

## Nội dung chữ

Không có chữ mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`, sửa theo quyết định trên)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không đổi chữ; chất dưới mức không tô màu cảnh báo.
- [x] Ẩn số calo được tôn trọng: không đổi.
- [x] Tối đa 3 lần chạm cho thao tác chính: không đổi.
- [x] Cỡ chữ 200%, vùng chạm, tương phản:
  - vẫn kiểm chữ 200% ở 360 dp;
  - vùng chạm tối thiểu 32 dp (quyết định 2);
  - tương phản AA nhờ tông chữ đậm ở chế độ sáng (quyết định 4).
- [x] Không chỉ dùng màu:
  - nút chọn và thẻ lọc không có ✓, nên phần đang chọn khác cả nền lẫn độ đậm chữ;
  - trình đọc màn hình đọc "đã chọn".
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.

## Kỹ thuật và thứ tự làm

Làm sau khi PR #205, #206 gộp. Mỗi PR có test đi kèm và cài bản dev lên máy ảo để chủ dự án xem.

1. **PR 1, nền móng:**
   - `design_system`:
     - token màu (bề mặt, trụ cột, trạng thái, tông chữ chế độ sáng), thang chữ, khoảng cách, bo góc;
     - `ThemeData` mật độ cao: `materialTapTargetSize` thu gọn, mật độ dọc âm, kiểu thẻ, vạch chia, dòng danh sách, chip, nút chọn.
   - App: bảng màu mới thay hạt màu teal; `WholeWellColors` (trong khoảng, cảnh báo, nguồn bổ sung…) trỏ sang token mới.
   - Test: phần kiểm trợ năng đổi ngưỡng vùng chạm từ 48 dp xuống 32 dp; sửa các test đo cỡ.
   - Tài liệu: README thiết kế và AGENTS bỏ "Material 3 làm chuẩn"; các thiết kế cũ bị thay ghi chú trỏ về tệp này.
2. **PR 2, icon:**
   - Thêm một gói Phosphor (giấy phép MIT, chạy được với Flutter 3.50, chọn lúc làm).
   - Thay icon theo bảng ánh xạ.
   - Thêm thành phần ô biểu tượng.
   - Kiểm cỡ APK không vượt ngân sách của `release.yml`.
3. **PR 3, thành phần:** thẻ nhóm, nút chọn viên thuốc, thẻ lọc viên thuốc, dòng vi chất (số nhấn phần đã đạt).
4. **PR 4, màn hình:** Tôi, Chi tiết sản phẩm, Nhắc giờ, Hiển thị, Sao lưu, Bổ sung, Hôm nay. Sinh lại ảnh golden.

## Rủi ro

- **Vùng chạm nhỏ hơn (32–36 dp)** khó chạm hơn với ngón tay to. Giữ khoảng cách ít nhất 8 dp giữa hai chỗ chạm cạnh nhau.
- **Đổi toàn bộ hình thức:** nhiều test đo cỡ, vị trí phải sửa; ảnh golden phải sinh lại.
- **Thêm thư viện icon:** thêm phụ thuộc và tăng cỡ APK (biểu tượng được lược bớt khi build).

## Ngoài phạm vi

- Icon nhiều màu (Fluent), thẻ lớn ở màn tổng quan (app không có màn này).
- Đổi phông chữ.
- Đổi chữ, số, luồng thao tác.
