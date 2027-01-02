# Thiết kế UX: Đại tu giao diện, mật độ cao (bỏ khuôn Material 3)

Trạng thái: Đã duyệt (10/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Đặc tả: không có đặc tả tính năng. Chỉ đổi hình thức, không đổi tính năng, số liệu, chữ, luồng hay số lần chạm. Phần kỹ thuật và thứ tự làm nằm ở cuối tệp.

Nguồn ý tưởng: tài liệu đại tu giao diện chủ dự án đưa ngày 10/12/2026, chỉnh theo các quyết định bên dưới. Tài liệu đó chỉ tả ba màn (Hôm nay, Chi tiết sản phẩm, Tôi). Tệp này mở ra **mọi màn** và chốt số đo cho từng thành phần. Không chép mã mẫu của tài liệu, vì mã đó dùng `package:flutter/material.dart` và bỏ vùng chạm.

## Quyết định của chủ dự án (10/12/2026)

1. **Không theo Material 3 nữa.** App cần hiện nhiều thông tin, nên dùng mật độ cao.
2. **Vùng chạm 32–36 dp** theo tài liệu, không còn tối thiểu 48 dp. Mức này vẫn trên mức tối thiểu 24 dp của WCAG 2.2 AA (tiêu chí 2.5.8).
3. **Bộ icon Phosphor, kiểu hai tông** (duotone). Giấy phép MIT; Flutter tự gom thông báo giấy phép của gói vào bản build.
4. **Bảng màu của tài liệu.** Ở chế độ sáng, chữ và biểu tượng dùng tông đậm hơn để đạt tương phản.
5. **Vi chất dưới mức khuyến nghị giữ màu trung tính** (không tô hổ phách hay đỏ).
6. **Một bộ thành phần dùng chung cho mọi màn.** Chủ dự án yêu cầu: "tái sử dụng widget nếu nhiều màn dùng; margin, padding, item, sub item, header… phải chuẩn".
   - Màn chỉ ghép các thành phần ở mục "Thành phần dùng chung".
   - Lề, đệm, cỡ chữ, màu, bo góc lấy từ token; màn không tự đặt số.

**Các quyết định này thay:**
- [README thiết kế](README.md): "Material 3 qua `package:material_ui`, màu gốc teal" và "vùng chạm tối thiểu 48 dp".
- [ui-dong-bo](ui-dong-bo.md) (03/12/2026):
  - toàn bộ mục "Chuẩn chung": chữ, màu, khoảng cách và hình dạng, bảng thành phần, biểu tượng (C11), vùng chạm 48 dp;
  - danh sách toàn chiều rộng, không bọc thẻ;
  - chữ chỉ đậm 400 và 500;
  - nút chọn có dấu ✓.
- [floating-nav](floating-nav.md): thanh tab cao 64 dp, nay 60 dp.
- Mốc M3 của [rà M3 06/12](audit-m3-2026-12-06.md) và [rà mật độ 09/12](audit-density-2026-12-09.md); việc bỏ bản đại tu ngày 09/12/2026.

**Giữ nguyên:**
- Của ui-dong-bo:
  - khung K1–K8 (hành vi);
  - các thay đổi C1–C10 và C12, mục "Nhận ra chỗ bấm được";
  - bảng hộp thoại, bảng trạng thái, nội dung chữ.
- Bố cục của các thiết kế sau đó (floating-nav, today-compact, nutrient-groups, next-dose-card, timetables, PR #205, PR #206). Chỉ đổi hình thức.

## Phạm vi

- **Mọi màn, bảng đáy, hộp thoại, thông báo nhỏ** của app. Từng màn ghi ở bảng "Áp vào từng màn".
- Đổi: token (màu, chữ, khoảng cách, cỡ, bo góc), thành phần, biểu tượng; bọc nhóm dòng vào thẻ.
- Không đổi: luồng, chữ, số liệu, số lần chạm, thứ tự nội dung trên màn.

## Nguyên tắc

1. **Phân lớp bằng sắc nền thay cho đổ bóng.** Nền màn tối hơn (chế độ tối) hoặc xám hơn (chế độ sáng) nền thẻ; thẻ có viền 1 px mờ; không đổ bóng.
2. **Mật độ cao trên lưới 4 dp.** Bỏ phần đệm ẩn quanh chip, nút chọn, nút; dòng danh sách gọn.
3. **Mỗi trụ cột một màu**, dùng cho ô biểu tượng, thanh tiến độ, biểu đồ:
   - thực phẩm và vi chất: mint (màu thương hiệu);
   - bổ sung: xanh dương;
   - nước: xanh da trời;
   - năng lượng: cam;
   - tập luyện: hồng.
4. **Bo góc đồng tâm.** Góc ngoài bằng góc trong cộng đệm: thẻ bo 20, đệm 12, nên phần tử trong thẻ bo 8.
5. **Một chỗ định nghĩa.**
   - Mỗi kiểu (dòng, dòng phụ, dòng con, thẻ, tiêu đề nhóm, nút…) là một widget dùng chung.
   - Mỗi số đo là một token.
   - Hai màn có cùng kiểu thì giống nhau tới từng dp.

## Token

### Màu bề mặt

| Vai | Tối | Sáng | Dùng cho |
|---|---|---|---|
| Nền màn | #0B0E0D | #F4F6F5 | nền chính |
| Nền thẻ | #151B19 | #FFFFFF | thẻ nhóm, thẻ nội dung, ô nhập |
| Nền nổi | #1E2623 | #FFFFFF | thanh tab nổi, bảng đáy, hộp thoại, menu |
| Nền chọn | #1F4236 | #E0F1EA | mục tab đang chọn, ô đang chọn của nút chọn, thẻ lọc đang chọn, nút phụ |
| Rãnh | trắng 8% | đen 6% | khung nút chọn, rãnh thanh tiến độ, nhãn trung tính, ô biểu tượng trung tính |
| Viền mờ | trắng 7% | đen 6% | viền thẻ, vạch chia |
| Viền ô nhập | #8E9B95 | #5E6B66 | viền ô nhập, nút viền, công tắc tắt (đạt 3:1) |
| Chữ chính | #F2F5F3 | #111815 | tên, tiêu đề, số |
| Chữ phụ | #96A39D | #52605B | dòng phụ, mức ("/420 mg"), mô tả, chú thích; cả chất dưới mức khuyến nghị |
| Tiêu đề nhóm | #8FA89E | #52665E | Lịch, Kho, Quản lý, Sao lưu… |
| Nền thông báo nhỏ | #F2F5F3 | #1E2623 | thông báo nhỏ (chữ ngược màu nền) |

Bản nháp trước dùng #24312C (tối) và #E6F4EE (sáng) cho nền chọn. Màu tối đó gần như trùng nền nổi (1,1:1), nên thanh tab không thấy mục đang chọn; đã thay bằng #1F4236 (1,4:1 so với nền nổi).

### Màu trụ cột và trạng thái

| Vai | Tối | Sáng (thanh, biểu đồ, nền nhạt) | Sáng (chữ, biểu tượng) | Dùng cho |
|---|---|---|---|---|
| Thương hiệu, thực phẩm | #34D399 | #059669 | #047857 | nút chính, phần thực phẩm của thanh vi chất, cài đặt chung |
| Bổ sung | #60A5FA | #2563EB | #2563EB | sản phẩm, lịch, lần uống, kho, nhắc giờ trong màn lịch; phần bổ sung của thanh vi chất |
| Nước | #38BDF8 | #0284C7 | #0369A1 | thẻ, biểu đồ, biểu tượng nước |
| Năng lượng | #FB923C | #EA580C | #C2410C | thẻ Năng lượng, calo |
| Tập luyện | #FB7185 | #E11D48 | #BE123C | buổi tập, tiêu hao |
| Chú ý (hổ phách) | #FBBF24 | #D97706 | #B45309 | kho sắp hết, đã hết; nhắc sao lưu |
| Nguy hiểm (đỏ) | #F87171 | #DC2626 | #B91C1C | vượt giới hạn an toàn, hết hạn, lỗi, xóa |

- **Nút chính:**
  - chế độ sáng: nền #047857, chữ trắng (5,5:1);
  - chế độ tối: nền #34D399, chữ #0B0E0D (10:1).
- **Nền nhạt theo màu:**
  - ô biểu tượng: 10% (sáng), 14% (tối);
  - thẻ lưu ý và nhãn trạng thái: 8% (sáng), 14% (tối).
- **Tương phản**, tính ngày 10/12/2026:
  - chữ từ 4,5:1 trở lên; thấp nhất 4,6:1 (nhãn hổ phách, chữ thương hiệu trên nền chọn);
  - viền ô nhập và biểu tượng trong ô từ 3:1 trở lên.
- Chế độ tối dùng một màu cho cả hình và chữ.

### Chữ

Phông Be Vietnam Pro (đã có đủ bốn độ đậm 400, 500, 600, 700). Mọi số đo dùng chữ số đều bề rộng (đã có). Màn không đặt cỡ chữ, độ đậm hay màu chữ: chọn vai trong bảng, hoặc dùng thành phần đã gắn sẵn vai.

| Vai | Cỡ / dòng | Đậm | Màu | Vai trong theme |
|---|---|---|---|---|
| Số nổi bật | 28 / 34 | 700 | chữ chính | `displaySmall` |
| Tiêu đề trang tab | 22 / 28 | 700 | chữ chính | `headlineSmall` |
| Tên trong thân (món, sản phẩm, chất) | 20 / 26 | 700 | chữ chính | `titleLarge` |
| Tiêu đề thanh trang con, bảng đáy, hộp thoại; mục văn bản dài | 17 / 24 | 600 | chữ chính | `titleMedium` |
| Tiêu đề thẻ; số trong dòng | 15 / 22 | 600 | chữ chính | `titleSmall` |
| Tên dòng | 15 / 22 | 500 | chữ chính | gắn trong thành phần dòng |
| Đoạn văn, chữ trong ô nhập | 15 / 22 | 400 | chữ chính | `bodyLarge` |
| Nút | 14 / 20 | 600 | theo nút | `labelLarge` |
| Dòng phụ, mô tả, mức | 13 / 18 | 400 | chữ phụ | `bodyMedium` |
| Tiêu đề nhóm | 13 / 18 | 600 | tiêu đề nhóm | `labelMedium` |
| Chú thích, nguồn, chữ giúp, lỗi | 12 / 16 | 400 | chữ phụ (lỗi: đỏ) | `bodySmall` |
| Nhãn trạng thái, nhãn tab, chữ trục biểu đồ | 11 / 14 | 600 | theo nhãn | `labelSmall` |

Dòng cao hơn chữ chừng 1,4 lần vì dấu tiếng Việt chồng nhau (Ẩ, ỗ) cần chỗ.

### Khoảng cách (lưới 4 dp)

| Token | dp | Dùng cho |
|---|---|---|
| `xs` | 4 | chữ giúp dưới ô; tên chất đến thanh; biểu tượng đến chữ trong nút; đệm khung nút chọn |
| `sm` | 8 | đệm dọc của dòng; tiêu đề nhóm đến thẻ; giữa hai thẻ lọc, hai nút cạnh nhau; giữa các thẻ sản phẩm; khối đầu trang đến thanh trên |
| `md` | 12 | đệm trong thẻ; đệm ngang của dòng; ô biểu tượng đến chữ; giữa hai thẻ; giữa hai dòng vi chất; giữa hai ô nhập |
| `lg` | 16 | lề màn; trên tiêu đề nhóm; đệm ngang bảng đáy và danh sách không bọc thẻ |
| `xl` | 24 | đệm hộp thoại; trên mục văn bản dài; dải mờ trên nút ghim đáy |

- Đáy danh sách chừa thanh tab và nút tròn (giữ cách tính hiện nay); màn có nút ghim đáy chừa cao nút + 24 + 12.
- Khối đầu trang cách thanh trên 8; tiêu đề nhóm đầu trang cũng chỉ cách 8.
- Ngoài lưới chỉ có hai chỗ, đều trong cụm chữ: tên đến dòng phụ 0 (khoảng dòng đã đủ); dòng vi chất đệm dọc 6 để hai dòng cách nhau 12.

### Cỡ

| Thành phần | Cỡ |
|---|---|
| Vùng chạm | tối thiểu 32 dp; nút biểu tượng đứng riêng 36 |
| Ô biểu tượng | 32, biểu tượng 18; bản lớn (trạng thái trống, lỗi) 48, biểu tượng 24 |
| Biểu tượng trần | 20 trong thân; 22 ở thanh trên và thanh tab |
| Mũi tên cuối dòng | 16, chữ phụ |
| Nút | cao 40; nút nhỏ trong dòng, trong thẻ 32 |
| Thẻ lọc | cao 32 |
| Nút chọn | cao 36 (ô trong cao 28) |
| Ô nhập, ô tìm | cao 44 |
| Nhãn trạng thái | cao 20; mốc giờ cao 24 |
| Thanh tiến độ | 8 ở dòng vi chất và Chi tiết chất; 6 ở thẻ kho, thanh tỷ lệ đạm béo carb; 4 ở thanh bước và tiến trình quét |
| Thanh trên | 56 ở trang tab; 52 ở trang con, biểu mẫu |
| Thanh tab nổi | cao 60, lề 16, cách vùng cử chỉ 12 |
| Tay kéo bảng đáy | 32 × 4 |
| Công tắc | 52 × 32 (cỡ của Flutter) |
| Ô chọn, nút radio | 18 |

### Bo góc

| Bo | Dùng cho |
|---|---|
| 20 | thẻ nhóm, thẻ nội dung, thẻ lưu ý |
| 8 | phần tử trong thẻ: ô biểu tượng, khung máy quét, ảnh |
| 12 | ô nhập, thông báo nhỏ, menu; ô biểu tượng lớn |
| 28 | bảng đáy (góc trên), hộp thoại |
| tròn hết | nút, thẻ lọc, nút chọn, nhãn trạng thái, ô tìm, thanh tab, thanh tiến độ |

## Thành phần dùng chung

Mỗi thành phần là **một** widget:
- phần không mang màu, chữ của app ở `packages/design_system`;
- phần mang màu, chữ của app ở `app/lib/ui/core/`.

Màn trong `app/lib/ui/<tính năng>/` chỉ ghép các widget này. Cột "Thay cho" là thứ đang dùng rải rác sẽ đổi sang widget đó; tên widget chốt lúc làm.

### Nhóm, dòng, dòng phụ, dòng con

```
   Hồ sơ và lịch sinh hoạt              ← tiêu đề nhóm: lùi 12, cách thẻ 8
 ╭──────────────────────────────────╮   ← thẻ nhóm: lề 16, bo 20, viền mờ
 │ [▣] Hồ sơ                      › │   ← dòng hai hàng: cao 56
 │     Nam · 35 tuổi · 170 cm       │   ← dòng phụ: 13 sp, chữ phụ
 │     ──────────────────────────── │   ← vạch chia: từ đầu chữ tới mép thẻ
 │ [▣] Giờ trong ngày             › │   ← dòng một hàng: cao 48
 │     ──────────────────────────── │
 │ [▣] Thành phần (2)             ⌄ │   ← dòng gập mở
 │     Magie               250 mg   │   ← dòng con: thẳng đầu chữ, cao 34
 │     Kẽm                  15 mg   │
 ╰──────────────────────────────────╯
                                        ↕ 16 tới tiêu đề nhóm sau

 │◄12►[▣ 32]◄12►Tên dòng ……◄8►›◄12►│    số đo ngang trong một dòng
```

| Widget | Thay cho | Quy cách |
|---|---|---|
| Tiêu đề nhóm (`SectionHeader`) | `SectionHeader` hiện có | 13/18, đậm 600, màu tiêu đề nhóm. Trên 16, dưới 8. **Nằm trên thẻ: lùi 12** vào trong (thẳng ô biểu tượng, chữ trong thẻ); nằm trên nội dung không bọc thẻ (hàng thẻ lọc, đoạn chữ): thẳng lề 16. Có phần đuôi (vd. nút chọn "Hôm nay · 7 ngày"): cùng hàng, thiếu chỗ thì xuống dưới (như PR #205) |
| Thẻ nhóm (`GroupCard`) | `ListTile` trải ngang dưới tiêu đề nhóm | nền thẻ, bo 20, viền mờ; không đệm, các dòng tự đệm; tự kẻ vạch chia giữa các dòng |
| Dòng (`ListRow`) | `ListTile`, `ValueTile`, `EntryTile`, `SwitchListTile`, `CheckboxListTile`, `RadioListTile` | Đệm dọc 8, ngang 12. **Đầu dòng** (một trong): ô biểu tượng 32; ô chọn hoặc nút radio đặt trong cột 32 (chữ thẳng các dòng có ô biểu tượng); không có gì. **Tên**: 15/22, đậm 500. **Dòng phụ**: 13/18, chữ phụ, tối đa 2 hàng (chỗ thiết kế cho phép thì nhiều hơn, vd. Nguồn số liệu). **Đuôi** (một trong): mũi tên ›; giá trị 15/22 số đều (giá trị phụ 13/18 chữ phụ); bút ✎ (sửa giá trị tại chỗ); công tắc; nút nhỏ 32. Chữ cách đuôi 12. Chữ 200% hoặc chật: giá trị xuống dưới tên (như `ValueTile` hiện nay) |
| Dòng gập mở (`ExpandRow`) | `ExpansionTile` | Như dòng, mũi tên lên xuống ở đuôi; dòng con không vạch chia. **Đang mở: dòng tên có nền chọn** (dòng con không tô), để cuộn ngược lên vẫn nhận ra chỗ chạm để gập (chủ dự án yêu cầu 11/12/2026). Dùng ở "Các chất khác" (Hôm nay), "Thành phần mỗi khẩu phần" (Chi tiết sản phẩm), Xác nhận thành phần |
| Dòng con (`ListRow.sub`) | dòng thụt trong nhóm gập mở, nguồn của một chất, thành phần trong Sản phẩm | Không đầu dòng; thẳng đầu chữ của dòng cha (56 từ mép thẻ khi cha có ô biểu tượng; 28 khi không); tên 13/18 đậm 500; giá trị 13/18 số đều; đệm dọc 8 |
| Vạch chia | `Divider` | 1 px viền mờ; từ đầu chữ (56, hoặc 12 khi dòng không có đầu dòng) tới mép phải thẻ; không có trên dòng đầu, dưới dòng cuối |
| Dòng phá hủy (`DestructiveTile`) | `DestructiveTile` | một dòng: ô biểu tượng đỏ, tên đỏ (tông chữ), không mũi tên; nằm trong thẻ nhóm cuối trang |
| Dòng trải ngang | dòng ở màn tìm, bảng đáy | như dòng, đệm ngang 16 (không bọc thẻ); chỉ dùng ở màn tìm (K7) và bảng đáy (K4) |

| Dòng | Cao |
|---|---|
| Một hàng, có ô biểu tượng | 48 |
| Một hàng, không đầu dòng | tối thiểu 40 |
| Hai hàng (tên + dòng phụ) | 56 |
| Ba hàng | 74 |
| Dòng con | 34 |

### Thẻ, lưu ý, nhãn, ô biểu tượng

| Widget | Thay cho | Quy cách |
|---|---|---|
| Thẻ nội dung (`AppCard`) | `Card`, `Card.outlined`, khung tự vẽ ở Hôm nay, Bổ sung, Sao lưu | Nền thẻ, bo 20, viền mờ, đệm 12. Đầu thẻ (khi có): ô biểu tượng 32, tiêu đề thẻ 15/22 đậm 600, đuôi (mũi tên, nút nhỏ). Đầu thẻ cách thân 8. Cả thẻ chạm được thì mũi tên ở đầu thẻ. Hai thẻ cách nhau 12; thẻ cùng loại xếp thành danh sách (sản phẩm ở Kho) cách nhau 8 |
| Số trong thẻ | số lớn ở Nước, Năng lượng | Số 28/34 đậm 700 số đều; đơn vị 13/18 chữ phụ, cách số 4 |
| Thẻ lưu ý (`NoticeCard`) | `NoticeCard`, `SafetyNote`, thẻ "Bạn có biết", thẻ nhắc sao lưu | Bo 20, đệm 12. Biểu tượng mức 20 ở đầu; tiêu đề 15/22 đậm 600; thân 13/18 chữ chính; số vượt đỏ (tông chữ) đậm 600; nút là nút nhỏ viền theo màu mức. **Ba mức:** thông tin (nền rãnh, biểu tượng chữ phụ); chú ý (hổ phách 8% hoặc 14%); nguy hiểm (đỏ 8% hoặc 14%, viền đỏ 30%) |
| Nhãn trạng thái (`StatusTag`) | `StatusTag`, `EstimateChip` | Cao 20, đệm ngang 8, tròn hết, 11/14 đậm 600, luôn có chữ. Trung tính (rãnh, chữ phụ): "ước tính", "HSD 06/27". Hổ phách: "Sắp hết", "Kho đã hết". Đỏ: "Đã hết hạn", "Vượt" |
| Ô biểu tượng (`IconBadge`) | `TileAvatar`, biểu tượng trần đầu dòng, vòng tròn màu ở Bảng Ghi | 32, bo 8 (lớn: 48, bo 12); nền màu 10% (sáng) hoặc 14% (tối); biểu tượng Phosphor hai tông 18 (lớn: 24), tông chữ ở chế độ sáng |

**Màu ô biểu tượng** (theo nghĩa, không tô cho vui):
- Dòng thuộc trụ cột nào lấy màu trụ cột đó:
  - món, thực phẩm, vi chất: thương hiệu;
  - sản phẩm, lịch, lần uống, kho, nhắc giờ trong màn lịch: bổ sung;
  - nước: nước;
  - năng lượng, calo: năng lượng;
  - buổi tập: tập luyện.
- Mọi dòng ở tab Tôi (hồ sơ, giờ trong ngày, nhắc giờ, hiển thị, giao diện, sao lưu, quyền riêng tư, nguồn số liệu): thương hiệu.
- Quản lý (sửa, lưu trữ) và thông tin phụ: trung tính.
- Trạng thái đè màu:
  - kho sắp hết hoặc đã hết: hổ phách;
  - hết hạn: đỏ;
  - dòng phá hủy: đỏ.

### Chọn, nhập

| Widget | Thay cho | Quy cách |
|---|---|---|
| Nút chọn (`PillSegmented`) | `SegmentedButton`, `YesNoField` | Khung rãnh, tròn hết, cao 36, đệm 4. Ô chia đều, hoặc theo chữ khi đặt cạnh tiêu đề. Ô đang chọn: nền chọn, chữ thương hiệu (tông chữ) 13/18 đậm 600. Ô thường: chữ phụ, đậm 500. Không ✓, không viền. Ô chỉ có biểu tượng: biểu tượng 18 và tên cho trình đọc màn hình. Trình đọc màn hình đọc "đã chọn" |
| Thẻ lọc (`PillChip`, hàng thẻ lọc) | `FilterChip`, `MealChips` | Cao 32, đệm ngang 12, tròn hết, 13/18. Đang chọn: nền chọn, chữ thương hiệu đậm 600. Thường: nền thẻ, viền mờ, chữ phụ đậm 500. Hai thẻ cách 8. Hàng thẻ cuộn ngang, thẻ đầu thẳng lề 16 |
| Công tắc | `Switch` | Cỡ của Flutter, 52 × 32 (thiết kế ban đầu 40 × 24, xem Điều chỉnh khi làm). Bật: nền thương hiệu, nút trắng. Tắt: rãnh, viền ô nhập. Cả dòng là vùng chạm |
| Ô chọn, nút radio | `Checkbox`, `Radio` | 18 (ô chọn bo 4); chọn: thương hiệu; đặt ở đầu dòng |
| Ô nhập | `TextField`, `TextFormField` | Cao 44, bo 12, nền thẻ. Viền 1 px viền ô nhập; đang gõ 2 px thương hiệu; lỗi 2 px đỏ. Nhãn trong ô 15/22 chữ phụ, nổi lên viền 12/16 khi có chữ. Đơn vị ở đuôi, chữ phụ. Chữ giúp, lỗi 12/16, cách ô 4; lỗi có biểu tượng. Hai ô xếp dọc cách 12; hai ô cạnh nhau cách 8 |
| Danh sách thả | `DsDropdown` | như ô nhập, đuôi mũi tên xuống 18; menu: nền nổi, bo 12, dòng cao 40 |
| Ô tìm | `SearchViewBar`, `SearchViewButton` | Cao 44, tròn hết, nền thẻ, viền mờ; kính lúp 18 chữ phụ; chữ gợi ý 15/22 chữ phụ |
| Bước số (− số +) | Khẩu phần, Sửa món | hai nút biểu tượng 36 (nền rãnh, tròn) hai bên ô nhập, cách ô 8 |

### Nút

| Widget | Thay cho | Quy cách |
|---|---|---|
| Nút chính | `FilledButton` | Cao 40, tròn hết, 14/20 đậm 600, nền thương hiệu. Đệm ngang tự thu theo cỡ chữ (24 ở chữ 100%, 12 ở 200%) để nhãn không xuống dòng. Tối đa một nút chính mỗi màn |
| Nút phụ | `FilledButton.tonal` | như nút chính; nền chọn, chữ thương hiệu |
| Nút viền | `OutlinedButton` | như nút chính; không nền, viền 1 px viền ô nhập, chữ chính. Trong thẻ lưu ý: viền và chữ theo màu mức |
| Nút chữ | `TextButton`, `StandaloneTextButton` | Cao 36, đệm ngang tự thu (12 ở chữ 100%), 14/20 đậm 600, chữ thương hiệu. Có biểu tượng đầu nút 18, cách chữ 4 (giữ "Nhận ra chỗ bấm được"); trừ các chỗ ui-dong-bo giữ nút chữ không biểu tượng (hộp thoại, "Lưu" trên thanh, nút phụ dưới nút chính, "Để sau", "Đã hiểu", "Hoàn tác"…) |
| Nút nhỏ | "Đã uống", "Bỏ qua", "＋ Ghi", "Uống sớm?", nút trong thẻ lưu ý | Cao 32, đệm ngang 12, 13/18 đậm 600. Kiểu phụ hoặc viền, không dùng nút chính vì lặp trên nhiều dòng |
| Nút biểu tượng | `IconButton` | Vùng chạm 36; biểu tượng 20 (thanh trên 22); luôn có tên cho trình đọc màn hình |
| Nút ghim đáy (`BottomActions`) | `BottomActions` | Nút chính trải ngang, lề 16, cách vùng cử chỉ 12. Phía trên có dải mờ 24 dp từ nền màn sang trong suốt (`BottomFade` bọc thân màn, nằm dưới thông báo nhỏ), để dòng cuối không dính sát nút |
| Nút tròn (Ghi) | `FloatingTabAction` | Giữ cỡ và chỗ; nền thương hiệu, biểu tượng Plus (ngày khác: PencilSimple) màu chữ trên nền |
| Việc phá hủy | | Trong hộp thoại: nút chữ đỏ. Cuối trang: dòng phá hủy |

### Khung màn (K1–K8 của ui-dong-bo, đổi hình thức)

| Khung | Quy cách |
|---|---|
| K1 Trang tab | Thanh trên 56, nền màn. Tiêu đề 22/28 đậm 700, thẳng lề 16; nút biểu tượng bên phải. Hôm nay dùng thanh ngày (bố cục PR #206). Nội dung cuộn dưới thanh thì đáy thanh có vạch 1 px viền mờ (thay việc đổi màu nền của M3) |
| K2 Trang con | Thanh trên 52: ← (36), tiêu đề 17/24 đậm 600, tối đa hai nút. Tên đối tượng ở đầu thân 20/26 đậm 700; dòng phụ 13/18 dưới tên; khối sau cách 16 |
| K3 Biểu mẫu toàn màn | Như K2; ✕ thay ←; "Lưu" (hoặc động từ) là nút chữ bên phải thanh, không biểu tượng. Ô nhập xếp dọc cách 12 |
| K4 Bảng đáy | Nền nổi, bo trên 28; tay kéo 32 × 4 cách đỉnh 8. Tiêu đề 17/24 đậm 600, lề 16. Dòng trải ngang, đệm 16. Nút ghim đáy bảng như nút ghim đáy |
| K5 Hộp thoại | Nền nổi, bo 28, đệm 24. Tiêu đề 17/24 đậm 600; thân 15/22 chữ phụ. Nút chữ căn phải, cách nhau 8; việc phá hủy đỏ. Ô nhập trong hộp thoại như ô nhập chuẩn |
| K6 Thông báo nhỏ | Nền thông báo nhỏ, bo 12, cao tối thiểu 44, lề 16, cách thanh tab hoặc nút ghim 8. Chữ 14/20; nút chữ màu thương hiệu của chế độ ngược lại (#34D399 trên nền tối, #047857 trên nền sáng); ✕ 20 |
| K7 Màn tìm | Thanh trên: ← và ô tìm 44. Kết quả là dòng trải ngang; tiêu đề nhóm thẳng lề 16 |
| K8 Chọn ngày, chọn giờ | Bộ chọn của Flutter theo token: nền nổi; ngày đang chọn nền tròn thương hiệu; hôm nay viền thương hiệu; chữ theo thang trên |
| Khung từng bước (thiết lập ban đầu) | Như K2 kèm nút ghim đáy; thanh bước cao 4, tròn hết (bước xong: thương hiệu; chưa: rãnh) |
| Văn bản dài (chính sách, chi tiết đồng ý) | Không bọc thẻ. Mục 17/24 đậm 600, cách trên 24; đoạn 15/22, cách nhau 12; lề 16 |

### Điều hướng, dữ liệu, trạng thái

| Widget | Thay cho | Quy cách |
|---|---|---|
| Thanh tab nổi | `FloatingTabBar` | Cao 60, lề 16, cách vùng cử chỉ 12; nền nổi, viền mờ, tròn hết. Mục: biểu tượng 22 trên nhãn 11/14 đậm 600. Mục đang chọn: khối nền chọn trượt sang (như nay), biểu tượng bản tô đặc, chữ thương hiệu |
| Thanh ngày (Hôm nay, Nhật ký ngày) | | Giữ bố cục PR #206. ‹ › » đổi sang CaretLeft, CaretRight, CaretDoubleRight. Chữ ngày 17/24 đậm 600 |
| Dòng vi chất (`NutrientRow`) | `NutrientRow` | Mọi dòng nằm trong **một** thẻ nhóm. Đệm ngang 12, dọc 6 (hai dòng cách 12). Tên 15/22 đậm 500. Số: phần đã đạt ("140") 15/22 đậm 600 chữ chính; phần mức ("/420 mg · 33%") 13/18 chữ phụ. Thanh hai đoạn 8, cách tên 4. Vượt giới hạn: số đỏ đậm 600 và nhãn "Vượt". Dòng nhóm gập mở có mũi tên lên, xuống 16; chất trong nhóm là dòng con |
| Thanh hai đoạn, thanh tiến độ | `TwoSegmentProgressBar`, `TargetRangeBar` | Rãnh, bo tròn hai đầu; thực phẩm thương hiệu, bổ sung xanh dương; vạch giới hạn đỏ 2 dp |
| Biểu đồ 7 ngày | `data_viz` | Cột bo 4 ở đầu trên, màu như thanh; vạch mức khuyến nghị nét đứt chữ phụ; vạch giới hạn đỏ; chữ trục 11/14 chữ phụ; lưới ngang viền mờ |
| Vòng năng lượng | `EnergyArcGauge` | Nét 8 trên rãnh, màu năng lượng; số giữa 28/34 đậm 700 |
| Thanh tỷ lệ đạm, béo, carb | `MacroShareBar` | Cao 6; đạm thương hiệu, béo năng lượng, carb bổ sung |
| Dòng thời gian (Lần uống hôm nay) | dòng thời gian tự dựng | Trong một thẻ nhóm. Cột giờ 14/20 đậm 600 số đều. Dấu 18 (cao bằng một dòng phụ): đã uống (thương hiệu, ✓); đến giờ (nền chọn, đồng hồ); chưa tới (vòng viền); bỏ qua (rãnh, gạch). Đường nối 2 dp viền mờ. Nút nhỏ 32 |
| Mốc giờ (thẻ lịch uống ở Bổ sung) | thẻ nhỏ mỗi giờ | Như nhãn trạng thái nhưng cao 24, chữ 13/18 số đều, dấu trạng thái 14 ở đầu |
| Trống | `EmptyState` | Ô biểu tượng lớn theo trụ cột; câu 15/22 chữ phụ canh giữa, cách 12; một nút chính |
| Lỗi tải | `ErrorState` | Ô biểu tượng lớn đỏ; câu; nút phụ "Thử lại" |
| Đang tải | `DelayedProgress`, `ButtonSpinner` | Vòng quay 24, nét 3, thương hiệu, hiện sau 200 ms (màn chờ mở dữ liệu giữ mốc 300 ms); trong nút: 16, màu chữ nút; quét, nhận chữ: thanh tiến trình 4 |
| Lỗi ngoài ô nhập | `FieldErrorText` | 12/16 đỏ, biểu tượng WarningCircle 14 |

## Kiểm soát dùng chung

- **Luật trong `app/test/architecture_rules_test.dart`**, áp cho `app/lib/ui/<tính năng>/` (trừ `ui/core/`, `ui/common/`):
  - không tạo trực tiếp:
    - `ListTile`, `SwitchListTile`, `CheckboxListTile`, `RadioListTile`;
    - `Card`, `Divider`;
    - `SegmentedButton`, `FilterChip`, `ChoiceChip`;
    - `DropdownMenu`, `PopupMenuButton`, `MenuAnchor`, `ExpansionTile`, `Switch` (thêm ở PR 4b);
    - `AlertDialog`, `showDialog`, `showModalBottomSheet`;
  - không `fontWeight:`, `Color(0x…)`, `Colors.`, `BorderRadius.circular(`.
  - Đã có sẵn: cấm `fontSize:`, cấm số viết tay trong `EdgeInsets`, `SizedBox`.
- **Danh sách ngoại lệ** ghi các chỗ đang có (đếm ngày 10/12/2026: 82 dòng kiểu `ListTile`, 21 `Card` trong các thư mục tính năng), chỉ được giảm. Mỗi PR màn hình xóa phần của mình; xong PR 4 danh sách rỗng.
- **Test bộ thành phần:**
  - dựng mỗi widget ở chế độ sáng và tối, chữ 100% và 200%, bề ngang 320 và 360 dp;
  - đo các số trong tệp này (cao dòng 48 và 56, lùi 12 của tiêu đề nhóm, vạch chia từ 56, đệm 12…);
  - sửa token mà làm lệch số đo thì test báo.

## Bố cục mẫu

Ký hiệu: `[▣]` ô biểu tượng; `[Nút]` nút chính; `(Nút)` nút phụ; `{Nút}` nút viền hoặc nút nhỏ; `›` mũi tên; `⌄` gập mở; `─` vạch chia.

### Tôi

```
┌──────────────────────────────────────┐
│ Tôi                                  │  thanh trên 56; tiêu đề 22 sp, đậm 700
├──────────────────────────────────────┤
│   Hồ sơ và lịch sinh hoạt            │  tiêu đề nhóm
│ ╭──────────────────────────────────╮ │
│ │ [▣] Hồ sơ                      › │ │  ô thương hiệu
│ │     Nam · 35 tuổi · 170 cm       │ │
│ │     ──────────────────────────── │ │
│ │ [▣] Giờ trong ngày             › │ │
│ ╰──────────────────────────────────╯ │
│   Nhắc giờ và hiển thị               │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Nhắc giờ                   › │ │  ô thương hiệu, như mọi dòng của tab
│ │     ──────────────────────────── │ │
│ │ [▣] Hiển thị                   › │ │
│ │     ──────────────────────────── │ │
│ │ [▣] Giao diện      ( ◐ │ ☀ │ ☾ ) │ │  nút chọn 36, ô chỉ có biểu tượng
│ ╰──────────────────────────────────╯ │
│   Sao lưu                            │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Sao lưu và khôi phục       › │ │
│ │     Lần gần nhất: 09/12 · Tệp    │ │  cần nhắc: dòng phụ hổ phách
│ ╰──────────────────────────────────╯ │
│   Thông tin                          │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Quyền riêng tư             › │ │
│ │     ──────────────────────────── │ │
│ │ [▣] Nguồn số liệu              › │ │
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────╮ (+) │  thanh tab nổi 60, nút tròn
└──────────────────────────────────────┘
```

### Chi tiết sản phẩm

```
┌──────────────────────────────────────┐
│ ←  Sản phẩm                          │  thanh trên 52; 17 sp, đậm 600
├──────────────────────────────────────┤
│ Vitamin C 500                        │  tên 20 sp, đậm 700
│ 1 khẩu phần = 1 viên                 │  dòng phụ 13 sp
│   Lịch                               │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Mỗi ngày 1 viên lúc 12:00  › │ │  ô bổ sung
│ │     ──────────────────────────── │ │
│ │ [▣] Thêm lịch                  › │ │
│ ╰──────────────────────────────────╯ │
│   Kho                                │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Còn 3 viên · HSD 06/2028   › │ │  ô bổ sung; sắp hết: hổ phách
│ │     1 hộp                        │ │
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────────╮ │
│ │ Thành phần mỗi khẩu phần (1)   ⌄ │ │  dòng gập mở, không đầu dòng
│ │   Vitamin C              500 mg  │ │  dòng con
│ │ ──────────────────────────────── │ │
│ │ Cách dùng trên nhãn            ⌄ │ │
│ ╰──────────────────────────────────╯ │
│   Quản lý                            │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Sửa thông tin sản phẩm     › │ │  ô trung tính
│ │     ──────────────────────────── │ │
│ │ [▣] Sửa thành phần             › │ │
│ │     ──────────────────────────── │ │
│ │ [▣] Lưu trữ sản phẩm             │ │  mở hộp thoại: không mũi tên
│ ╰──────────────────────────────────╯ │
│░░░░░░░░░░░░ dải mờ 24 dp ░░░░░░░░░░░░│
│ [          Ghi lần uống            ] │  nút chính 40, ghim đáy
└──────────────────────────────────────┘
```

### Hôm nay

```
┌──────────────────────────────────────┐
│ Hôm nay        ‹ 10/12 ▾ › »      🔔 │  thanh ngày (bố cục PR #206)
├──────────────────────────────────────┤
│ ╭──────────────────────────────────╮ │
│ │ ⚠ Vượt giới hạn an toàn          │ │  thẻ lưu ý mức nguy hiểm
│ │ Magie                600/350 mg  │ │
│ │                  {Xem chi tiết›} │ │
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────────╮ │  hai thẻ cách 12
│ │ [▣] Lần uống 21:30  {Uống sớm?}  │ │  ô bổ sung; nút nhỏ 32
│ │     Magie 250 mg                 │ │
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Nước uống                  › │ │  ô nước
│ │     830 ml                       │ │  số 28 sp, đơn vị 13 sp
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Năng lượng                   │ │  ô năng lượng; nội dung như nay
│ ╰──────────────────────────────────╯ │
│ Vi chất             (Hôm nay│7 ngày) │  tiêu đề nhóm + nút chọn (PR #205)
│ (Tất cả) (Có bổ sung) (Dưới mức) …   │  thẻ lọc 32, cuộn ngang
│ ● Thực phẩm  ● Bổ sung               │
│ ╭──────────────────────────────────╮ │
│ │ Vitamin A       1331/900 µg·148% │ │  "1331" đậm; phần sau chữ phụ
│ │ ▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮ │ │  thanh 8, cách tên 4
│ │ Vitamin C         252/90 mg·280% │ │  hai dòng cách 12
│ │ ▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮▮ │ │
│ │ Nhóm B                         ⌄ │ │  nhóm gập mở; chất trong nhóm là dòng con
│ ╰──────────────────────────────────╯ │
└──────────────────────────────────────┘
```

Tiêu đề "Vi chất" nằm trên hàng thẻ lọc (nội dung không bọc thẻ) nên thẳng lề 16.

### Bổ sung

```
┌──────────────────────────────────────┐
│ Bổ sung                              │  tiêu đề 22 sp
├──────────────────────────────────────┤
│ ╭──────────────────────────────────╮ │
│ │ [▣] Lần uống hôm nay           › │ │  thẻ lịch uống: một thẻ, hai hàng
│ │     Đã uống 4/6 lần              │ │
│ │     ✓08:00  ✓10:00  ⏰12:00      │ │  mốc giờ cao 24
│ │     ──────────────────────────── │ │
│ │ [▣] Thời gian biểu uống        › │ │
│ ╰──────────────────────────────────╯ │
│   Kho                                │
│ ╭──────────────────────────────────╮ │
│ │ Vitamin C 1000 mg  Kho đã hết  › │ │  mỗi sản phẩm một thẻ, cách 8
│ │ ▮▯▯▯▯▯▯▯  Sắp hết · HSD 06/27    │ │  thanh 6; hai nhãn trạng thái
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────────╮ │
│ │ Magie 250 mg        Còn 3 viên › │ │
│ ╰──────────────────────────────────╯ │
└──────────────────────────────────────┘
```

### Biểu mẫu (K3): Ghi lần uống

```
┌──────────────────────────────────────┐
│ ✕  Ghi lần uống                 Lưu  │  thanh trên 52
├──────────────────────────────────────┤
│ Vitamin D3 1000 IU                   │  tên 20 sp
│ ╭──────────────────────────────────╮ │
│ │ [▣] Giờ uống            20:02  ✎ │ │  dòng giá trị
│ ╰──────────────────────────────────╯ │
│ ┌ Số khẩu phần ───────────────── 1 ┐ │  ô nhập 44, bo 12
│   1 khẩu phần = 1 viên nang mềm      │  chữ giúp 12 sp, cách ô 4
│ ╭──────────────────────────────────╮ │
│ │ ⚠ Sau lần này sẽ vượt giới hạn   │ │  thẻ lưu ý mức nguy hiểm
│ │ Magie 850/350 mg (vượt 143%)     │ │
│ ╰──────────────────────────────────╯ │
│ ╭──────────────────────────────────╮ │
│ │ [▣] Xóa khỏi nhật ký             │ │  dòng phá hủy, chỉ khi sửa
│ ╰──────────────────────────────────╯ │
└──────────────────────────────────────┘
```

### Bảng đáy (K4): Bảng Ghi; hộp thoại (K5)

```
┌────────────────── ▬ ─────────────────┐  tay kéo 32 × 4; bo trên 28
│ Ghi cho hôm nay, 10/12               │  17 sp, đậm 600
│ ╭───────────────╮  ╭───────────────╮ │
│ │ [▣] Món ăn    │  │ [▣] Bổ sung   │ │  ô theo trụ cột
│ ╰───────────────╯  ╰───────────────╯ │
│ ╭───────────────╮  ╭───────────────╮ │
│ │ [▣] Nước      │  │ [▣] Buổi tập  │ │
│ ╰───────────────╯  ╰───────────────╯ │
└──────────────────────────────────────┘

    ╭──────────────────────────────╮
    │ Lưu trữ sản phẩm?            │      17 sp, đậm 600; đệm 24; bo 28
    │ Ẩn sản phẩm khỏi danh sách…  │      15 sp, chữ phụ
    │                 Hủy  Lưu trữ │      nút chữ, cách 8
    ╰──────────────────────────────╯
```

## Áp vào từng màn

Màn nào cũng nhận token (màu, chữ, mật độ) qua theme từ PR 1. Cột "Thành phần" là các widget dùng chung màn đó ghép; cột "Đổi bố cục" chỉ ghi chỗ khác hiện nay ngoài việc thay thành phần.

**Màn chính, Hôm nay**

| Màn | Khung | Thành phần | Đổi bố cục |
|---|---|---|---|
| Hôm nay | K1, thanh ngày | thẻ lưu ý (cảnh báo, lưu ý lịch, nhắc sao lưu, Bạn có biết), thẻ nội dung (lần uống tới, Nước, Năng lượng, Đường bổ sung), tiêu đề nhóm + nút chọn, thẻ lọc, dòng vi chất | danh sách vi chất vào một thẻ |
| Bảng Ghi | K4 | bốn thẻ nội dung nhỏ có ô biểu tượng theo trụ cột | |
| Cảnh báo hôm nay | K4 | thẻ lưu ý nguy hiểm cho từng chất, nút chữ | |
| Cảnh báo sau khi ghi | K4 | thẻ lưu ý nguy hiểm, dòng trải ngang ("Đã ghi…", "Kho đã hết") kèm nút nhỏ, nút ghim đáy, nút chữ | |
| Ghi nước nhanh | K4 | thẻ lọc, nút chính | |
| Nhật ký ngày | K2, thanh ngày | thẻ lọc, tiêu đề nhóm + thẻ nhóm cho mỗi bữa hoặc nhóm, dòng (ô theo trụ cột, giờ và số ở đuôi), vuốt xóa | mỗi nhóm vào một thẻ |
| Chi tiết chất | K2 | tên, nút chọn, thẻ nội dung tổng (thanh hai đoạn, nhãn), biểu đồ trong thẻ nội dung, thẻ nhóm "Đóng góp" (dòng, dòng con), dòng "Nguồn số liệu" | phần đóng góp vào thẻ |
| Chọn ngày | K8 | | |

**Ghi**

| Màn | Khung | Thành phần | Đổi bố cục |
|---|---|---|---|
| Ghi món | K2 | thẻ lọc (bữa), ô tìm, thẻ nhóm "Gần đây" và "Món bạn đã lưu" (dòng ⊕), thẻ nhóm "Nhập theo nhãn" | danh sách vào thẻ |
| Tìm món, Tìm hoạt động, Chọn vi chất | K7 | dòng trải ngang, trống, đang tải | |
| Khẩu phần | K3 | thẻ nội dung tóm tắt (thay thẻ tô), tên, thẻ lọc khẩu phần, bước số, thẻ lưu ý thông tin | |
| Sửa món | K3 | tên, thẻ lọc, bước số, thẻ nhóm (Ngày, Giờ: dòng giá trị), dòng phá hủy | ngày, giờ vào thẻ |
| Nhập theo nhãn | K3 | ô nhập, danh sách thả, nút chữ, dòng có ô chọn | |
| Ghi nước, Sửa lần uống nước | K3 | thẻ lọc, ô nhập, thẻ nhóm (Giờ), dòng phá hủy | giờ vào thẻ |
| Thêm, Sửa buổi tập | K3 | ô nhập, ô tìm, thẻ nhóm danh sách hoạt động (dòng có nút radio), dòng phá hủy | danh sách vào thẻ |
| Ghi bổ sung (chọn sản phẩm) | K2 | thẻ nhóm sản phẩm (dòng + nút nhỏ "＋ Ghi"), dòng "Ghi một lần" | danh sách vào thẻ |
| Ghi, Sửa lần uống | K3 | tên, thẻ nhóm (Giờ uống), ô nhập, thẻ lưu ý nguy hiểm, dòng phá hủy | giờ vào thẻ |
| Uống sớm | K4 | dòng trải ngang | |
| Đến giờ uống | K4 | dòng có ô chọn, dòng giá trị, nút ghim đáy, nút chữ | |

**Bổ sung**

| Màn | Khung | Thành phần | Đổi bố cục |
|---|---|---|---|
| Bổ sung | K1 | thẻ nội dung lịch uống (mốc giờ), tiêu đề nhóm "Kho", thẻ nội dung cho mỗi sản phẩm (thanh 6, nhãn), trống | |
| Lần uống hôm nay | K2 | thẻ lưu ý nguy hiểm (lịch vượt), dòng thời gian trong thẻ nhóm, nút nhỏ | dòng thời gian vào thẻ |
| Chưa đánh dấu | K2 | tiêu đề nhóm theo ngày + thẻ nhóm, dòng + nút nhỏ | vào thẻ |
| Thời gian biểu uống | K2 | tiêu đề nhóm theo giờ + thẻ nhóm, dòng, thẻ lưu ý | vào thẻ |
| Thêm giờ uống, Sửa giờ | K3 | thẻ nhóm (giờ: dòng giá trị), thẻ lọc, thẻ nhóm sản phẩm (dòng có ô chọn, ô nhập lượng) | vào thẻ |
| Chi tiết sản phẩm | K2, nút ghim đáy | tên, thẻ nhóm Lịch, Kho, nhãn (gập mở, dòng con), Quản lý; dải mờ | theo bố cục mẫu |
| Hộp | K2 | tiêu đề nhóm theo hạn + thẻ nhóm, dòng + nhãn, trống | vào thẻ |
| Thêm, Sửa hộp | K3 | ô nhập, dòng phá hủy | |
| Đặt lịch, Sửa lịch | K3 | thẻ nhóm (Giờ uống), thẻ lọc mốc bữa, ô nhập, thẻ lưu ý, dòng phá hủy | giờ vào thẻ |
| Thêm sản phẩm | K2 | ô tìm, nút chính "Quét mã vạch", khung quét trong thẻ nội dung, thẻ nhóm "Cách khác" | danh sách vào thẻ |
| Tìm trong thư viện | K7 | dòng trải ngang | |
| Xác nhận thành phần | K2, nút ghim đáy | thẻ lưu ý, thẻ nhóm dòng thành phần (ô chọn, nút ✎ và 🗑), nút chữ | danh sách vào thẻ |
| Sửa dòng thành phần | K3 | ô nhập, danh sách thả, thẻ lưu ý | |
| Sản phẩm mới, Sửa sản phẩm | K3 | ô nhập (có gợi ý tên hãng), danh sách thả | |
| Tạm dừng lịch, Lịch vượt giới hạn, Chọn phiên bản nhãn | K4 | dòng trải ngang, thẻ lưu ý nguy hiểm, nút ghim đáy, nút chữ | |

**Tôi, sao lưu**

| Màn | Khung | Thành phần | Đổi bố cục |
|---|---|---|---|
| Tôi | K1 | tiêu đề nhóm + bốn thẻ nhóm, dòng có ô biểu tượng; Giao diện: dòng + nút chọn | theo bố cục mẫu |
| Hồ sơ | K3 | ô nhập, nút chọn (Nam · Nữ; Có · Không), danh sách thả | |
| Giờ trong ngày | K3 | thẻ nhóm: dòng có ô chọn bữa, giờ ở đuôi, ✎ | vào thẻ |
| Nhắc giờ | K2 | chưa bật: đoạn chữ, dòng có ô chọn, nút chính; đã bật: tiêu đề nhóm + thẻ nhóm dòng công tắc, thẻ lưu ý, nút viền | vào thẻ |
| Hiển thị | K2 | thẻ nhóm dòng công tắc; dòng + nút chọn µg · IU | vào thẻ |
| Quyền riêng tư | K2 | tiêu đề nhóm + bốn thẻ nhóm, dòng phá hủy | vào thẻ |
| Nguồn số liệu | K2 | tiêu đề nhóm + thẻ nhóm, dòng nhiều hàng (dòng phụ không giới hạn) | vào thẻ |
| Chính sách riêng tư | văn bản dài | | |
| Sao lưu và khôi phục | K2 | thẻ nội dung Tệp và Drive (ô biểu tượng; nút chính, phụ, viền xếp dọc), thẻ lưu ý (bản chờ xóa) | |
| Tạo tệp sao lưu, Sao lưu lên Drive | K3 | thẻ lưu ý thông tin, thẻ nhóm dòng radio, ô mã (chữ số đều), dòng có ô chọn | |
| Khôi phục từ tệp, từ Drive | K3 | nút phụ chọn tệp, ô mật khẩu, thẻ lưu ý, thẻ nhóm dòng radio (bản trên Drive) | |
| Đồng ý Google Drive | K2, nút ghim đáy | đoạn chữ, dòng có ô chọn | |

**Thiết lập ban đầu, trạng thái**

| Màn | Khung | Thành phần | Đổi bố cục |
|---|---|---|---|
| Chào mừng | khung từng bước | thẻ nội dung ba ý (ô biểu tượng), nút ghim đáy, nút chữ | |
| Điều kiện | khung từng bước | ô nhập, nút chọn Có · Không | |
| Chưa hỗ trợ | khung từng bước | ô biểu tượng lớn, đoạn chữ, nút chính | |
| Đồng ý, Đồng ý bản mới | khung từng bước | đoạn chữ, thẻ nhóm (Đọc đầy đủ, Chính sách), dòng có ô chọn | vào thẻ |
| Hồ sơ cơ thể | khung từng bước | ô nhập, nút chọn, danh sách thả | |
| Trạng thái dữ liệu | K2 | lỗi tải, nút chính, nút chữ đỏ | |
| Chọn nguồn khôi phục, Chi tiết đồng ý | K4 | dòng trải ngang; văn bản dài | |

**Hộp thoại, thông báo nhỏ:** mọi hộp thoại (xác nhận, lưu hỏng, khôi phục hỏng, gõ XÓA, hộp hết hạn, kiểm đơn vị, đặt tên bộ lịch, thêm dòng, mã sao lưu) dùng một kiểu K5; chữ và nút theo bảng hộp thoại của ui-dong-bo. Mọi thông báo nhỏ dùng một kiểu K6.

## Biểu tượng (Phosphor)

- **Kiểu:**
  - hai tông trong ô biểu tượng và đầu dòng;
  - thường (nét) cho mũi tên, ✕, ←, nút biểu tượng;
  - thanh tab: thường khi chưa chọn, tô đặc khi đang chọn.
- **Cỡ** theo bảng Cỡ.
- Bảng dưới là các biểu tượng chính; tên chốt lúc làm. Các biểu tượng còn lại thay bằng biểu tượng Phosphor cùng nghĩa.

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

- Nội dung các trạng thái không đổi (bảng "Trạng thái" của ui-dong-bo).
- Hình thức theo các mục "Điều hướng, dữ liệu, trạng thái" và "Thẻ, lưu ý, nhãn, ô biểu tượng".
- Khung "Cảnh báo hôm nay" và dấu vượt giới hạn dùng màu nguy hiểm, vẫn nổi bật nhất màn. Nền thẻ mới không làm cảnh báo nhạt đi.

## Nội dung chữ

Không có chữ mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`, sửa theo quyết định trên)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không đổi chữ; chất dưới mức không tô màu cảnh báo.
- [x] Ẩn số calo được tôn trọng: không đổi.
- [x] Tối đa 3 lần chạm cho thao tác chính: không đổi.
- [x] Cỡ chữ 200%, vùng chạm, tương phản:
  - vẫn kiểm chữ 200% ở 360 dp; kiểm thêm 320 dp ở chữ 100%;
  - vùng chạm tối thiểu 32 dp (quyết định 2);
  - tương phản AA đã tính cho mọi cặp chữ và nền ở mục Màu.
- [x] Không chỉ dùng màu:
  - nút chọn và thẻ lọc không có ✓, nên phần đang chọn khác cả nền, màu chữ lẫn độ đậm;
  - trình đọc màn hình đọc "đã chọn"; nhãn trạng thái luôn có chữ.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.

## Kỹ thuật và thứ tự làm

Làm sau khi PR #205, #206 gộp. Mỗi PR có test đi kèm và cài bản dev lên máy ảo để chủ dự án xem. Ảnh golden sinh lại bằng workflow CI chạy tay ở PR nào làm đổi ảnh.

1. **PR 1, nền móng.** Xong PR này mọi màn đã đổi màu, chữ, mật độ; bố cục chưa đổi.
   - `design_system`: token màu, chữ, khoảng cách, cỡ, bo góc.
   - `ThemeData` mật độ cao: mọi thành phần Flutter nhận token qua theme (dòng, thẻ, chip, nút, ô nhập, hộp thoại, bảng đáy, thông báo nhỏ, công tắc, bộ chọn ngày giờ).
   - App: bảng màu mới thay hạt màu teal; `WholeWellColors` trỏ sang token mới.
   - Test:
     - phần kiểm trợ năng đổi ngưỡng vùng chạm từ 48 xuống 32 dp;
     - sửa các test đo cỡ.
   - Tài liệu: README thiết kế và AGENTS bỏ "Material 3 làm chuẩn"; các thiết kế cũ bị thay ghi chú trỏ về tệp này.
2. **PR 2, thành phần** (đổi chỗ với biểu tượng ngày 10/12/2026 vì gói biểu tượng chờ chủ dự án cho tải).
   - Các widget ở mục "Thành phần dùng chung" chưa có, hoặc sửa cái đang có:
     - thẻ nhóm, dòng (gồm dòng con), thẻ nội dung, ô biểu tượng;
     - thẻ lưu ý ba mức, nhãn trạng thái;
     - nút chọn, thẻ lọc, nút nhỏ;
     - nút ghim đáy có dải mờ;
     - trống, lỗi tải.
   - Test bộ thành phần.
   - Luật kiểm soát kèm danh sách ngoại lệ.
3. **PR 3, biểu tượng** (làm sau cùng, sau PR 4d: đổi biểu tượng của mọi màn một lượt; chủ dự án đã cho tải gói `phosphoricons_flutter` 1.1.1 ngày 10/12/2026).
   - Thêm một gói Phosphor: giấy phép MIT, chạy được với Flutter 3.50; hỏi chủ dự án trước khi tải.
   - Thay mọi biểu tượng; ô biểu tượng nhận biểu tượng hai tông.
   - Kiểm cỡ APK không vượt ngân sách của `release.yml`.
4. **PR 4, màn hình, chia theo nhóm.** Mỗi PR xóa phần ngoại lệ của mình.
   - 4a: Tôi và các màn cài đặt, sao lưu, thiết lập ban đầu, trạng thái dữ liệu (ít rủi ro nhất, làm trước).
   - 4b: Bổ sung, Chi tiết sản phẩm, Hộp, Thêm sản phẩm, Xác nhận thành phần, Sửa dòng, Thông tin sản phẩm, Đặt lịch, Thêm giờ uống, Thời gian biểu, Lần uống hôm nay, Chưa đánh dấu, các bảng đáy lịch.
   - 4c: Bảng Ghi, Ghi món, các màn tìm, Khẩu phần, Sửa món, Nhập theo nhãn, Ghi nước, Buổi tập, Ghi bổ sung, Ghi lần uống, Nhật ký ngày.
   - 4d: Hôm nay, Chi tiết chất, Cảnh báo hôm nay, Cảnh báo sau khi ghi, Ghi nước nhanh. Xong 4d danh sách ngoại lệ rỗng.

## Điều chỉnh khi làm

PR 1 (nền móng, 10/12/2026):
- **Chữ phụ và viền ô nhập ở chế độ sáng: #5E6B66** (thay #64726C). #64726C chỉ đạt 4,4:1 trên rãnh (nhãn "ước tính", thẻ lưu ý thông tin). Chữ phụ đổi tiếp ở PR 4b, xem bên dưới.
- **Nền nhạt ở chế độ tối: 14%** (thay 16%). Số đỏ trên nền hổ phách 16% chỉ đạt 4,45:1.
- **Nút không đặt đệm ngang cố định:** giữ đệm tự thu của Flutter, vì đệm cố định làm "Thêm dòng thành phần", "Đánh dấu cả 2" xuống dòng ở chữ 200%.
- **Đuôi dòng mặc định là giá trị phụ 13/18 chữ phụ:** hai dòng giờ và kcal ở Nhật ký vừa dòng hai hàng cao 56.
- **Khoảng đầu dòng đến chữ là token `AppSize.rowGap` (12).** Các chỗ tự canh theo khoảng này tính lại theo token:
  - thẻ Nước và Lần uống tới;
  - câu món ăn ở bảng cảnh báo;
  - ô tích ở bảng Tạm dừng;
  - nút ba chấm ở Thời gian biểu;
  - phần mở ra ở Chi tiết sản phẩm;
  - dòng Giao diện ở tab Tôi.
- **Khung K1 làm ngay:** tiêu đề ba tab 22 sp đậm 700, thanh 56.
- **Thanh ngày ở Hôm nay giữ cỡ nút của PR #206** (vùng chạm 48, phần nhìn thấy 40) tới PR 4d, vì cách tính chồng ô chạm dựa vào đó.
- **Nút ✕ ở thẻ Lần uống tới:** nút 36 dp; lề phải tính để biểu tượng vẫn cách mép thẻ 16.
- **Lần uống hôm nay:** dấu 18 (bằng một dòng phụ) và lề dòng 8 để cụm giờ, dấu vẫn nằm giữa dòng; cột giờ 14/20 đậm 600 để "Đánh dấu cả N" một dòng ở chữ 200%, 360 dp.
- **Thẻ cảnh báo vượt giới hạn ở Hôm nay:** tên chất và lượng dùng cỡ tiêu đề thẻ lưu ý (15/22). Cỡ 17 cũ tràn 6 px ở chữ 200%.
- **Nút xuống hàng trong thẻ lưu ý, thẻ "Bạn có biết", thẻ nhắc cách nhau 8.** Trước đây vùng chạm 48 tự tạo khoảng này.
- **Chưa đổi ở PR 1, để PR 2 trở đi:**
  - thanh tab nổi (vẫn cao 64);
  - dấu ✓ của nút chọn, thẻ lọc;
  - màu theo nghĩa ở từng chỗ: cảnh báo vượt giới hạn vẫn nền hổ phách, số đỏ; mũi tên đạm béo carb vẫn hổ phách.

PR 2 (thành phần, 10/12/2026):
- **Widget mới** trong `design_system`:
  - `GroupCard`, `ListRow`, `ListSubRow`;
  - `AppCard`, `IconBadge`;
  - `PillSegmented`, `PillChip`;
  - `DsButtonStyles.small`;
  - `SectionHeader.aboveCard`.
- **`ListRow` dựng trên `ListTile`** để giữ trợ năng, tiêu điểm, trạng thái tắt.
  - `ListTile` dùng cùng một khoảng cho đầu dòng–chữ và chữ–đuôi, nên chữ cách đuôi 12 (thiết kế ghi 8).
  - `ListTile` không tự cao theo đầu dòng, nên dòng có đầu dòng đặt cao tối thiểu 48.
- **Thẻ lọc ở trạng thái thường có nền thẻ** (thiết kế ghi "không nền"), để trên nền màn vẫn thấy là chạm được; giống tài liệu gốc của chủ dự án.
- **Nút chọn:** mỗi ô cao 36 là vùng chạm; khối đang chọn lùi 4 dp trong khung.
- **Áp ngay cho widget dùng chung đang có**, nên mọi màn dùng chúng đổi theo:
  - thẻ lưu ý: đệm 12, thân chữ chính, mức nguy hiểm viền đỏ 30%;
  - trạng thái trống, lỗi: ô biểu tượng lớn 48, câu 15/22;
  - nút ghim đáy: dải mờ 24 dp phía trên, cách đáy 12;
  - chọn bữa (`MealChips`): thẻ lọc viên thuốc;
  - câu Có/Không (`YesNoField`): nút chọn viên thuốc.
- **Luật kiểm trong `architecture_rules_test`:** đếm ngày 10/12/2026 có 155 chỗ tự dựng trong 47 tệp. Danh sách chỉ được giảm.

PR 4a (Tôi, cài đặt, sao lưu, thiết lập ban đầu, trạng thái dữ liệu, 10/12/2026):
- **Widget dòng thêm vào `design_system`**, vì nhiều màn cần:
  - `SwitchRow`, `CheckboxRow`, `RadioRow`: chạm cả dòng là đổi, trình đọc màn hình đọc thành một mục có trạng thái;
  - `PickerRow`: nút chọn cạnh tên khi đủ chỗ; chật thì xuống dưới, hết bề ngang, dòng phụ ghi giá trị đang chọn. Dòng cao 52 để nút 36 cách mép 8.
- **Công tắc giữ cỡ của Flutter (52 × 32).** Flutter không cho đổi cỡ công tắc; tự vẽ lại thì mất trợ năng sẵn có.
- **Ô chỉ có biểu tượng của nút chọn đệm ngang 8** (ô có chữ đệm 12), nên ba nút Giao diện vẫn cùng dòng với tên ở 320 dp.
- **Dòng phụ của dòng cài đặt không giới hạn số hàng**, vì là lời giải thích cần đọc hết.
- **Đoạn văn cần đọc trước khi đồng ý, lời giới thiệu đầu màn:** 15/22. Ghi chú, nguồn vẫn 12/16.
- **Đường dẫn ở Nguồn số liệu** xuống dòng ở các dấu / _ - . để không bị bẻ giữa từ trong thẻ; mở, chép và trình đọc màn hình vẫn dùng đường dẫn gốc.
- **Dòng phá hủy** (xóa toàn bộ, rút đồng ý, xóa khỏi nhật ký…) đổi ở mọi màn, vì là widget dùng chung.
- **Quyền riêng tư:** dòng "Google Drive: chưa bật" thành một dòng có ô biểu tượng trong thẻ riêng.
- Các màn của PR này không còn chỗ tự dựng thành phần; cả app còn 118 chỗ trong 33 tệp.

PR 4b (Bổ sung và lịch uống, 10/12/2026):
- **Khuôn dùng chung thêm vào `design_system`:**
  - dòng: `ExpandRow` (gập mở), `RowActions` (hàng nút nhỏ dưới tên), `RowMenuButton` (nút ba chấm), `DsSwitch`; `ListSubRow` có thêm dòng phụ;
  - tiêu đề nhóm gập mở được (`SectionHeader.aboveCard`);
  - bảng đáy: `SheetTitle`, `SheetMessage`, `SheetActions`;
  - hộp thoại: `DsDialog`, `DsDialogAction`, `showDsDialog`. Mọi hộp thoại của app đã đổi sang khuôn này.
- **Đuôi dòng thẳng một cột.** Mũi tên, bút chì, công tắc, ô chọn ở đuôi và nút ba chấm cùng sát đệm 12, dù ô chạm của chúng to nhỏ khác nhau.
- **Việc phụ dùng nút viền nhỏ**, thay nút chữ có biểu tượng: "Bỏ qua", "Uống sớm?", "Hủy bỏ qua", "Sửa". "Đã uống", "Đánh dấu" là nút phụ.
- **Chưa đánh dấu dùng cùng kiểu dòng với Lần uống hôm nay:** giờ ở cột trái, nút dưới tên, thứ tự "Đã uống", "Bỏ qua", "Sửa".
- **Thời gian biểu uống:**
  - "Thêm giờ", "Tạm dừng…" là hai dòng trong một thẻ, như ở Chi tiết sản phẩm;
  - lịch không giờ cố định: mỗi sản phẩm một dòng, các thứ ở dòng phụ (trước là khối có tiêu đề riêng);
  - các thời gian biểu đang tắt gom vào một thẻ dưới cùng, ô biểu tượng trung tính.
- **Bảng Tạm dừng:** chữ "Chưa biết ngày uống lại" về thẳng cột chữ; ô chọn vẫn thẳng cột bút chì.
- **"Thêm dòng thành phần"** là dòng cuối của thẻ, thay nút chữ (nút xuống dòng ở chữ 200%).
- **Lịch vượt giới hạn chuyển sang mức nguy hiểm (đỏ):** thẻ ở Lần uống hôm nay, dòng ở tab Bổ sung, bảng cảnh báo trước khi lưu lịch. Thẻ có mũi tên vì chạm được.
- **Màu kho:** thanh kho xanh dương của bổ sung; sắp hết và đã hết màu hổ phách; hết hạn màu đỏ.
- **Áp cho mọi màn:**
  - tay kéo bảng đáy cách đỉnh 8; ✕ nằm cùng hàng tiêu đề khi bảng mở hết màn;
  - nút cuối thanh trên thẳng lề 16;
  - danh sách thả cao 44 như ô nhập (trước 48).
- **Chữ phụ đậm hơn một chút: #52605B ở chế độ sáng, #96A39D ở chế độ tối** (trước là #5E6B66, #8E9B95; viền ô nhập giữ nguyên). Nhãn ngắn, mảnh như "µg" trên rãnh của nút chọn bị khử răng cưa làm nhạt đi, chỉ còn 4,0:1. Màu mới đạt 5,4:1 trở lên trên mọi nền, nên phần bị nhạt vẫn trên 4,5:1.
- **Nút nhỏ ở chữ 200% đệm ngang 8** (chữ 100% vẫn 12), để "Đánh dấu cả N" một dòng ở 360 dp.
- **Luật kiểm tính thêm** danh sách thả, menu, dòng gập mở và công tắc của Flutter. Cả app còn 63 chỗ trong 20 tệp.

PR 4c (các màn ghi và Nhật ký ngày, 10/12/2026):
- **Khuôn dùng chung thêm vào:**
  - `ObjectHeader`: tên đối tượng ở đầu thân trang con, kèm nhãn và dòng phụ;
  - `GroupCardSlice`: thẻ nhóm dựng dần cho danh sách dài (hơn 50 hoạt động, món đã lưu, nhật ký). Nhìn như thẻ nhóm thường nhưng chỉ dựng các dòng đang hiện;
  - nhãn ngay sau tên dòng ("ước tính", "tự nhập");
  - dòng xóa trong thẻ riêng cuối biểu mẫu (`DestructiveCard`); dòng báo lỗi ngoài ô nhập có biểu tượng (`FieldErrorText`).
- **Bảng Ghi:** ô biểu tượng và tên cùng hàng, mỗi thẻ cao 56 (trước ít nhất 96), đúng bố cục mẫu.
- **Ghi món:** "Không thấy món?" thành dòng phụ của "Nhập theo nhãn", bỏ vạch chia riêng. Trong màn tìm vẫn là dòng trải ngang.
- **Nhật ký ngày:** mỗi bữa, mỗi nhóm một thẻ; nhóm chưa có gì chỉ ghi một câu dưới tiêu đề, không có thẻ trống.
- **"Đã ghi hôm nay" ở Hôm nay:** "Xem tất cả" là dòng cuối của thẻ, thay nút chữ ở góc phải.
- **Khẩu phần có nhãn dài:** danh sách nút radio nằm trong thẻ.
- **Nhập theo nhãn, Ghi một lần:** mỗi vi chất một thẻ nội dung; "Thêm vi chất", "Thêm chất" là dòng trong thẻ.
- **"Sau lần này sẽ vượt giới hạn"** chuyển sang thẻ lưu ý mức nguy hiểm.
- **Màu ô biểu tượng theo trụ cột ở mọi dòng giờ:** món xanh lá, bổ sung xanh dương, nước xanh trời, buổi tập đỏ hồng.
- Các màn của PR này không còn chỗ tự dựng thành phần; cả app còn 33 chỗ trong 11 tệp, đều ở Hôm nay và Chi tiết chất.

PR 4d (Hôm nay, Chi tiết chất, các bảng cảnh báo, 10/12/2026):
- **Khuôn dùng chung thêm vào `design_system`:**
  - `GroupCard` theo mức: thẻ cảnh báo gồm nhiều mục, vạch chia cùng màu mức;
  - `CardDivider`: vạch ngăn hai phần của một thẻ nội dung;
  - `BigNumber`: số lớn kèm đơn vị;
  - `SectionNote`: câu chữ phụ dưới tiêu đề nhóm hoặc dưới thẻ;
  - `Legend`: chú giải của thanh và biểu đồ;
  - nút chọn chừa chỗ cho nhãn dài nhất, nên đổi ngày không làm nút xê dịch.
- **Khung "Cảnh báo hôm nay":** một thẻ, mỗi cảnh báo một dòng có vạch chia (trước là các thẻ lồng trong thẻ). Có chất vượt giới hạn thì thẻ đỏ; chỉ có đường bổ sung thì thẻ hổ phách.
- **Thẻ Nước:**
  - có lại mũi tên theo bố cục mẫu (chủ dự án bỏ ngày 07/12/2026, trước thiết kế này), vì chạm thẻ mở Ghi nước;
  - số 28 và hai nút ghi nhanh cùng hàng. Nút ghi "+50 ml" bằng chữ, bỏ biểu tượng ＋, để bốn chữ số vẫn vừa một hàng ở 360 dp;
  - luôn chừa chỗ cho bốn chữ số: chạm liền tay qua mốc 1.000 ml thì nút và cỡ thẻ đứng yên.
- **Danh sách vi chất:** một thẻ, không vạch chia, vì thanh của mỗi dòng đã ngăn các dòng. Đệm dọc 4 thay 6: khung thanh đã chừa 3 mỗi phía cho vạch mốc, nên hai dòng vẫn cách nhau 12. **Đổi 02/01/2027 (chủ dự án yêu cầu):** mỗi chất hay nhóm là một khối (tên, thanh, dòng dạng, phần gập mở) và các khối phân cách bằng **nền xen kẽ** trắng, xanh bạc hà rất nhạt (`StripedRows`, màu `stripe` = nửa đường từ nền thẻ tới nền đang chọn); đệm dọc 8. Không cho mỗi chất một màu riêng vì màu trong thẻ đã có nghĩa (thực phẩm, bổ sung, vượt). Ô chưa đạt ở dải ô của nhóm là ô rỗng có viền (`trackOutline`), rãnh của thanh trong danh sách này có viền mảnh cùng màu (`outlined`): màu rãnh cũ chìm trên nền dòng đang mở.
- **Nhãn đỏ "Vượt"** sau tên chất vượt giới hạn là chữ mới duy nhất, theo bảng Thành phần ở trên.
- **Đạm, béo, carb ngoài khoảng:** mũi tên lên, xuống màu chữ phụ thay hổ phách, vì không phải cảnh báo (quyết định 5).
- **Thanh ngày:** nút 36, vùng chạm bằng phần nhìn thấy, đặt liền nhau nên không cần chồng ô chạm. Chuông và » thẳng lề 16. Ngày khác hôm nay chỉ khác màu chữ, không khác độ đậm.
- **Thanh tab nổi:** cao 60, viền mờ thay đổ bóng.
- **Bảng Cảnh báo hôm nay:** tiêu đề mục dùng tiêu đề nhóm chuẩn (trước là kiểu riêng có biểu tượng và màu); đường bổ sung thành thẻ lưu ý hổ phách.
- **Cảnh báo sau khi ghi:** "Sửa", "Thêm hộp" là nút viền nhỏ ở đuôi dòng.
- **Chi tiết chất:** phần đóng góp vào một thẻ, từng lần là dòng con; biểu đồ có lưới ngang, cột bo đầu trên, vạch giới hạn đỏ.
- **Không còn chỗ tự dựng thành phần.** Luật kiểm nay áp cho cả `ui/common`, `ui/core`; chỉ giữ ba chỗ cố ý: ô mẫu màu, họa tiết của thanh tỷ lệ, vạch ngăn ở bảng Tạm dừng.

PR 3 (biểu tượng và các phần còn thiếu của thiết kế, 10/12/2026):
- **Biểu tượng khai một chỗ:** `packages/design_system/lib/src/icons.dart`, đặt tên theo nghĩa. `AppIcons` là nét thường (mũi tên, nút, menu, dấu nhỏ); `AppDuotone` là hai tông (ô biểu tượng, đầu thẻ lưu ý). Màn không dùng thẳng tên của Phosphor; `architecture_rules_test` kiểm.
- **Hai ngoại lệ về kiểu:**
  - dấu cộng và dấu tích trong ô biểu tượng dùng nét thường, vì bản hai tông có nền hình vuông, nằm trong ô thành ô lồng ô;
  - dấu 14 dp trong vòng tròn ở Lần uống hôm nay dùng nét đậm, vì nét thường ở cỡ này quá mảnh.
- **Đuôi dòng vẫn thẳng một cột:** tâm bút chì, ba chấm, ✕, ô chọn trùng tâm mũi tên 16.
- **Buổi tập có biểu tượng đúng môn.** Trước đây cầu lông, quần vợt, bóng bàn, bóng rổ dùng quả bóng đá, còn bóng đá dùng lá cờ; nay có vợt, bóng rổ, bóng đá, cầu thang.
- **"Bỏ lưu" món** dùng dấu trang rỗng: Phosphor không có dấu trang gạch bỏ.
- **Thanh trên dùng chung (`DsAppBar`):** nền không đổi khi cuộn, đáy thanh hiện vạch 1 px viền mờ như khung K1. Các PR trước vẫn đổi nền kiểu Material 3.
- **Làm nốt cho đúng bảng:** vòng quay 24 nét 3, trong nút 16; thông báo nhỏ lề 16, cách thanh tab 8; nút nổi có chữ tròn hết; ô tìm đệm 12, kính lúp màu chữ phụ.
- **Khác bảng, giữ nguyên:**
  - biểu tượng trong nút cách chữ 8 (bảng ghi 4): Flutter đặt cứng khoảng này, chữ 200% mới còn 4;
  - thẻ lịch uống ở tab Bổ sung không có mốc giờ dạng viên thuốc: hai dòng xem trước có tên sản phẩm (07/12/2026) cho biết nhiều hơn;
  - bộ chọn ngày, giờ của Flutter còn vài biểu tượng Material bên trong (mũi tên tháng, bàn phím).
- **Cỡ APK prod arm64:** 74,16 MB, nhỏ hơn trước 0,1 MB. Gói có sáu phông; hai phông app không dùng được rút còn 1 KB.

Sau khi xong đợt (chủ dự án góp ý):
- **Nhắc giờ ở tab Tôi** đổi từ xanh dương sang màu thương hiệu, để mọi ô biểu tượng của tab cùng một màu (10/12/2026). Nút nhắc trong màn đặt lịch vẫn xanh dương như các dòng khác của màn đó.

## Rủi ro

- **Vùng chạm nhỏ hơn (32–36 dp)** khó chạm hơn với ngón tay to. Giữ khoảng cách ít nhất 8 dp giữa hai chỗ chạm cạnh nhau.
- **Thẻ ăn bề ngang.** Danh sách bọc thẻ mất 24 dp (đệm 12 mỗi bên). Ở 320 dp, dòng vi chất và thẻ Nước xuống hàng sớm hơn. Kiểm ở 320 dp chữ 100% và 360 dp chữ 200%; chật thì giá trị xuống dưới tên như hiện nay, không cắt "…".
- **Đổi toàn bộ hình thức:** nhiều test đo cỡ, vị trí phải sửa; ảnh golden phải sinh lại.
- **Thêm thư viện icon:** thêm phụ thuộc và tăng cỡ APK (biểu tượng được lược bớt khi build).

## Ngoài phạm vi

- Icon nhiều màu (Fluent), thẻ lớn ở màn tổng quan (app không có màn này).
- Đổi phông chữ.
- Đổi chữ, số, luồng thao tác, thứ tự nội dung.
- Máy tính bảng.
