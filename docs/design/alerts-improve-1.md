# Thiết kế UX: Cải thiện cảnh báo vượt giới hạn và lưu ý lịch, đợt 1

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/alerts-improve-1.md](../specs/alerts-improve-1.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Ghi bổ sung] -- chọn sản phẩm, số viên --> B{Sau lần này vượt?}
  B -- có --> C[Khung hổ phách trên nút Lưu]
  B -- không --> D[Lưu như cũ]
  C -- Lưu vẫn được --> D
  H[Tab Hôm nay] -- chạm dòng 2 lưu ý lịch --> S[Bảng chuông, cuộn tới phần lưu ý]
  S -- Đã hiểu --> S
```

## Danh sách màn hình

| Màn | Mục | Thay đổi |
|---|---|---|
| Tab Hôm nay, thẻ vượt giới hạn | A | Dòng nguồn; câu khuyên theo nguồn |
| Bảng chuông | A, C, D | Dòng nguồn mỗi chất; lưu ý ghi tên sản phẩm; nút "Đã hiểu" |
| Ghi bổ sung, Sửa lần uống | B | Khung báo trước trên nút Lưu |
| Tab Hôm nay, lưu ý lịch | D | Thẻ thành một dòng chạm được |

## Wireframe

### A. Thẻ vượt giới hạn (tab Hôm nay)

Có phần bổ sung:

```
┌────────────────────────────────────────┐  ← nền, viền hổ phách (như hiện nay)
│ ⚠ Vượt giới hạn an toàn                │
│ Phốt pho                     4796 mg   │
│ Giới hạn 4000 mg · vượt 796 mg (20%)   │
│ Từ bổ sung 600 mg · từ món ăn 4196 mg  │  ← mới, xám
│ ─────────────────────────────────────  │
│ Xem lại liều bổ sung; hỏi bác sĩ hoặc  │
│ dược sĩ nếu đang dùng theo đơn.        │
│                         Xem chi tiết › │
└────────────────────────────────────────┘
```

Chỉ từ món ăn:

```
│ Tất cả từ món ăn                       │  ← mới, xám
│ ─────────────────────────────────────  │
│ Lượng này đến từ món ăn trong ngày.    │  ← câu khuyên khác
│ Giới hạn an toàn là mức nạp trung bình │
│ mỗi ngày, không phải mức cho một bữa.  │
```

### B. Ghi bổ sung: khung báo trước

```
│ Số khẩu phần   [ 1 ]                   │
│ Giờ            08:30                   │
│                                        │
│ ┌────────────────────────────────────┐ │  ← nền, viền hổ phách
│ │ ⚠ Sau lần này sẽ vượt giới hạn an   │ │
│ │   toàn:                             │ │
│ │   Kẽm 80 / 40 mg (vượt 100%)        │ │  ← số và "(vượt …)" màu đỏ
│ └────────────────────────────────────┘ │
│ [               Lưu                  ] │  ← vẫn bấm được
```

- Khung hiện hoặc ẩn khi đổi sản phẩm hoặc số khẩu phần, sau 300 ms, không giật bố cục (AnimatedSize).

### C và D. Bảng chuông, phần lưu ý

```
│ ⓘ Lưu ý lịch hôm nay (2)      Đã hiểu  │  ← "Đã hiểu" chỉ khi còn lưu ý chưa hiểu
│ ┌────────────────────────────────────┐ │
│ │ Canxi có thể làm giảm hấp thu sắt   │ │
│ │ (chưa chắc chắn); có thể xếp hai    │ │
│ │ loại vào giờ khác nhau.             │ │
│ │ Canxi Carbonat 600 + Sắt 18 lúc     │ │  ← xám, thay "Lịch lúc 07:15 · 19:00"
│ │ 07:15; Canxi Carbonat 600 + Sắt 18  │ │
│ │ lúc 19:00                           │ │
│ └────────────────────────────────────┘ │
```

### D. Tab Hôm nay: dòng lưu ý lịch

```
┌────────────────────────────────────────┐
│ ⓘ  2 lưu ý lịch hôm nay              › │  ← chưa hiểu: icon, viền hổ phách; đã hiểu: xám
└────────────────────────────────────────┘
```

- Cao 56 dp. Chạm mở bảng chuông, cuộn tới phần lưu ý.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ vượt (A) | Không tách được: không có dòng nguồn | — | — | Như hiện nay |
| Ghi bổ sung (B) | Không vượt: không có khung | Đang tính: giữ khung cũ tới khi có kết quả | Lỗi tính: không có khung, vẫn lưu được | Khung hổ phách |
| Dòng lưu ý (D) | Không lưu ý: không có dòng | — | — | Hổ phách khi chưa hiểu |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng nguồn | Từ bổ sung {a} · từ món ăn {b} / Từ bổ sung {a} · từ thực phẩm tăng cường {b} / Tất cả từ món ăn / Tất cả từ bổ sung |
| Câu khuyên, chỉ từ món ăn | Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa. |
| Khung báo trước | Sau lần này sẽ vượt giới hạn an toàn: |
| Dòng chất trong khung | {chất} {sau} / {giới hạn} {đơn vị} (vượt {%}%) |
| Chi tiết lưu ý | {sp1} + {sp2} lúc {giờ}; … |
| Dòng lưu ý ở Hôm nay | {n} lưu ý lịch hôm nay |
| Nút trong bảng | Đã hiểu |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không gợi ý liều (chỉ đối chiếu với giới hạn)
- [x] Ẩn số calo được tôn trọng
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (đỏ trên nền hổ phách như thẻ hiện nay)
- [x] Không quảng cáo ở màn cảnh báo
