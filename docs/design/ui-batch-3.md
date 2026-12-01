# Thiết kế UX: Quét lại mã vạch, icon buổi tập, đơn vị vitamin D

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/ui-batch-3.md](../specs/ui-batch-3.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Thêm sản phẩm, quét mã] -- mã không có --> B[Mã vạch đã quét: 222 + nút Quét mã khác]
  B -- Quét mã khác --> A
  T[Tôi → Hiển thị] -- Đơn vị vitamin D: IU --> H[Hôm nay, Chi tiết chất: vitamin D theo IU]
```

## Danh sách màn hình

| Màn | Mục | Thay đổi |
|---|---|---|
| Thêm sản phẩm | A | Nút "Quét mã khác" khi mã không có |
| Nhật ký, Ghi buổi tập | B | Icon theo hoạt động |
| Tôi → Hiển thị | C | Dòng "Đơn vị vitamin D" |
| Hôm nay, Chi tiết chất, cảnh báo, phản hồi | C | Vitamin D theo đơn vị đã chọn |

## Wireframe

### A. Thêm sản phẩm, mã không có

```
│ [ khung camera ]                           │
│ Đưa mã vạch vào khung                      │
│ Mã vạch đã quét: 8934567890123             │
│ [ ⟳ Quét mã khác ]                          │  ← mới
│ Chưa thấy trong thư viện nhãn. Hãy chụp    │
│ bảng thành phần hoặc nhập tay.             │
│ [ 🔍 Tìm theo tên sản phẩm               ] │
│ [ 📷 Chụp ảnh nhãn (tên, thành phần)     ] │
```

### B. Icon buổi tập

```
│ 👣 Đi bộ vừa (4,5–5,5 km/h)        17:00  │
│    30 phút                       120 kcal  │
│ 🚲 Đạp xe 16–19 km/h               18:00  │
│ 🌊 Bơi ếch                         19:00  │
```

| Hoạt động (mã) | Icon (Lucide) |
|---|---|
| Đi bộ, đi dạo, leo cầu thang (171xx, 172xx, 17131, 17160) | footprints (bàn chân) |
| Leo núi, đi bộ đường dài (17080) | mountain |
| Chạy (12xxx) | wind (bộ icon không có hình người chạy) |
| Đạp xe, xe đạp tập (01xxx) | bike |
| Tập tạ (02050, 02054) | dumbbell |
| Bài tập thể lực (02020, 02022, 02024) | bicepsFlexed |
| Yoga, pilates, giãn cơ (02150, 02160, 02105, 02101) | personStanding |
| Thái cực quyền, khí công (15670) | leaf |
| Elliptical, circuit, HIIT (02048, 02035, 02040, 02210, 02214) | zap |
| Máy chèo thuyền (02071) | sailboat |
| Nhảy dây (02068) | repeat |
| Bóng đá (15605, 15610) | goal |
| Bóng chuyền (15720) | volleyball |
| Cầu lông, quần vợt, bóng bàn, bóng rổ (15020, 15030, 15675, 15660, 15055) | circleDot (bóng) |
| Bơi, thể dục dưới nước (18xxx) | waves |
| Khác | activity |

### C. Tôi → Hiển thị

```
│ Hiển thị                                   │
│ Ẩn số calo                          [  ○ ] │
│ Thẻ "Bạn có biết"                   [ ●  ] │
│ Đơn vị vitamin D          ( µg | IU )     │  ← mới, nút chọn hai mục
```

Hôm nay, mặc định (IU):

```
│ Vitamin D                    600 / 600 IU  │  ← thay 15 / 15 mcg
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thêm sản phẩm (A) | — | Đang tra mã: nút mờ | — | — |
| Hiển thị (C) | Mặc định IU | — | Ghi lỗi: vẫn đổi trong phiên | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút A | Quét mã khác |
| Dòng C | Đơn vị vitamin D |
| Lựa chọn C | µg / IU |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu; không đổi số so sánh
- [x] Tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm 48 dp
- [x] Không quảng cáo
