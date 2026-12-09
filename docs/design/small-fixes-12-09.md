# Thiết kế UX: Sửa nhỏ 09/12/2026 (dòng 7 ngày, dấu tích nước, link nguồn, chữ "ước tính")

Trạng thái: Đã duyệt (chủ dự án "ok làm" 09/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: không cần riêng; mục 2 sửa [water-reference](../specs/water-reference.md).

## 1. Bỏ dòng "Chưa có ngày nào có ghi, 3/12–9/12"

Ở chế độ 7 ngày của mục Vitamin và khoáng chất, khi 7 ngày đó chưa có ngày nào có ghi, không hiện dòng này nữa. Chủ dự án thấy thừa: các thanh 0% đã cho thấy điều đó. Khi có ít nhất một ngày có ghi, dòng "Trung bình {n} ngày có ghi, {từ}–{đến}" giữ như cũ. Chuỗi `todayNutrients7DaysNone` bỏ.

## 2. Thẻ Nước uống: dấu tích xanh khi đã uống từ 90% mức tham chiếu

```
│ 💧 Nước uống   3.400 ml   [+ 50 ml] Khác… │
│    ✔ Tham chiếu 3,7 L/ngày (cả thức ăn)    │   ✔ và chữ màu xanh "trong khoảng"
```

- Nước đã uống ≥ 90% mức tham chiếu (vd. ≥ 3,33 L khi mức là 3,7 L): biểu tượng `check_circle` 16 dp, tô đặc, màu `inRange` (cùng màu dấu tích "trong khoảng" của thẻ Năng lượng) ở đầu dòng; chữ dòng tham chiếu cùng màu.
- Dưới 90%: như cũ (không biểu tượng, chữ màu phụ).
- Không có màu cảnh báo khi vượt mức (NASEM không đặt giới hạn cho nước).
- Trình đọc màn hình: "Đã uống từ 90% mức tham chiếu" (`todayWaterNearReferenceSemantics`).
- Chỉ ở hôm nay (dòng tham chiếu chỉ hiện ở hôm nay như cũ).

## 3. Nguồn số liệu: đường dẫn chạm được

- Đường dẫn trong mỗi quy tắc và trong "Tất cả nguồn" hiện màu chính, gạch dưới; chạm mở trang bằng trình duyệt của máy; nhấn giữ chép đường dẫn ("Đã chép đường dẫn.").
- Không mở được (máy không có trình duyệt): thông báo nhỏ "Không mở được trang này."
- Chỉ mở `https`. Link lấy từ gói dữ liệu đi kèm bản cài; app không gửi gì kèm link.
- "Tất cả nguồn": tên nguồn, đường dẫn, dòng "Tra ngày {ngày}" (thay "{url} (tra {ngày})").
- Kỹ thuật: hàm `openWebPage` thêm vào `SystemSettingsApi` của `platform_bridge` (Intent `ACTION_VIEW`); app gọi qua `WebLinkService` (bản giả `FakeWebLinkService`), router truyền vào màn. Không thêm gói ngoài.

## 4. Chữ "ước tính" sau tên chất

"Vitamin B5 (axit pantothenic) (ước tính)" có hai cặp ngoặc, dài, xuống dòng. Đổi thành "{tên} · ước tính" cho mọi chất chỉ có mức ước tính (vd. "Vitamin B5 (axit pantothenic) · ước tính", "Natri · ước tính").

Ghi chú: tên chất như "Vitamin B1 (thiamin)" giữ nguyên: chữ trong ngoặc là tên chất (như NIH ODS gọi), không phải dạng. Dạng trên nhãn (thiamin HCl, P5P, methylcobalamin…) nằm ở thành phần sản phẩm; app chỉ tách dạng khi NASEM tính giới hạn khác nhau (folate, niacin…), không đánh giá dạng nào hấp thu tốt hơn vì chuẩn không có số.
