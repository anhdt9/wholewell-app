# Thiết kế UX: Tiêu đề "Vi chất" và nút chọn "Hôm nay · 7 ngày" cùng hàng

Trạng thái: Đã duyệt (chủ dự án 10/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrients-7-day-view.md](../specs/nutrients-7-day-view.md) (không đổi: chỉ đổi bố cục và chữ tiêu đề, không đổi số hay hành vi)

Yêu cầu của chủ dự án (10/12/2026):
- Đưa nút chọn "Hôm nay · 7 ngày" lên cùng hàng tiêu đề mục vi chất ở Hôm nay để bớt chiều dọc.
- Tiêu đề chỉ một dòng; nút chọn cùng dòng với tiêu đề; thiếu chỗ thì nút mới xuống dưới.
- Bỏ dấu ✓ trong nút chọn này.
- Đổi tiêu đề "Vitamin và khoáng chất" thành "Vi chất" cho ngắn. App đã dùng chữ "vi chất" ở câu giới thiệu đầu app, "Thêm vi chất", "Không có vi chất nào thuộc mục lọc này".
- Ý đưa nút lên cùng hàng lấy từ một tài liệu đại tu giao diện bên ngoài (mục màn Hôm nay); các mục khác của tài liệu đó không làm. Bản thử trước đó của người khác đã bỏ; thiết kế này làm lại từ đầu.

Thiết kế này sửa [nutrients-7-day-view](nutrients-7-day-view.md) (đã duyệt): ở đó tiêu đề là "Vitamin và khoáng chất", nút chọn nằm dưới tiêu đề, hết bề ngang, có ✓.

## Luồng người dùng

Không đổi, như [nutrients-7-day-view](nutrients-7-day-view.md): chạm "7 ngày" xem trung bình, chạm phần ngày để về ngày đang xem.

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, mục vi chất | Tiêu đề "Vi chất". Đủ chỗ thì nút chọn nằm cạnh tiêu đề; thiếu chỗ thì ở dưới như hiện nay. Nút chọn bỏ ✓ | Tab Hôm nay | Như hiện nay |

## Wireframe

### Đủ chỗ: nút chọn cạnh tiêu đề (hầu hết máy)

```
Vi chất                     ╭─────────┬────────╮
                            │▓Hôm nay▓│ 7 ngày │   ← ▓ nền tô: phần đang chọn
                            ╰─────────┴────────╯
[Tất cả] [Có bổ sung] [Dưới mức khuyến nghị] [Vượt …
■ Thực phẩm  ■ Bổ sung
│ Magie                  350 / 420 mg ⌄│
```

- **Vị trí:**
  - tiêu đề một dòng bên trái, nút chọn sát lề phải;
  - hàng cao bằng nút chọn (48 dp), tiêu đề căn giữa theo chiều dọc.
- **Nút chọn:**
  - không có ✓; phần đang chọn tô nền, như nút "Giao diện" ở Tôi và "Lặp lại" ở lịch uống;
  - trình đọc màn hình vẫn đọc phần đang chọn là "đã chọn";
  - rộng vừa chữ: hai phần bằng nhau, theo nhãn dài nhất.
- **Không xê dịch:** nút giữ một bề rộng khi đổi chế độ và khi đổi ngày ("Hôm nay", "Hôm qua", "{d/m}"). Bề rộng tính theo nhãn ngày dài nhất, nên chạm ‹ › hay đổi chế độ không làm nút chuyển chỗ hay xuống dòng.
- **Chế độ 7 ngày:** dòng "Trung bình {n} ngày có ghi, …" vẫn nằm ngay dưới hàng này; phần dưới không đổi.

### Thiếu chỗ: như hiện nay, chỉ bỏ ✓ (chữ rất lớn)

```
Vi chất
┌────────────────┬────────────────┐
│▓▓▓▓ Hôm nay ▓▓▓│     7 ngày     │   ← hết bề ngang
└────────────────┴────────────────┘
[Tất cả] [Có bổ sung] …
```

### Khi nào cùng hàng

**Quy tắc:** tiêu đề một dòng, khoảng cách 8 dp, rồi nút chọn, mà vừa bề ngang thì cùng hàng. App đo chữ thật theo phông và cỡ chữ, không đặt ngưỡng cứng theo bề rộng màn.

Đo bằng phông của app (Be Vietnam Pro):

| Cỡ chữ | Tiêu đề | Nút chọn | Màn phải rộng từ |
|---|---|---|---|
| 100% | 57 dp | 172 dp | 269 dp |
| 115% | 65 dp | 188 dp | 293 dp |
| 130% | 74 dp | 204 dp | 317 dp |
| 150% | 85 dp | 225 dp | 350 dp |
| 200% | 113 dp | 278 dp | 431 dp |

Kết quả theo máy:
- **Máy ảo 360 dp và S24 411 dp:** cùng hàng tới chữ 150%; chữ 200% thì xuống dưới.
- **Màn 320 dp:** cùng hàng tới chữ 130%.
- **Bớt chiều dọc:** khoảng 32 dp ở chữ 100% (từ đầu tiêu đề đến đáy nút chọn: 80 → 48 dp); chữ lớn bớt nhiều hơn.

### Phương án đã cân nhắc, không chọn

- **Giữ tiêu đề "Vitamin và khoáng chất" (190 dp ở chữ 100%):** chỉ S24 ở chữ 100% mới cùng hàng. "Vitamin, khoáng chất" (172 dp) cũng vậy.
- **Giữ ✓:** nút rộng khoảng 214–230 dp.
- **Tiêu đề hai dòng cạnh nút:** chủ dự án muốn tiêu đề một dòng.
- **Nút chọn thấp 32 dp:** vùng chạm dưới 48 dp, trái nguyên tắc.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Mục vi chất | Như hiện nay | Như hiện nay | Như hiện nay | Như hiện nay: khung "Cảnh báo hôm nay" và dấu vượt không đổi |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề mục ở Hôm nay | Vi chất (trước là "Vitamin và khoáng chất") |
| Nút chọn, dòng "Trung bình …", bộ lọc | Như hiện nay |

## Kiểm khi làm

- **Cùng hàng:** 360 dp chữ 100% và 150%, 411 dp chữ 100%, 320 dp chữ 115%.
  - Tiêu đề một dòng, nút chọn sát lề phải, cùng tâm dọc; hàng cao 48 dp.
- **Xuống dưới, hết bề ngang:** 360 dp chữ 200%, 320 dp chữ 150%.
- **Đổi chế độ, đổi ngày** (hôm qua, ngày khác): nút chọn giữ vị trí và kích thước; bố cục không đổi giữa cạnh và dưới.
- **Trình đọc màn hình:**
  - nút chọn không có ✓;
  - đọc tiêu đề (là tiêu đề) rồi tới nút chọn; phần đang chọn đọc là "đã chọn".
- **Trợ năng:** kiểm của `pumpApp` qua ở mọi trường hợp trên.
- **Test cũ:** test nào tìm chữ "Vitamin và khoáng chất" thì đổi sang "Vi chất".

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: "Vi chất" là chữ thường ngày, app đã dùng.
- [x] Ẩn số calo được tôn trọng: mục vi chất không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: vẫn một chạm để đổi chế độ.
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:
  - chữ 200% thì nút chọn ở dưới, hết bề ngang;
  - nút vẫn cao 48 dp, màu không đổi.
- [x] Không chỉ dùng màu: phần đang chọn tô nền đặc, phần kia chỉ có viền (như "Giao diện" ở Tôi); trình đọc màn hình đọc "đã chọn". Đây là ngoại lệ của quy ước "`SegmentedButton` có dấu chọn" trong [ui-dong-bo](ui-dong-bo.md), chủ dự án chọn ngày 10/12/2026.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.

## Ngoài phạm vi

- Chi tiết chất giữ nút chọn hết bề ngang, có ✓, như hiện nay.
- Các mục khác của tài liệu đại tu (thẻ nhóm, bảng màu, bộ icon, phông, mật độ chạm dưới 48 dp) không làm; lý do ở lần rà ngày 10/12/2026.

## Điều chỉnh khi làm

1. **Trình đọc màn hình đọc riêng tiêu đề.** Trước đây (đã có trên `main`), cả mục là một mục danh sách. Vì vậy trình đọc màn hình gộp tiêu đề với chữ chú thích bên dưới thành một tiêu đề: "Vitamin và khoáng chất, Thực phẩm, Bổ sung". Nay tiêu đề có nút ngữ nghĩa riêng, chỉ đọc "Vi chất".
2. **Bố cục dùng widget chung `BesideOrBelow`** (`app/lib/ui/core/`). Widget đo bề rộng tự nhiên của tiêu đề và nút chọn ngay lúc dựng, nên đổi phông, cỡ chữ hay nhãn vẫn đúng quy tắc.
3. **Nhãn phần ngày giữ chỗ** bằng nhãn dài nhất trong "Hôm nay" và "Hôm qua", đo bằng kiểu chữ của nút. Nhãn "{d/m}" ngắn hơn nên nằm giữa phần đó.
4. **Test cùng hàng ở 320 dp dùng chữ 115%**, không dùng 130%. Ở chữ 130% chỉ dư 2 dp, test dễ hỏng vì lệch nhỏ; quy tắc đo vẫn cho cùng hàng ở 130%.
