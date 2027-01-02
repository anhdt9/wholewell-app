# Thiết kế UX: Xem lại lịch uống

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/dose-adherence.md](../specs/dose-adherence.md)

## Luồng người dùng

```mermaid
flowchart LR
  B[Tab Bổ sung] -- 'Xem lại lịch uống' --> R[Xem lại lịch uống, 7 ngày]
  TT[Thời gian biểu] -- 'Xem lại lịch uống' --> R
  R -- chọn 30 ngày --> R30[Xem lại lịch uống, 30 ngày]
  R -- chạm ô chưa đánh dấu --> U[Lần chưa đánh dấu của ngày đó]
  U -- đánh dấu xong, quay lại --> R
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Bổ sung (đổi) | Thêm dòng "Xem lại lịch uống" | Thanh tab | Xem lại lịch uống |
| Thời gian biểu (đổi) | Thêm dòng "Xem lại lịch uống" | Tab Bổ sung | Xem lại lịch uống |
| Xem lại lịch uống (mới) | Số lần đã uống, bỏ qua, chưa đánh dấu theo lịch | Hai chỗ trên | Lần chưa đánh dấu (có sẵn) |

## Wireframe

### Xem lại lịch uống, 7 ngày

```
┌───────────────────────────────────────┐
│ ‹  Xem lại lịch uống                  │
├───────────────────────────────────────┤
│ ┌─────────────────┬─────────────────┐ │
│ │     7 ngày      │     30 ngày     │ │
│ └─────────────────┴─────────────────┘ │
│ 4/12–10/12 · tính tới hôm qua         │  ← chữ phụ
│                                       │
│ Đã uống 31 / 35 lần đến hạn (89%)     │  ← chữ lớn
│ Bỏ qua 2 · Chưa đánh dấu 2            │
│ Ngoài lịch: 3 lần                     │  ← chỉ khi có
│ Hôm nay: 2 / 4 lần đã đánh dấu        │
│                                       │
│ Theo lịch                             │  ← SectionHeader
│ ┌───────────────────────────────────┐ │
│ │ 08:00  Viên tổng hợp              │ │
│ │ Đã uống 7 · Bỏ qua 0 · Chưa 0     │ │
│ │ T2 T3 T4 T5 T6 T7 CN              │ │
│ │ ●  ●  ●  ●  ●  ●  ●               │ │  ← lưới ngày (DayStatusGrid)
│ ├───────────────────────────────────┤ │
│ │ 22:00  Magie                      │ │
│ │ Đã uống 4 · Bỏ qua 1 · Chưa 2     │ │
│ │ T2 T3 T4 T5 T6 T7 CN              │ │
│ │ ●  ●  ✕  ○  ●  ○  ●               │ │  ← ○ chạm được
│ ├───────────────────────────────────┤ │
│ │ Không giờ cố định  Omega-3        │ │
│ │ Đã uống 3 · Bỏ qua 1 · Chưa 0     │ │
│ │ T2 T3 T4 T5 T6 T7 CN              │ │
│ │ ●  ·  ●  ·  ●  ✕  ·               │ │  ← · ngày không đến hạn (lịch theo thứ)
│ └───────────────────────────────────┘ │
│ ● Đã uống  ✕ Bỏ qua  ○ Chưa đánh dấu  │
│ · Không đến hạn                       │  ← Legend
└───────────────────────────────────────┘
```

- **Nút chọn** "7 ngày · 30 ngày"; mặc định 7 ngày; nhớ khi app còn mở.
- **Khoảng** luôn kết thúc ở hôm qua. Dòng "Hôm nay: {x} / {y} lần đã đánh dấu" tách riêng (không tính vào tỷ lệ).
- **Phần đầu:** tỷ lệ "đã uống / đến hạn"; chữ màu thường, không đổi màu theo tỷ lệ (không đỏ, không xanh).
- **Theo lịch:** một khối cho mỗi lịch, sắp theo giờ; lịch "Không có giờ cố định" ở cuối. Lịch của cùng sản phẩm cùng giờ (do sửa lịch) gộp một khối. Khối nhiều sản phẩm cùng giờ thì mỗi sản phẩm một khối (đếm theo sản phẩm).
- **Giờ nào hay bị sót:** đọc từ các khối đã sắp theo giờ; không có mục riêng theo khung giờ.
- **Lưới ngày** (thành phần mới `DayStatusGrid` trong `packages/design_system`): mỗi ô một ngày, bốn trạng thái phân biệt bằng hình: ● đã uống, ✕ bỏ qua, ○ chưa đánh dấu, · không đến hạn. Màu chỉ phụ (đã uống dùng màu chính, còn lại màu chữ phụ); không dùng màu đỏ.
- **Ô ○ màu hổ phách** (nền nhạt, viền; chủ dự án yêu cầu 02/01/2027) để thấy ngay chỗ quên đánh dấu.
- **Chạm ô ○:** mở "Lần chưa đánh dấu" của ngày đó (màn có sẵn). Ô khác không chạm được.
- **Lịch đã kết thúc trong khoảng:** khối ghi thêm "Đã kết thúc {d/m}"; ô sau ngày kết thúc là ·.
- **Tạm dừng:** ô các ngày tạm dừng là ·; khối ghi "Tạm dừng {d/m}–{d/m}" (hoặc "Đang tạm dừng").

### Xem lại lịch uống, 30 ngày

```
│ ┌─────────────────┬─────────────────┐ │
│ │     7 ngày      │    30 ngày      │ │
│ └─────────────────┴─────────────────┘ │
│ 10/11–9/12 · tính tới hôm qua         │
│ Đã uống 128 / 140 lần đến hạn (91%)   │
│ …                                     │
│ │ 22:00  Magie                      │ │
│ │ Đã uống 25 · Bỏ qua 2 · Chưa 3    │ │
│ │ T2 T3 T4 T5 T6 T7 CN              │ │
│ │       ●  ●  ●  ●  ●   ← tuần 1    │ │
│ │ ●  ●  ✕  ○  ●  ●  ●               │ │
│ │ ●  ●  ●  ●  ○  ●  ●               │ │
│ │ ●  ●  ●  ✕  ●  ●  ○               │ │
│ │ ●  ●  ●  ●  ●  ●     ← tới hôm qua│ │
```

- Lưới 30 ngày xếp theo tuần (cột là thứ), như lịch tháng; ô trước ngày đầu và sau hôm qua để trống.

### Lối vào ở tab Bổ sung và Thời gian biểu

```
│ │ Xem lại lịch uống                 › │  ← ListRow, cuối phần lịch
```

- Chỉ hiện khi có ít nhất một lịch (kể cả đã kết thúc trong 30 ngày qua).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Xem lại lịch uống | Không có lịch nào đến hạn trong khoảng: `EmptyState` "Chưa có lịch uống nào trong {7/30} ngày qua." | `DelayedProgress` khi đọc | `ErrorState` "Chưa đọc được lịch uống." + "Thử lại" | Không có cảnh báo trên màn này |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Lối vào | Xem lại lịch uống |
| Tiêu đề màn | Xem lại lịch uống |
| Nút chọn | 7 ngày · 30 ngày |
| Dòng khoảng | {d/m}–{d/m} · tính tới hôm qua |
| Tổng | Đã uống {a} / {n} lần đến hạn ({p}%) |
| Dòng phụ | Bỏ qua {b} · Chưa đánh dấu {c} |
| Ngoài lịch | Ngoài lịch: {k} lần |
| Hôm nay | Hôm nay: {x} / {y} lần đã đánh dấu |
| Tiêu đề mục | Theo lịch |
| Khối lịch, giờ | {HH:mm} · Không có giờ cố định (chuỗi có sẵn) |
| Khối lịch, số | Đã uống {a} · Bỏ qua {b} · Chưa {c} |
| Khối lịch, kết thúc | Đã kết thúc {d/m} |
| Khối lịch, tạm dừng | Tạm dừng {d/m}–{d/m} · Đang tạm dừng |
| Chú giải | Đã uống · Bỏ qua · Chưa đánh dấu · Không đến hạn |
| Trống | Chưa có lịch uống nào trong {7/30} ngày qua. |
| Lỗi | Chưa đọc được lịch uống. · Thử lại |
| Trình đọc màn hình, ô | {thứ} {d/m}: đã uống · bỏ qua · chưa đánh dấu, chạm để đánh dấu · không đến hạn |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ số đếm; không "tốt", "kém", không chuỗi ngày, không huy hiệu; tỷ lệ không đổi màu.
- [x] Ẩn số calo được tôn trọng: không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: Bổ sung → Xem lại lịch uống (1 chạm); đánh dấu lần bị sót thêm 1–2 chạm.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: ô lưới 32 dp; 7 cột × 32 dp vừa 360 dp; ở chữ 200% nhãn thứ thu thành một chữ cái ("2", "3", … "C") nếu không vừa.
- [x] Không chỉ dùng màu: bốn trạng thái khác hình.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
