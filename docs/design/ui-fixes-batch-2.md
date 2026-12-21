# Thiết kế UX: Đợt sửa lỗi 2 (ngày cũ, dòng đạm béo carb)

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/ui-fixes-batch-2.md](../specs/ui-fixes-batch-2.md)

> Mục 4 (nhấn giữ ›) đã thay ngày 05/12/2026 bằng nút » "Về hôm nay" ([today-alerts-bell](today-alerts-bell.md)); các chỗ nhắc nhấn giữ trong tệp này giữ làm lịch sử.

## Luồng người dùng

```mermaid
flowchart LR
  A[Hôm nay] -- "‹ Ngày trước" --> B[Ngày cũ]
  B -- "nút Sửa" --> C[Bảng Ghi cho ngày cũ]
  B -- "nhấn giữ ›" --> A
  B -- "chạm tiêu đề Hôm nay" --> A
  B -- "› Ngày sau" --> B2[Ngày kế tiếp]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Thanh chọn ngày (tab Hôm nay, Nhật ký) | Hôm nay chữ đậm (mục 1); nhấn giữ › để về hôm nay (mục 4) |
| Tab Hôm nay | Ngày cũ: thẻ Nước uống bỏ mũi tên, không chạm được (mục 2); nút nổi "Sửa" (mục 3); dòng đạm, béo, carb bố cục lại (mục 5, mọi ngày) |
| Tab Nhật ký | Ngày cũ: nút nổi "Sửa" (mục 3) |

## Wireframe

### Tab Hôm nay, ngày cũ (mục 1–4)

```
┌────────────────────────────────────────┐
│ Hôm nay            ( ‹   28/11/2026  › )│  ← chữ mờ, nét thường; nhấn giữ › : về hôm nay
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ (💧)  Nước uống                     │ │  ← không mũi tên, không chạm được
│ │       Đã uống 1.350 ml              │ │
│ └────────────────────────────────────┘ │
│  …                                     │
│                          ┌──────────┐  │
│                          │ ✎  Sửa   │  │  ← nút nổi (icon bút)
│                          └──────────┘  │
└────────────────────────────────────────┘
```

### Tab Hôm nay, hôm nay (như cũ, chữ ngày đậm)

```
│ Hôm nay            ( ‹ **Hôm nay, 1/12** › )│
│ │ (💧)  Nước uống                  ›  │ │  ← chạm mở màn Ghi nước
│                          ┌──────────┐  │
│                          │ +  Ghi   │  │
│                          └──────────┘  │
```

- Nút nổi "Sửa" và "Ghi" làm cùng một việc: mở bảng Ghi 4 ô cho ngày đang xem; bảng giữ tiêu đề "Ghi cho {ngày}". Muốn thêm nước cho ngày cũ thì bấm Sửa rồi chọn Nước.
- **Đổi 21/12/2026:** nút ở ngày cũ là "Ghi bù" với dấu cộng, bảng có tiêu đề "Ghi bù cho {ngày}" ([ux-ra-soat-21-12](ux-ra-soat-21-12.md), mục C).
- Nhấn giữ › khi đang xem ngày cũ: máy rung, app về hôm nay. Chữ ngày thành "Hôm nay, 1/12" (đậm), nút nổi thành "Ghi".
- Đang xem hôm nay, mũi tên › mờ và tắt, nên nhấn giữ không làm gì.
- Nút › không còn hiện bong bóng "Ngày sau" khi nhấn giữ. Trình đọc màn hình vẫn đọc "Ngày sau", kèm gợi ý nhấn giữ "Về ngày hôm nay".

### Thẻ năng lượng: dòng đạm, béo, carb (mục 5)

Hiện nay:

```
Đạm 19% · khoảng 10–35% · trong khoảng
Béo 42% · khoảng 20–35% · cao hơn khoảng          ⓘ
Carb 39% · khoảng 45–65% · thấp hơn khoảng        ⓘ
```

Sau khi sửa (cỡ chữ thường):

```
Năng lượng đến từ
[■■■■■■▨▨▨▨▨▨▨▨▨▨▨▨▨▨⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘]      ← thanh chồng như cũ; bỏ hàng chú giải bên dưới

                       Khuyến nghị              ← tiêu đề cột, chữ nhỏ xám
■ Đạm          19%      10–35%    ✓ Trong khoảng
▨ Béo          42%      20–35%    ↑ Cao hơn
⁘ Carb         39%      45–65%    ↓ Thấp hơn
```

- Cột 1 là ô màu (đúng màu và họa tiết trên thanh) và tên, chữ thường.
- Cột 2 là phần trăm, chữ đậm, căn phải, số đều nét để các số thẳng hàng.
- Cột 3 là khoảng khuyến nghị, chữ nhỏ màu xám.
- Cột 4 là trạng thái:
  - ✓ xanh (`inRange`) với "Trong khoảng", chữ xám;
  - ↑ hoặc ↓ màu hổ phách (`warningBorder`) với "Cao hơn" hoặc "Thấp hơn", chữ màu thường.
- Khoảng cách giữa các dòng 8 dp; không có đường kẻ.

Cỡ chữ lớn (> 130%):

```
■ Đạm                         19%
  Khuyến nghị 10–35% · ✓ Trong khoảng
▨ Béo                         42%
  Khuyến nghị 20–35% · ↑ Cao hơn
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tab Hôm nay, ngày cũ | Thẻ nước "Chưa ghi nước" (như cũ), không mũi tên | — | — | Không có thẻ vượt giới hạn (như cũ) |
| Tab Nhật ký, ngày cũ | Như cũ, nút nổi "Sửa" | — | — | — |
| Thẻ năng lượng | Chưa ăn gì: như cũ (không có thanh và các dòng) | — | — | Ngoài khoảng: ↑/↓ hổ phách, không đỏ |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút nổi, ngày cũ | Sửa (icon bút) |
| Nút nổi, hôm nay | Ghi (icon dấu cộng, như cũ) |
| Gợi ý trợ năng của › | Về ngày hôm nay |
| Tiêu đề cột khoảng | Khuyến nghị |
| Khoảng | 10–35% |
| Trạng thái | Trong khoảng / Cao hơn / Thấp hơn |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không hiện "AMDR")
- [x] Ẩn số calo được tôn trọng (không đụng tới)
- [x] Tối đa 3 lần chạm cho thao tác chính: về hôm nay chỉ cần 1 lần nhấn giữ hoặc 1 lần chạm tiêu đề
- [x] Cỡ chữ 200% (dòng đạm, béo, carb chuyển 2 dòng); vùng chạm nút › giữ như cũ; tương phản AA
- [x] Không dùng màu đỏ cho khoảng khuyến nghị (chỉ giới hạn an toàn mới đỏ)
- [x] Không quảng cáo ở màn cảnh báo
