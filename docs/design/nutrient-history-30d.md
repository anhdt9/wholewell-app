# Thiết kế UX: Lịch sử 30 ngày của từng chất

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/nutrient-history-30d.md](../specs/nutrient-history-30d.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay / danh sách vi chất] -- chạm một chất --> D[Chi tiết chất, chế độ ngày]
  D -- chọn 30 ngày --> H[Chi tiết chất, chế độ 30 ngày]
  H -- chạm một cột --> C[Đóng góp của ngày đó, ngay dưới biểu đồ]
  H -- chạm một dòng 'Ngày vượt giới hạn' --> C
  H -- chọn ngày hoặc 7 ngày --> D
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Chi tiết chất | Nút chọn có ba phần: "{ngày} · 7 ngày · 30 ngày"; thêm chế độ 30 ngày | Như hiện nay | Như hiện nay |

Không có màn mới.

## Wireframe

### Chi tiết chất, chế độ 30 ngày (chất có giới hạn tính mọi nguồn, ví dụ kẽm)

```
┌──────────────────────────────────────┐
│ ‹  Kẽm                               │
├──────────────────────────────────────┤
│ ┌──────────┬──────────┬──────────┐   │
│ │ Hôm nay  │  7 ngày  │ 30 ngày  │   │  ← nút chọn ba phần
│ └──────────┴──────────┴──────────┘   │
│ Trung bình 21 ngày có ghi,           │
│ 11/11–10/12                          │  ← chữ phụ
│                                      │
│ 13,4 mg/ngày                         │  ← BigNumber
│ 122% mức khuyến nghị 11 mg           │
│ Vượt giới hạn an toàn 4 ngày         │  ← chữ màu cảnh báo + biểu tượng ⚠
│                                      │
│  mg                                  │
│ 60┤            ⚠       ⚠             │
│   │- - - - - - █ - - - █ - - - - - - │  ← vạch giới hạn 40 (gạch đứt)
│ 40┤            █       █   ▄         │
│   │  ▄   ▄ ▄   █ ▄ ▄   █ ▄ █ ▄  ▄    │
│ 11┤──█───█─█───█─█─█───█─█─█─█──█──  │  ← vạch mục tiêu 11 (liền)
│   │  █ ▄ █ █ ▄ █ █ █ ▄ █ █ █ █  █    │
│   └┬──────────┬──────────┬────────┬─ │
│   11/11     21/11      1/12     10/12│
│ ● Thực phẩm  ● Bổ sung               │
│ ━ Mức khuyến nghị  ┅ Giới hạn an toàn│  ← Legend
│                                      │
│ Ngày vượt giới hạn an toàn           │  ← SectionHeader
│ │ 3/12   52 / 40 mg · vượt 30%      │  ← ListRow, chạm chọn ngày
│ │ 7/12   48 / 40 mg · vượt 20%      │
│ │ …                                  │
│                                      │
│ Đóng góp 7/12                        │  ← chỉ hiện sau khi chạm một cột
│ │ Viên kẽm 25 mg    bổ sung · tính… │  ← dùng lại phần đóng góp hiện có
│ │ …                                  │
│                                      │
│ Tính vào giới hạn an toàn            │  ← phần phạm vi giới hạn như hiện nay
│ Tính mọi nguồn (thực phẩm, …).       │
└──────────────────────────────────────┘
```

- **Biểu đồ cột theo ngày** (thành phần mới `DailyBarChart` trong `packages/design_system/lib/src/data_viz.dart`):
  - 30 cột, mỗi cột một ngày, cột cuối là ngày đang xem. Cột chia hai màu thực phẩm và bổ sung, cùng màu với thanh tiến độ hiện nay.
  - Ngày không ghi: không có cột, để khoảng trống (không vẽ cột 0).
  - Vạch mục tiêu: đường liền. Vạch giới hạn: đường gạch đứt. Hai vạch có nhãn số ở trục trái.
  - Ngày vượt giới hạn: cột có dấu ⚠ ở đỉnh. Không chỉ dựa vào màu.
  - Trục dưới chỉ ghi 4 mốc ngày (đầu, hai mốc giữa, cuối) để không chật ở 360 dp.
  - Chiều cao biểu đồ cố định 160 dp; cột cao hơn khung thì bị cắt ở đỉnh và có dấu ▲ (giữ thang đo đọc được khi một ngày rất cao).
- **Chạm một cột:** cột được chọn đổi viền; phần "Đóng góp {d/m}" hiện dưới danh sách ngày vượt, cuộn tới phần đó. Chạm lại cột đó để bỏ chọn. Mặc định chưa chọn cột nào.
- **Danh sách "Ngày vượt giới hạn an toàn":** chỉ hiện khi có ngày vượt; mới nhất ở trên; chạm một dòng thì chọn cột của ngày đó và cuộn tới "Đóng góp {d/m}" (không rời màn).
- **Không có câu nhận xét** nào về xu hướng.

### Chất có phạm vi giới hạn hẹp (ví dụ magie: chỉ tính bổ sung)

```
│ Trung bình 21 ngày có ghi, 11/11–10/12│
│ 380 mg/ngày                           │
│ 90% mức khuyến nghị 420 mg            │
│ Vượt giới hạn an toàn 2 ngày          │
│                                       │
│ Tổng mọi nguồn                        │  ← biểu đồ 1: không có vạch giới hạn
│ [biểu đồ cột hai màu, vạch mục tiêu]  │
│                                       │
│ Phần tính vào giới hạn an toàn        │  ← biểu đồ 2: chỉ phần tính giới hạn
│ Chỉ tính bổ sung bạn ghi, không tính  │
│ thức ăn.                              │  ← dùng lại chữ phạm vi hiện có
│ [biểu đồ cột một màu, vạch giới hạn]  │
```

- Áp dụng cho magie, vitamin A (chỉ retinol), folate (chỉ axit folic), niacin và vitamin E (chỉ bổ sung và thực phẩm tăng cường).
- Biểu đồ 2 cao 120 dp, cùng trục ngày với biểu đồ 1; chạm cột ở biểu đồ nào cũng chọn cùng ngày.

### Chất không có giới hạn an toàn (ví dụ vitamin K)

- Một biểu đồ, chỉ vạch mục tiêu; không có dòng "Vượt giới hạn…" và không có danh sách ngày vượt.

### Natri

- Không có vạch mục tiêu, chỉ vạch giới hạn 2.300 mg; chữ phần trăm mục tiêu không hiện (như chế độ ngày hiện nay).

### Không có ngày nào có ghi trong 30 ngày

```
│ ┌──────────┬──────────┬──────────┐ │
│ │ Hôm nay  │  7 ngày  │ 30 ngày  │ │
│ └──────────┴──────────┴──────────┘ │
│ Chưa có ngày nào có ghi,            │
│ 11/11–10/12                         │
│ Mức khuyến nghị 11 mg               │
│ Giới hạn an toàn 40 mg              │
```

- Không vẽ biểu đồ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chi tiết chất, 30 ngày | Không ngày nào có ghi: chỉ chuẩn, không biểu đồ. Có ngày ghi nhưng chất này bằng 0 mọi ngày: biểu đồ có cột 0 ở ngày có ghi (khác ngày không ghi) | Đọc 30 ngày: `DelayedProgress` ở chỗ biểu đồ (chỉ hiện nếu quá 300 ms); nút chọn vẫn bấm được | `ErrorState` "Chưa đọc được nhật ký 30 ngày." + "Thử lại"; chế độ ngày và 7 ngày vẫn dùng được | Dòng "Vượt giới hạn an toàn {k} ngày", dấu ⚠ trên cột, danh sách ngày vượt. Chế độ thận trọng: dòng nhắc chung ở đầu như hiện nay |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút chọn, phần thứ ba | 30 ngày |
| Dòng dưới nút chọn | Trung bình {n} ngày có ghi, {d/m}–{d/m} |
| Dòng dưới nút chọn, không có ngày ghi | Chưa có ngày nào có ghi, {d/m}–{d/m} |
| Số vượt | Vượt giới hạn an toàn {k} ngày |
| Chú giải | Thực phẩm · Bổ sung · Mức khuyến nghị · Giới hạn an toàn (chế độ thận trọng: "Mức tham chiếu"; mục tiêu AI: "Mức ước tính") |
| Tiêu đề biểu đồ 1 (chỉ khi có biểu đồ 2) | Tổng mọi nguồn |
| Tiêu đề biểu đồ 2 | Phần tính vào giới hạn an toàn |
| Tiêu đề danh sách | Ngày vượt giới hạn an toàn |
| Dòng danh sách | {d/m}   {lượng} / {giới hạn} {đơn vị} · vượt {p}% |
| Tiêu đề đóng góp | Đóng góp {d/m} (dùng lại chuỗi có sẵn) |
| Lỗi | Chưa đọc được nhật ký 30 ngày. · Thử lại |
| Trình đọc màn hình, mỗi cột | {d/m}: {lượng} {đơn vị}, thực phẩm {a}, bổ sung {b}{, vượt giới hạn an toàn} · Ngày không ghi: {d/m}: không ghi |
| Trình đọc màn hình, tóm tắt biểu đồ | Biểu đồ 30 ngày. Trung bình {x} {đơn vị}. Cao nhất {y} ngày {d/m}. {k} ngày vượt giới hạn an toàn. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ số và tên mức; không câu nhận xét xu hướng.
- [x] Ẩn số calo được tôn trọng: màn chất không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: từ Hôm nay, chạm chất rồi chạm "30 ngày" (2 chạm).
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: nút chọn ba phần ngắn ("30 ngày"); ở chữ 200% trên 360 dp nút xuống hai dòng chữ thay vì cắt. Cột hẹp (khoảng 9 dp) nên vùng chạm của mỗi cột kéo hết chiều cao biểu đồ và gộp với cột bên cạnh khi chạm lệch: chạm chọn ngày gần nhất. Có thêm lối chọn ngày bằng danh sách ngày vượt và bằng trình đọc màn hình (mỗi cột một nút).
- [x] Không chỉ dùng màu: dấu ⚠ cho ngày vượt, vạch liền và gạch đứt khác nhau.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
