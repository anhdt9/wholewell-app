# Thiết kế UX: Nút chọn "Hôm nay · 7 ngày" cùng hàng tiêu đề vi chất

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrients-7-day-view.md](../specs/nutrients-7-day-view.md) (không đổi: chỉ đổi bố cục, không đổi số, chữ hay hành vi)

Yêu cầu của chủ dự án (10/12/2026):
- Đưa nút chọn "Hôm nay · 7 ngày" lên cùng hàng tiêu đề "Vitamin và khoáng chất" để bớt chiều dọc.
- Tiêu đề chỉ một dòng; nút chọn cùng dòng với tiêu đề; thiếu chỗ thì nút mới xuống dưới.
- Bỏ dấu ✓ trong nút chọn này.
- Ý này lấy từ một tài liệu đại tu giao diện bên ngoài (mục màn Hôm nay); các mục khác của tài liệu đó không làm. Bản thử trước đó của người khác đã bỏ; thiết kế này làm lại từ đầu.

Thiết kế này sửa [nutrients-7-day-view](nutrients-7-day-view.md) (đã duyệt): ở đó nút chọn nằm dưới tiêu đề, hết bề ngang, có ✓.

## Luồng người dùng

Không đổi, như [nutrients-7-day-view](nutrients-7-day-view.md): chạm "7 ngày" xem trung bình, chạm phần ngày để về ngày đang xem.

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, mục "Vitamin và khoáng chất" | Đủ chỗ thì nút chọn nằm cạnh tiêu đề; thiếu chỗ thì ở dưới tiêu đề như hiện nay. Nút chọn bỏ ✓ | Tab Hôm nay | Như hiện nay |

## Wireframe

### Đủ chỗ: nút chọn cạnh tiêu đề

```
Vitamin và khoáng chất   ╭─────────┬────────╮
                         │▓Hôm nay▓│ 7 ngày │   ← ▓ nền tô: phần đang chọn
                         ╰─────────┴────────╯
[Tất cả] [Có bổ sung] [Dưới mức khuyến nghị] [Vượt …
■ Thực phẩm  ■ Bổ sung
│ Magie                  350 / 420 mg ⌄│
```

- **Vị trí:**
  - tiêu đề một dòng bên trái, nút chọn sát lề phải, cách nhau ít nhất 8 dp;
  - hàng cao bằng nút chọn (48 dp), tiêu đề căn giữa theo chiều dọc.
- **Nút chọn:**
  - không có ✓; phần đang chọn tô nền, như nút "Giao diện" ở Tôi và "Lặp lại" ở lịch uống;
  - trình đọc màn hình vẫn đọc phần đang chọn là "đã chọn";
  - rộng vừa chữ: hai phần bằng nhau, theo nhãn dài nhất.
- **Không xê dịch:** nút giữ một bề rộng khi đổi chế độ và khi đổi ngày ("Hôm nay", "Hôm qua", "{d/m}"). Bề rộng tính theo nhãn ngày dài nhất, nên chạm ‹ › hay đổi chế độ không làm nút chuyển chỗ.
- **Chế độ 7 ngày:** dòng "Trung bình {n} ngày có ghi, …" vẫn nằm ngay dưới hàng này; phần dưới không đổi.

### Thiếu chỗ: như hiện nay, chỉ bỏ ✓

```
Vitamin và khoáng chất
┌────────────────┬────────────────┐
│▓▓▓▓ Hôm nay ▓▓▓│     7 ngày     │   ← hết bề ngang
└────────────────┴────────────────┘
[Tất cả] [Có bổ sung] …
```

- Dùng khi tiêu đề một dòng và nút chọn không vừa cùng một hàng.
- Chữ lớn mà tiêu đề phải xuống dòng thì tách "Vitamin và / khoáng chất", không để "chất" đứng riêng một dòng.

### Khi nào cùng hàng

**Quy tắc:** tiêu đề một dòng, 8 dp, rồi nút chọn, mà vừa bề ngang thì cùng hàng. App đo chữ thật theo phông và cỡ chữ, không đặt ngưỡng cứng theo bề rộng màn.

Đo bằng phông của app (Be Vietnam Pro):
- **Chữ 100%:** tiêu đề 190 dp, nút chọn khoảng 172 dp, nên màn phải rộng từ khoảng **402 dp**.
- **Chữ 115%:** màn phải rộng từ khoảng 446 dp.

| Màn rộng | Chữ 100% | 115% trở lên |
|---|---|---|
| 320, 360 dp (máy ảo) | dưới | dưới |
| 393 dp | dưới | dưới |
| 411 dp (S24) | cạnh | dưới |
| Từ khoảng 450 dp (máy gập, máy tính bảng) | cạnh | cạnh khi vừa |

- **Bớt chiều dọc khi cùng hàng:** khoảng 32 dp (từ đầu tiêu đề đến đáy nút chọn: 80 → 48 dp).
- **Máy ảo 360 dp không thấy cùng hàng:** chỉ thấy nút chọn bỏ ✓.

### Phương án đã cân nhắc, không chọn

- **Giữ ✓:** nút rộng khoảng 214–230 dp, màn phải rộng từ khoảng 444 dp mới cùng hàng; S24 (411 dp) không vừa.
- **Tiêu đề hai dòng cạnh nút** (bản nháp trước): chủ dự án muốn tiêu đề một dòng.
- **Nút chọn thấp 32 dp:** vùng chạm dưới 48 dp, trái nguyên tắc.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Mục vi chất | Như hiện nay | Như hiện nay | Như hiện nay | Như hiện nay: khung "Cảnh báo hôm nay" và dấu vượt không đổi |

## Nội dung chữ

Không có chữ mới. Tiêu đề, nhãn nút chọn và dòng "Trung bình …" giữ nguyên.

## Kiểm khi làm

- 411 dp chữ 100%: nút chọn cạnh tiêu đề, cùng tâm dọc; tiêu đề một dòng; hàng cao 48 dp.
- 411 dp chữ 115%, 393 dp, 360 dp, 320 dp chữ 100%, 360 dp chữ 200%: nút chọn dưới tiêu đề, hết bề ngang.
- 360 dp chữ 200%: tiêu đề hai dòng "Vitamin và" / "khoáng chất".
- Đổi chế độ và đổi ngày (hôm qua, ngày khác): nút chọn giữ vị trí, kích thước; bố cục không đổi giữa cạnh và dưới.
- Nút chọn không có ✓; trình đọc màn hình đọc tiêu đề (là tiêu đề) rồi tới nút chọn, phần đang chọn là "đã chọn".
- Kiểm trợ năng của `pumpApp` qua ở mọi trường hợp trên.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không đổi chữ.
- [x] Ẩn số calo được tôn trọng: mục vi chất không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: vẫn một chạm để đổi chế độ.
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:
  - chữ lớn thì nút chọn ở dưới, hết bề ngang;
  - nút vẫn cao 48 dp, màu không đổi.
- [x] Không chỉ dùng màu: phần đang chọn tô nền đặc, phần kia chỉ có viền (như "Giao diện" ở Tôi); trình đọc màn hình đọc "đã chọn". Đây là ngoại lệ của quy ước "`SegmentedButton` có dấu chọn" trong [ui-dong-bo](ui-dong-bo.md), chủ dự án chọn ngày 10/12/2026.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.

## Ngoài phạm vi

- Chi tiết chất giữ nút chọn hết bề ngang, có ✓, như hiện nay.
- Các mục khác của tài liệu đại tu (thẻ nhóm, bảng màu, bộ icon, phông, mật độ chạm dưới 48 dp) không làm; lý do ở lần rà ngày 10/12/2026.
