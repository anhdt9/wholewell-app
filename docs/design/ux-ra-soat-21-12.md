# Thiết kế UX: ba cải tiến từ bản rà soát luồng 21/12/2026

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: không cần đặc tả mới. Ba mục chỉ đổi chữ và thêm một lối cuộn, không đổi dữ liệu, cách tính hay luồng ghi. Riêng
[food-repeat-meal](../specs/food-repeat-meal.md) sửa câu ví dụ tiêu đề dòng theo mục A.
Nguồn: phần "Những cải tiến UX nên thử với người dùng" của [bản rà soát luồng 21/12/2026](../audit-luong-ux-2026-12-21.md).
Chưa thử với người dùng thật; chủ dự án duyệt theo wireframe.

## Luồng người dùng

```mermaid
flowchart LR
  A[Ghi món] -->|"chạm 'Ghi lại 5 món bữa phụ hôm qua'"| A1[Ghi cả 5 món, thông báo có Hoàn tác]
  B[Xác nhận nhãn] -->|"chạm 'Còn 2 dòng chưa nhận ra'"| B1[Cuộn tới mục Chưa nhận ra]
  C[Hôm nay hoặc Nhật ký, ngày cũ] -->|"nút 'Ghi bù'"| C1[Bảng 'Ghi bù cho thứ hai 20/12']
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Ghi món | Dòng "Ghi lại bữa…" có số món trong tiêu đề (mục A) | Bảng Ghi → Món ăn | Như cũ |
| Xác nhận thành phần | Dưới bộ đếm thêm dòng "Còn {n} dòng chưa nhận ra", chạm để cuộn tới (mục B) | Đọc nhãn | Như cũ |
| Hôm nay, Nhật ký (ngày cũ) | Nút nổi "Sửa" (bút) thành "Ghi bù" (dấu cộng); bảng Ghi có tiêu đề "Ghi bù cho {ngày}" (mục C) | Lùi ngày | Bảng Ghi |

## Wireframe

### A. Ghi món: dòng ghi lại cả bữa

```
│ │ ⊕ Ghi lại 5 món bữa phụ hôm qua      320 kcal │  ← tiêu đề có số món, không bị cắt mất ý chính
│ │   Sữa chua, Chuối, Hạt điều, Bánh quy, và 1   │  ← dòng phụ: tên món, tối đa hai dòng như cũ
│ │   món khác                                    │
```

- Áp dụng cho mọi bữa, không riêng bữa phụ: "Ghi lại 3 món bữa trưa hôm qua", "Ghi lại 1 món bữa sáng 18/12".
- Chạm vẫn ghi ngay cả bữa, một thông báo "Đã ghi 5 món vào bữa phụ" kèm "Hoàn tác" như hiện nay.
- Trình đọc màn hình: "Ghi lại 5 món bữa phụ hôm qua: Sữa chua, Chuối, …" (bỏ đoạn "5 món" lặp lại).
- Ẩn số calo: không hiện kcal, như cũ.

### B. Xác nhận thành phần: còn dòng chưa nhận ra

```
├───────────────────────────────────────────────┤
│           Đã xác nhận 8/8 dòng                │
│         ⌄ Còn 2 dòng chưa nhận ra             │  ← nút chữ, chỉ khi mục "Chưa nhận ra" còn hàng
│ ┌───────────────────────────────────────────┐ │
│ │                  Lưu                      │ │
│ └───────────────────────────────────────────┘ │
```

- Chạm: cuộn danh sách tới tiêu đề "Chưa nhận ra (2)" (cuộn mượt; khi hệ thống tắt hiệu ứng chuyển động thì nhảy ngay).
- Không chặn "Lưu": các hàng chưa nhận ra vẫn là "Thêm nếu cần" như hiện nay. Dòng này chỉ để "8/8" không bị hiểu là đã
  đọc đủ cả nhãn.
- Bấm "Thêm" một hàng thì số giảm; hết hàng thì dòng ẩn.
- Vùng chạm cao ít nhất 32 dp; ở cỡ chữ 200% dòng xuống hàng, không tràn.

### C. Ngày cũ: "Ghi bù"

```
Hôm nay (xem thứ hai 20/12)                Nhật ký (xem thứ hai 20/12)
                          ┌──────┐                          ┌───────────┐
                          │  +   │  ← tên khi đọc: "Ghi bù"  │ +  Ghi bù │
                          └──────┘                          └───────────┘
```

```
┌───────────────────────────────────────────────┐
│ Ghi bù cho thứ hai 20/12                      │  ← hôm nay vẫn "Ghi cho hôm nay"
│ ┌─────────────────────┐ ┌───────────────────┐ │
│ │ ◉ Món ăn            │ │ ◉ Bổ sung         │ │
│ └─────────────────────┘ └───────────────────┘ │
│ ┌─────────────────────┐ ┌───────────────────┐ │
│ │ ◉ Nước              │ │ ◉ Buổi tập        │ │
│ └─────────────────────┘ └───────────────────┘ │
```

- Nút nổi ở ngày cũ làm đúng việc của nút "Ghi": mở bảng 4 ô để thêm mục cho ngày đang xem. Gọi là "Ghi bù" và dùng dấu
  cộng cho khớp việc đó. Thay quyết định "Sửa" với icon bút ở [ui-fixes-batch-2](ui-fixes-batch-2.md), mục 3.
- "Sửa" chỉ còn ở chỗ mở một mục đã ghi (chạm món, buổi tập, lần uống trong Nhật ký), không đổi.
- Hôm nay: nút "Ghi", dấu cộng, bảng "Ghi cho hôm nay", như cũ.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi món, dòng ghi lại | Không có bữa nguồn thì không có dòng (như cũ) | Vòng xoay trên dòng (như cũ) | "Chưa lưu được. Thử lại" (như cũ) | Một bảng cảnh báo cho cả bữa (như cũ) |
| Xác nhận thành phần | Không có hàng chưa nhận ra thì không có dòng mới | Đang lưu: dòng mới vẫn chạm được, chỉ cuộn | — | — |
| Hôm nay, Nhật ký, ngày cũ | — | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Ghi món, dòng ghi lại (hôm qua) | Ghi lại {n} món bữa {bữa} hôm qua |
| Ghi món, dòng ghi lại (ngày khác) | Ghi lại {n} món bữa {bữa} {ngày}/{tháng} |
| Ghi món, đọc màn hình | {tiêu đề}: {tên các món} |
| Xác nhận thành phần, dưới bộ đếm | Còn {n} dòng chưa nhận ra |
| Nút nổi, ngày cũ (Hôm nay, Nhật ký) | Ghi bù |
| Bảng Ghi, ngày cũ | Ghi bù cho {ngày} |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (mục A giữ như cũ)
- [x] Tối đa 3 lần chạm cho thao tác chính (không thêm bước)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (dòng mục B kiểm ở cỡ 200%, rộng 360 dp)
- [x] Không quảng cáo ở màn cảnh báo

## Kiểm thử khi code

- A: tiêu đề có đúng số món của bữa nguồn, cả hôm qua và ngày khác; nhãn đọc màn hình không lặp số món.
- B: có hàng chưa nhận ra thì có dòng, chạm thì tiêu đề "Chưa nhận ra" hiện trên màn; "Thêm" hết hàng thì dòng ẩn; cỡ
  chữ 200% ở 360 dp không tràn.
- C: ngày cũ, nút nổi Hôm nay có tên "Ghi bù", nút Nhật ký có chữ "Ghi bù", cả hai dấu cộng; bảng có tiêu đề "Ghi bù cho
  …"; hôm nay giữ "Ghi".

## Câu hỏi cho chủ dự án

1. Mục C đổi icon bút thành dấu cộng. Nếu anh muốn giữ icon bút (đã chọn ở ui-fixes-batch-2) thì chỉ đổi chữ.
2. Mục A áp dụng cho mọi bữa (đề xuất), hay chỉ bữa phụ như bản rà soát nêu?
