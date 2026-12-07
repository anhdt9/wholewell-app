# Thiết kế UX: Gộp tab Hôm nay và Nhật ký

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/today-diary-merge.md](../specs/today-diary-merge.md)

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay] -- chạm mục Cần chú ý --> V[Vi chất: cuộn tới và mở chất đó]
  T -- chạm dòng Đã ghi --> S[Sửa món, lần uống, nước, buổi tập]
  T -- vuốt dòng Đã ghi --> X[Xóa, Hoàn tác]
  T -- Xem tất cả --> N[Nhật ký ngày: lọc, xếp, sửa, xóa]
  T -- Ghi --> B[Bảng Ghi]
  N -- quay lại --> T
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay | Thêm hàng Cần chú ý và mục Đã ghi hôm nay; thứ tự phần mới | Tab | Mọi màn như hiện nay, Nhật ký ngày |
| Nhật ký ngày | `DiaryScreen` hiện có, mở thành màn con của Hôm nay (không còn là tab) | Xem tất cả | Hôm nay |
| Thanh dưới | Còn ba tab: Hôm nay, Bổ sung, Tôi | — | — |

## Wireframe

### Hôm nay (từ trên xuống)

```
┌──────────────────────────────────┐
│ ‹  Hôm nay, 7/12 ▾  ›        🔔¹ │
├──────────────────────────────────┤
│ Cần chú ý                        │
│ Vượt: Kẽm, Natri · Thiếu: 6 chất │  ← chạm một mục: tới chất đó
├──────────────────────────────────┤
│ Đường và muối                    │  ← nutrient-groups
│ 🍬 18 g · 🧂 2.450/2.300 mg ⚠    │
├──────────────────────────────────┤
│ ⏰ Lần uống tiếp theo 12:00     │
├──────────────────────────────────┤
│ Vitamin và khoáng chất           │  ← 7 nhóm gập mở
│ [Tất cả][Có bổ sung][Thiếu][Vượt]│
│ Magie ▾ · Canxi ▾ · D3 ▾ · …     │
│ [ Hiện thêm 9 chất ⌄ ]           │
├──────────────────────────────────┤
│ Năng lượng và đa lượng           │
│ 💧 Nước 450 ml  [+50] [Khác…]    │  ← water-quick-add
├──────────────────────────────────┤
│ Đã ghi hôm nay                   │
│ 12:05  Cơm gà · 1 chén           │
│ 11:40  Nước · 200 ml             │
│ 09:00  Bluebonnet Magnesium      │
│ 08:10  Phở bò                    │
│ …tối đa 6 dòng                   │
│ [ Xem tất cả ]                   │
└──────────────────────────────────┘
                         [＋ Ghi]
```

- **Cần chú ý:** một hàng tóm tắt, tối đa hai dòng chữ; chất vượt giới hạn tô màu cảnh báo; "Thiếu: {n} chất" là số chất chưa đủ mức đủ (không tính chất chưa có số thực phẩm); chạm "Thiếu" bật bộ lọc Thiếu ở Vi chất và cuộn tới. Không có chất nào cần chú ý: hàng ghi "Hôm nay chưa có gì cần chú ý" (chữ nhạt) hoặc ẩn khi chưa ghi gì.
- **Đã ghi hôm nay:** mỗi dòng là một lần ghi, **mới nhất ở trên**, ghi đủ loại (món, bổ sung, nước, buổi tập) với biểu tượng nhỏ của loại. Chạm mở màn sửa đúng loại như ở Nhật ký hiện nay; vuốt sang trái xóa, có "Hoàn tác" (cùng cơ chế). Tối đa 6 dòng.
- **Xem tất cả:** mở Nhật ký ngày của đúng ngày đang xem.
- Nút nổi "Ghi" giữ như hiện nay (co thành nút tròn khi cuộn).

### Nhật ký ngày (màn con)

```
┌──────────────────────────────────┐
│ ←  Nhật ký, 7/12             Ghi │
│ [Tất cả][Món][Bổ sung][Nước][Tập]│
│ …như tab Nhật ký hiện nay…       │
└──────────────────────────────────┘
```

- Giống hệt tab Nhật ký hiện nay (bộ lọc, xếp theo bữa hoặc giờ, vuốt xóa, nút nổi Ghi), thêm nút quay lại ở góc trái; không thanh dưới.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay, Đã ghi | "Chưa ghi gì hôm nay" kèm nút Ghi | Khung chờ riêng từng phần, không chặn cả màn | Giữ thông báo lỗi đọc nhật ký hiện có | Chất vượt giới hạn ở Cần chú ý |
| Nhật ký ngày | Như Nhật ký hiện nay | Như hiện nay | Như hiện nay | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Hàng tóm tắt | Cần chú ý · Vượt: {chất, chất} · Thiếu: {n} chất |
| Không có gì cần chú ý | Hôm nay chưa có gì cần chú ý |
| Mục | Đã ghi hôm nay · Xem tất cả |
| Trống | Chưa ghi gì hôm nay |
| Tiêu đề màn con | Nhật ký, {ngày} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (ghi: 2 chạm; sửa một lần ghi: 2 chạm; xem chất vượt: 2 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn Hôm nay
