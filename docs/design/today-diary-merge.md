# Thiết kế UX: Gộp tab Hôm nay và Nhật ký

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/today-diary-merge.md](../specs/today-diary-merge.md)

Viết lại 08/12/2026 cho khớp màn Hôm nay hiện tại (khung "Cảnh báo hôm nay", bố cục ba phần); bỏ hàng "Cần chú ý" của bản 07/12.

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay] -- chạm dòng Đã ghi --> S[Sửa món, lần uống, nước, buổi tập]
  T -- vuốt dòng Đã ghi --> X[Xóa, Hoàn tác]
  T -- Xem tất cả --> N[Nhật ký ngày: lọc, xếp, sửa, xóa]
  T -- Ghi --> B[Bảng Ghi]
  N -- quay lại --> T
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay | Thêm mục "Đã ghi hôm nay" cuối phần nội dung | Tab | Mọi màn như hiện nay, Nhật ký ngày |
| Nhật ký ngày | `DiaryScreen` hiện có, thành màn con (không còn là tab) | Xem tất cả | Hôm nay |
| Thanh dưới | Còn ba tab: Hôm nay, Bổ sung, Tôi | — | — |

## Wireframe

### Hôm nay (từ trên xuống)

```
┌──────────────────────────────────┐
│ ‹  Hôm nay, 8/12 ▾  ›        🔔² │
├──────────────────────────────────┤
│ TRÊN (như hiện nay)              │
│ ┌ Cảnh báo hôm nay (2)      ✕ ┐  │
│ │ ⚠ Kẽm 46 mg …              │  │
│ └────────────────────────────┘  │
│ ⏰ Lần uống 12:00  [Uống sớm?] ✕ │
├──────────────────────────────────┤
│ NỘI DUNG                         │
│ 💧 Nước uống 800 ml [+50][Khác…] │
│ Vitamin và khoáng chất           │
│ [Tất cả][Dưới mức][Vượt]…        │
│ Magie ▸ · Canxi ▸ · …            │
│ Năng lượng                       │
│ ◔ 1.240 / 2.400 kcal · đạm béo carb│
│                                  │
│ Đã ghi hôm nay                   │  ← MỚI
│ 🍜 Trà sữa trân châu       10:25 │
│    1 gói                         │
│ 💊 Kẽm 15                  09:30 │
│    1 viên                        │
│ 💧 Nước                    09:40 │
│    50 ml                         │
│ 🍜 Phở bò                  07:20 │
│    1 tô                          │
│ 🏃 Đi bộ nhanh             06:00 │
│    35 phút                       │
│ …tối đa 6 dòng                   │
│            Xem tất cả (14)  ›    │
├──────────────────────────────────┤
│ CUỐI (như hiện nay)              │
│ Bạn có biết · nhắc sao lưu · lưu ý│
└──────────────────────────────────┘
                         [＋ Ghi]
┌────────┬────────┬────────┐
│Hôm nay │Bổ sung │  Tôi   │
└────────┴────────┴────────┘
```

- **Đã ghi hôm nay:** tiêu đề mục cùng kiểu "Vitamin và khoáng chất", "Năng lượng". Mỗi dòng là một lần ghi, **mới nhất ở trên**, cùng kiểu dòng ở Nhật ký (biểu tượng loại, tên, dòng phụ lượng, giờ bên phải). Chạm mở màn sửa đúng loại; vuốt sang trái xóa ngay, "Đã xóa {tên}" kèm "Hoàn tác". Tối đa 6 dòng.
- **Nút cuối mục:** "Xem tất cả ({n})" khi ngày có hơn 6 lần ghi; "Mở Nhật ký ngày" khi từ 6 trở xuống. Nút chữ, căn phải, mũi tên ›.
- **Ngày chưa ghi gì:** không có mục (ghi bằng nút nổi "Ghi"; thẻ gợi ý ở phần trên đã bỏ 09/12/2026).
- **Ngày khác:** tiêu đề "Đã ghi ngày {d/m}".
- Nút nổi "Ghi" (hôm nay) và "Sửa" (ngày cũ) giữ như hiện nay.

### Nhật ký ngày (màn con)

```
┌──────────────────────────────────┐
│ ←  Nhật ký, hôm nay 8/12 ▾       │
│ [Tất cả][Món][Bổ sung][Nước][Tập]│
│ …như tab Nhật ký hiện nay…       │
└──────────────────────────────────┘
                         [＋ Ghi]
```

- Giống tab Nhật ký hiện nay (bộ lọc, xếp theo bữa hoặc giờ, vuốt xóa, nút nổi Ghi/Sửa), thêm nút quay lại; không thanh dưới. Thanh trên chỉ có nút quay lại và ngày; chạm ngày mở lịch chọn ngày, không có ‹ › hay » (chủ dự án chọn 08/12/2026 cho bớt mũi tên; đổi từng ngày ở Hôm nay). Đổi ngày ở đây thì quay lại Hôm nay cũng là ngày đó.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay, Đã ghi | Không dựng mục | Chưa dựng mục tới khi có dữ liệu | Giữ thông báo lỗi đọc nhật ký hiện có; xóa lỗi thì dòng hiện lại kèm thông báo | Ở khung "Cảnh báo hôm nay" (không đổi) |
| Nhật ký ngày | Như Nhật ký hiện nay | Như hiện nay | Như hiện nay | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề mục | Đã ghi hôm nay · Đã ghi ngày {d/m} |
| Nút cuối mục | Xem tất cả ({n}) · Mở Nhật ký ngày |
| Xóa | Đã xóa {tên} · Hoàn tác |
| Tiêu đề màn con | Nhật ký, hôm nay {d/m} · Nhật ký, hôm qua {d/m} · Nhật ký, {thứ} {d/m} (vd. "Nhật ký, thứ ba 8/12") · năm khác: Nhật ký, {d/m/yyyy}. Ghi ngày như thanh trên của Hôm nay (chủ dự án yêu cầu 10/12/2026) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (ghi: 2 chạm; sửa một lần ghi gần đây: 1 chạm; xem cả ngày: 1 chạm)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn Hôm nay
