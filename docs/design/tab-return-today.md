# Thiết kế UX: Rời tab Hôm nay/Nhật ký rồi quay lại thì về hôm nay

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/tab-return-today.md](../specs/tab-return-today.md)

## Luồng người dùng

```mermaid
flowchart LR
  A["Hôm nay (xem 28/11)"] -- "tab Nhật ký" --> B["Nhật ký (vẫn 28/11)"]
  A -- "tab Bổ sung / Tôi" --> C[Bổ sung / Tôi]
  B -- "tab Bổ sung / Tôi" --> C
  C -- "tab Hôm nay" --> D["Hôm nay (hôm nay)"]
  C -- "tab Nhật ký" --> E["Nhật ký (hôm nay)"]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Thanh tab dưới | Từ Bổ sung hoặc Tôi về Hôm nay hoặc Nhật ký thì ngày đang xem thành hôm nay |

Không có màn mới, không đổi bố cục.

## Wireframe

```
Hôm nay  ( ‹  28/11/2026  › )      →  chạm tab "Bổ sung"
[ Hôm nay | Nhật ký | Bổ sung | Tôi ]

Bổ sung  …                          →  chạm tab "Hôm nay"

Hôm nay  ( ‹  Hôm nay, 1/12  › )    ← chữ đậm, nút nổi "+ Ghi"
```

- Ngày đổi ngay khi chuyển tab, không có thông báo hay hiệu ứng riêng. Chữ ngày đậm và nút "Ghi" đã cho biết đang ở hôm nay.
- Chuyển qua lại giữa Hôm nay và Nhật ký thì giữ ngày đang xem.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay / Nhật ký sau khi quay lại | Như hôm nay khi chưa ghi gì | — | — | Thẻ vượt giới hạn hiện lại nếu hôm nay có chất vượt |

## Nội dung chữ

Không có chữ mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không có chữ mới)
- [x] Ẩn số calo được tôn trọng (không đụng tới)
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (không đổi)
- [x] Không quảng cáo ở màn cảnh báo
