# Thiết kế UX: Nút chọn "Hôm nay · 7 ngày" cùng hàng tiêu đề vi chất

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrients-7-day-view.md](../specs/nutrients-7-day-view.md) (không đổi: chỉ đổi bố cục, không đổi số, chữ hay hành vi)

Yêu cầu của chủ dự án (10/12/2026):
- Đưa nút chọn "Hôm nay · 7 ngày" lên cùng hàng tiêu đề "Vitamin và khoáng chất" để bớt chiều dọc.
- Ý này lấy từ một tài liệu đại tu giao diện bên ngoài (mục màn Hôm nay); các mục khác của tài liệu đó không làm.
- Bản thử trước đó của người khác đã bỏ; thiết kế này làm lại từ đầu.

Thiết kế này sửa [nutrients-7-day-view](nutrients-7-day-view.md) (đã duyệt): ở đó nút chọn nằm dưới tiêu đề, hết bề ngang.

## Luồng người dùng

Không đổi, như [nutrients-7-day-view](nutrients-7-day-view.md): chạm "7 ngày" xem trung bình, chạm phần ngày để về ngày đang xem.

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, mục "Vitamin và khoáng chất" | Đủ chỗ thì nút chọn nằm cạnh tiêu đề; thiếu chỗ thì ở dưới tiêu đề như hiện nay | Tab Hôm nay | Như hiện nay |

## Wireframe

### Đủ chỗ: nút chọn cạnh tiêu đề

```
Vitamin và          ╭─────────────┬────────────╮
khoáng chất         │ ✓ Hôm nay   │   7 ngày   │
                    ╰─────────────┴────────────╯
[Tất cả] [Có bổ sung] [Dưới mức khuyến nghị] [Vượt …
■ Thực phẩm  ■ Bổ sung
│ Magie                  350 / 420 mg ⌄│
```

- **Vị trí:**
  - tiêu đề bên trái, nút chọn sát lề phải, cách nhau ít nhất 8 dp;
  - hàng cao bằng nút chọn (48 dp), tiêu đề căn giữa theo chiều dọc.
- **Tiêu đề:** một dòng nếu đủ chỗ. Không đủ thì hai dòng, tách ở chỗ cân nhất: "Vitamin và / khoáng chất". Không để "chất" đứng riêng một dòng, không tách giữa từ.
- **Nút chọn giữ một bề rộng** khi đổi chế độ và khi đổi ngày:
  - phần đang chọn có ✓ trước chữ, phần kia chừa sẵn chỗ;
  - chạm đổi chế độ hay ‹ › đổi ngày thì tiêu đề và nút không xê dịch.
- **Nhãn phần ngày:** như hiện nay, "Hôm nay", "Hôm qua" hoặc "{d/m}".
- **Chế độ 7 ngày:** dòng "Trung bình {n} ngày có ghi, …" vẫn nằm ngay dưới hàng này; phần dưới không đổi.

### Thiếu chỗ: như hiện nay

```
Vitamin và khoáng chất
┌────────────────┬────────────────┐
│ ✓ Hôm nay      │     7 ngày     │   ← hết bề ngang
└────────────────┴────────────────┘
[Tất cả] [Có bổ sung] …
```

- Dùng khi tiêu đề đặt cạnh nút chọn phải xuống ba dòng trở lên.
- Chữ lớn mà tiêu đề phải xuống dòng thì cũng tách "Vitamin và / khoáng chất".

### Khi nào cùng hàng

**Quy tắc:** đặt cạnh nút chọn mà tiêu đề không quá hai dòng thì cùng hàng. App đo chữ thật theo phông và cỡ chữ, không đặt ngưỡng cứng theo bề rộng màn.

Đo bằng phông của app (Be Vietnam Pro):

| Màn rộng | Chữ 100% | 115% | 130% | 150–200% |
|---|---|---|---|---|
| 320 dp | dưới | dưới | dưới | dưới |
| 360 dp (máy ảo) | cạnh | dưới | dưới | dưới |
| 393 dp | cạnh | cạnh | dưới | dưới |
| 411 dp (S24) | cạnh | cạnh | dưới | dưới |

- **Bớt chiều dọc:** khoảng 32 dp ở chữ 100% (từ đầu tiêu đề đến đáy nút chọn: 80 → 48 dp), khoảng 28 dp ở chữ 115%.
- **Nút chọn gọn hơn một chút:** ✓ cách chữ 4 dp thay vì 8. Material 3 cũng tự thu khoảng này khi chữ lớn.
  - Nút đủ rộng cho cả hai chế độ: khoảng 214 dp ở chữ 100%.
  - Tiêu đề cần khoảng 101 dp để nằm gọn hai dòng; ở 360 dp chữ 100% còn dư khoảng 5 dp.
  - Giữ ✓ cách 8 dp thì nút rộng 222 dp, và ở 360 dp tiêu đề phải xuống ba dòng.

### Phương án đã cân nhắc, không chọn

- **Nút chọn thấp 32 dp:** vùng chạm dưới 48 dp, trái nguyên tắc.
- **Một thẻ bật tắt "7 ngày" thay cho nút hai phần:**
  - đổi cách thao tác, và khác nút chọn ở Chi tiết chất;
  - hàng vẫn cao 48 dp vì vùng chạm, nên không bớt thêm chỗ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Mục vi chất | Như hiện nay | Như hiện nay | Như hiện nay | Như hiện nay: khung "Cảnh báo hôm nay" và dấu vượt không đổi |

## Nội dung chữ

Không có chữ mới. Tiêu đề, nhãn nút chọn và dòng "Trung bình …" giữ nguyên.

## Kiểm khi làm

- 360 dp và 411 dp, chữ 100%: nút chọn cạnh tiêu đề, cùng tâm dọc; tiêu đề hai dòng "Vitamin và" / "khoáng chất".
- 411 dp chữ 115%: cạnh. 360 dp chữ 115%, 411 dp chữ 130%, 320 dp chữ 100%, 360 dp chữ 200%: dưới, hết bề ngang.
- Đổi chế độ và đổi ngày (hôm qua, ngày khác): nút chọn giữ vị trí và kích thước, tiêu đề không xuống dòng khác.
- Trình đọc màn hình đọc tiêu đề (là tiêu đề) rồi tới nút chọn; phần đang chọn đọc là "đã chọn", ✓ không đọc thêm.
- Kiểm trợ năng của `pumpApp` qua ở mọi trường hợp trên.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không đổi chữ.
- [x] Ẩn số calo được tôn trọng: mục vi chất không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: vẫn một chạm để đổi chế độ.
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA:
  - chữ lớn thì về bố cục hiện nay;
  - nút chọn vẫn cao 48 dp, màu không đổi;
  - phần đang chọn vẫn có ✓, không chỉ dựa vào màu.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.

## Ngoài phạm vi

- Chi tiết chất giữ nút chọn hết bề ngang như hiện nay.
- Các mục khác của tài liệu đại tu (thẻ nhóm, bảng màu, bộ icon, phông, mật độ chạm dưới 48 dp) không làm; lý do ở lần rà ngày 10/12/2026.
