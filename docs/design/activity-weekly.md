# Thiết kế UX: Vận động theo tuần

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/activity-weekly.md](../specs/activity-weekly.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay: thẻ Vận động tuần này] -- chạm --> A[Màn Vận động]
  D[Tôi → Hiển thị] -- công tắc 'Vận động tuần này' --> T
  A -- chạm một buổi tập --> E[Sửa buổi tập, có sẵn]
  A -- chạm một tuần trước --> A2[Màn Vận động, mở rộng tuần đó]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay (đổi) | Thẻ "Vận động tuần này" (khi bật), đặt dưới thẻ Năng lượng | Tab Hôm nay | Màn Vận động |
| Hiển thị (đổi) | Thêm công tắc "Vận động tuần này" vào nhóm "Thẻ ở màn Hôm nay" | Tôi | — |
| Vận động (mới) | Tuần này và 4 tuần trước | Thẻ ở Hôm nay | Sửa buổi tập |

## Wireframe

### Thẻ "Vận động tuần này" ở Hôm nay

```
┌───────────────────────────────────────┐
│ Vận động tuần này · 8/12–14/12      › │  ← tiêu đề thẻ, chạm cả thẻ mở màn
│ 120 phút vận động vừa (tương đương)   │
│ ▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░│░░░░░░░░░░░░░│     │  ← RangeProgressBar: vạch 150 và 300
│ 0              150           300      │
│ Tập tăng cơ 1 / 2 ngày                │
└───────────────────────────────────────┘
```

- **Thanh** (thành phần mới `RangeProgressBar` trong `packages/design_system`): phần đã đạt tô màu chính; hai vạch ở mức dưới và mức trên của khoảng khuyến nghị (đọc từ gói), có nhãn số dưới vạch. Thang đo tới 1,2 lần mức trên; vượt thang thì thanh đầy và số vẫn đúng.
- Không đổi màu thanh khi chưa tới 150 hay đã quá 300 (không xanh, không đỏ).
- **Chưa có buổi tập tuần này:** thay thanh bằng dòng "Chưa ghi buổi tập nào tuần này." (thẻ vẫn hiện để người dùng biết chỗ này).
- **Tuần** là thứ hai tới chủ nhật; sáng thứ hai thẻ về 0.

### Màn Vận động

```
┌───────────────────────────────────────┐
│ ‹  Vận động                           │
├───────────────────────────────────────┤
│ Tuần này · 8/12–14/12                 │  ← SectionHeader
│ 120 phút vận động vừa (tương đương)   │  ← BigNumber
│ ▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░│░░░░░░░░░░░░░│     │
│ 0              150           300      │
│ Vừa 60 phút · Mạnh 30 phút            │
│ Tập tăng cơ 1 / 2 ngày                │
│                                       │
│ Mức khuyến nghị cho người lớn: 150–300│
│ phút vận động vừa mỗi tuần, hoặc      │
│ 75–150 phút vận động mạnh. 1 phút     │
│ mạnh tính bằng 2 phút vừa. Tập tăng cơ│
│ từ 2 ngày mỗi tuần.                   │  ← SectionNote
│                                       │
│ Buổi tập tuần này                     │
│ │ T2 8/12  Chạy bộ · 30 phút · mạnh › │  ← chạm mở Sửa buổi tập (có sẵn)
│ │ T4 10/12 Đạp xe · 60 phút · vừa   › │
│ │ T5 11/12 Tập tạ · 40 phút · tăng  › │
│ │          cơ                         │
│                                       │
│ 4 tuần trước                          │  ← SectionHeader
│ │ 1/12–7/12      210 phút · tăng cơ 2│
│ │ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░│░░░░░░░░░│   │  ← RangeProgressBar nhỏ, không nhãn số
│ │ 24/11–30/11     90 phút · tăng cơ 0│
│ │ ▓▓▓▓▓▓▓▓░░░░░░░░░░░│░░░░░░░░░░│    │
│ │ 17/11–23/11    160 phút · tăng cơ 1│
│ │ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░│░░░░░░░░░░│    │
│ │ 10/11–16/11      0 phút · tăng cơ 0│
│ │ (không có buổi tập)                 │
└───────────────────────────────────────┘
```

- **Chạm một tuần trước:** mở rộng ngay tại chỗ danh sách buổi tập của tuần đó (`ExpandRow`), không sang màn khác.
- **Mức gắng sức** mỗi buổi: "nhẹ", "vừa", "mạnh"; buổi tập tăng cơ ghi thêm "tăng cơ". Buổi nhẹ ghi "nhẹ · không tính vào phút".
- **Câu mức khuyến nghị:** số lấy từ gói dữ liệu. Trước khi code, đối chiếu câu gốc của Physical Activity Guidelines bằng Claude in Chrome và ghi ngày tra (đặc tả, mục Nguồn). Chế độ thận trọng: dòng nhắc chung ở đầu màn và thẻ, như các màn khác.
- **Không có** nút "Ghi buổi tập" riêng trên màn (ghi bằng nút Ghi như hiện nay), không có câu khuyên tập thêm.

### Hiển thị: công tắc mới

```
│ Thẻ ở màn Hôm nay                     │
│ │ Bạn có biết                   [on] │
│ │ Nước uống                     [on] │
│ │ Năng lượng                    [on] │
│ │ Vận động tuần này            [off] │  ← mới
│ │ Phút vận động vừa trong tuần và số  │
│ │ ngày tập tăng cơ.                   │
│ │ Lần uống sắp tới              [on] │
```

- Mặc định: tắt với người đã cài; bật với người cài mới (đặc tả, câu hỏi 2).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ ở Hôm nay | Chưa có buổi tập tuần này: dòng "Chưa ghi buổi tập nào tuần này." | Không có vòng xoay: dùng dữ liệu đã theo dõi; lần đầu đọc thì thẻ hiện khung trống giữ chỗ | Đọc lỗi: thẻ ẩn, lỗi ghi vào nhật ký lỗi (không làm hỏng Hôm nay) | Không có |
| Màn Vận động | Chưa từng ghi buổi tập: `EmptyState` "Chưa có buổi tập nào. Ghi buổi tập bằng nút Ghi." | `DelayedProgress` | `ErrorState` "Chưa đọc được buổi tập." + "Thử lại" | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề thẻ | Vận động tuần này · {d/m}–{d/m} |
| Số chính | {x} phút vận động vừa (tương đương) |
| Nhãn vạch | 0 · {mức dưới} · {mức trên} |
| Tăng cơ | Tập tăng cơ {k} / {mục tiêu} ngày |
| Thẻ trống | Chưa ghi buổi tập nào tuần này. |
| Tiêu đề màn | Vận động |
| Tuần này | Tuần này · {d/m}–{d/m} |
| Chi tiết phút | Vừa {a} phút · Mạnh {b} phút |
| Câu mức khuyến nghị | Mức khuyến nghị cho người lớn: {150}–{300} phút vận động vừa mỗi tuần, hoặc {75}–{150} phút vận động mạnh, hoặc kết hợp hai mức tương đương. 1 phút mạnh tính bằng 2 phút vừa. Tập tăng cơ từ {2} ngày mỗi tuần. (đã đối chiếu 12/12/2026, xem đặc tả, mục Nguồn; thêm "hoặc kết hợp hai mức tương đương" theo câu gốc) |
| Danh sách buổi | Buổi tập tuần này · {thứ} {d/m}  {hoạt động} · {n} phút · {nhẹ/vừa/mạnh}{ · tăng cơ} |
| Buổi nhẹ | nhẹ · không tính vào phút |
| Tuần trước | 4 tuần trước · {d/m}–{d/m}  {x} phút · tăng cơ {k} · (không có buổi tập) |
| Công tắc | Vận động tuần này · Phút vận động vừa trong tuần và số ngày tập tăng cơ. |
| Trống màn | Chưa có buổi tập nào. Ghi buổi tập bằng nút Ghi. |
| Lỗi | Chưa đọc được buổi tập. · Thử lại |
| Trình đọc màn hình, thanh | {x} phút vận động vừa tương đương, mức khuyến nghị {150} đến {300} phút mỗi tuần |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: "mức khuyến nghị"; không khuyên tập thêm, không giáo án; thanh không đổi màu theo kết quả.
- [x] Ẩn số calo được tôn trọng: thẻ và màn không có calo (calo buổi tập vẫn chỉ ở chỗ hiện nay).
- [x] Tối đa 3 lần chạm cho thao tác chính: xem tuần này là 0 chạm (thẻ ở Hôm nay), màn chi tiết 1 chạm.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: nhãn vạch ẩn khi không vừa ở chữ 200% (số vẫn có trong câu mức khuyến nghị và trình đọc màn hình).
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
