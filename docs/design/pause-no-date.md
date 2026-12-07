# Thiết kế UX: Tạm dừng lịch uống khi chưa biết ngày uống lại

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/pause-no-date.md](../specs/pause-no-date.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Thời gian biểu / Chi tiết sản phẩm] -->|Tạm dừng…| B[Bảng Tạm dừng lịch uống]
  B -->|Chọn ngày uống lại hoặc tích Chưa biết ngày uống lại, Tạm dừng| C[Đang tạm dừng]
  C -->|chạm một sản phẩm| D[Bảng sản phẩm đang tạm dừng]
  D -->|Uống lại từ hôm nay| E[Lịch chạy lại]
  D -->|Đặt hoặc đổi ngày uống lại| C
  D -->|Xóa lịch| F[Lịch kết thúc]
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Bảng Tạm dừng lịch uống | Thêm ô tích "Chưa biết ngày uống lại" dưới dòng "Uống lại từ" | Thời gian biểu, Chi tiết sản phẩm | Thời gian biểu / Chi tiết (kèm câu báo) |
| Bảng sản phẩm đang tạm dừng | Dòng trên ghi "chưa rõ ngày uống lại"; nút "Đổi ngày uống lại" thành "Đặt ngày uống lại" khi chưa có ngày | Mục Đang tạm dừng | Như cũ |
| Mục Đang tạm dừng (Thời gian biểu), Chi tiết sản phẩm, Sửa giờ, Lần uống hôm nay | Chỉ đổi chữ ngày uống lại khi chưa rõ | Nhiều nơi | Như cũ |

## Wireframe

### Bảng Tạm dừng lịch uống

```
┌──────────────────────────────────┐
│ Tạm dừng lịch uống             ✕ │
│ Trong thời gian này không có lần │
│ uống, không nhắc, không tính vào │
│ ngày đủ uống.                    │
│ 📅 Uống lại từ   thứ hai 14/12 ✎ │  ← mờ, ghi "Chưa rõ" khi tích ô dưới
│        Chưa biết ngày uống lại ☐ │  ← mới: chữ rồi ô tích, ô tích thẳng cột cây bút
│ ──────────────────────────────── │
│ ☐ Cả lịch uống                   │  ← ô tích thẳng cột biểu tượng lịch
│ ☐ Canxi                          │
│ ☑ Magie                          │  ← từ 4 sản phẩm: bảng mở sẵn hết màn
│ Lần hôm nay đã đánh dấu giữ      │
│ nguyên.                          │
│ [            Tạm dừng           ]│
└──────────────────────────────────┘
```

- **Chỉnh theo chủ dự án 07/12/2026 (sau khi thử trên S24):** "Chưa biết ngày uống lại" là tùy chọn của ngày, không phải một sản phẩm, nên **tách khỏi danh sách**: một dòng ngay dưới dòng ngày, chữ đứng trước, ô tích sau, neo lề phải sao cho cạnh phải hình vuông ô tích thẳng với cạnh phải cây bút ở dòng trên; dưới nó có đường kẻ ngăn với danh sách sản phẩm. Mặc định bỏ tích.
- **Căn cột:** ô tích của "Cả lịch uống" và các sản phẩm có tâm thẳng với biểu tượng lịch ở dòng ngày; chữ của chúng thẳng với chữ "Uống lại từ".
- **Danh sách dài:** bảng thường mở nửa màn và chỉ lộ vài dòng đầu, người dùng dễ tưởng chỉ có vài sản phẩm. Thanh cuộn luôn hiện đã thử và bỏ (bảng có hai chế độ, kéo lên mới xổ gần hết màn, nên thanh cuộn không giúp được gì). **Từ 4 sản phẩm tạm dừng được trở lên, bảng mở sẵn dạng hết màn (có ✕)** để thấy đủ danh sách ngay; ít hơn thì mở thấp theo nội dung như thường.
- Tích ô: dòng "Uống lại từ" đổi giá trị thành "Chưa rõ" và mờ đi. Bỏ tích: về ngày đã chọn trước đó (mặc định sau 7 ngày).
- Chạm dòng ngày khi đang tích: tự bỏ tích và mở ô chọn ngày (không để hai trạng thái mâu thuẫn).
- Sau khi tạm dừng: thông báo nhỏ "Đã tạm dừng, chưa rõ ngày uống lại".

### Mục Đang tạm dừng và bảng sản phẩm

```
Đang tạm dừng
┌────────────────────────────────┐
│ ⏸ Canxi                      › │
│   08:00 · 1 viên               │
│   Chưa rõ ngày uống lại        │
└────────────────────────────────┘

┌──────────────────────────────────┐
│ Canxi                            │
│ Tạm dừng, chưa rõ ngày uống lại  │
│ ▶ Uống lại từ hôm nay            │
│ 📅 Đặt ngày uống lại              │
│ 🗑 Kết thúc lịch                  │
└──────────────────────────────────┘
```

- Khi nhóm đang có ngày: dòng "Đổi ngày uống lại" như hiện nay. Chọn ngày ở "Đặt ngày uống lại" thì thành có ngày; trong ô chọn ngày không có lựa chọn "chưa rõ" (muốn về chưa rõ thì tạm dừng lại từ đầu: "Uống lại từ hôm nay", rồi tạm dừng không ngày), để bảng gọn.
- Thẻ Đang tạm dừng sắp xếp: có ngày theo ngày uống lại sớm trước, **chưa rõ ngày ở cuối**.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Bảng Tạm dừng | Chưa tích sản phẩm nào: "Tạm dừng" tắt | Nút có vòng quay | "Chưa lưu được" | — |
| Bảng sản phẩm đang tạm dừng | — | Dòng thao tác có vòng quay | "Chưa lưu được" | Uống lại vượt giới hạn: bảng cảnh báo như cũ |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Ô tích mới | Chưa biết ngày uống lại |
| Giá trị dòng ngày khi tích | Chưa rõ |
| Thông báo nhỏ sau khi tạm dừng không ngày | Đã tạm dừng, chưa rõ ngày uống lại |
| Dòng trong mục Đang tạm dừng | Chưa rõ ngày uống lại (thay "Uống lại từ {ngày}") |
| Dòng đầu bảng sản phẩm | Tạm dừng, chưa rõ ngày uống lại |
| Nút khi chưa có ngày | Đặt ngày uống lại (có ngày: Đổi ngày uống lại như cũ) |
| Chi tiết sản phẩm | Đang tạm dừng, chưa rõ ngày uống lại |
| Sửa giờ, sản phẩm đang tạm dừng | Đang tạm dừng, chưa rõ ngày uống lại. Lịch thêm ở đây uống từ hôm nay. |
| Lần uống hôm nay, mọi lịch tạm dừng không ngày | Lịch uống đang tạm dừng, chưa rõ ngày uống lại. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (Tạm dừng…, tích sản phẩm và "Chưa biết ngày uống lại", Tạm dừng)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
