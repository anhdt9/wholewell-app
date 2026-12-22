# WholeWell · W lá non

**Trạng thái** — Chủ dự án duyệt ngày 22/12/2026, thay “Giọt lá”. Icon trong app sinh từ hai SVG dưới đây bằng [`tools/icon/gen_icon.py`](../../../tools/icon/gen_icon.py): sửa SVG rồi chạy lại script, không sửa tay tệp trong `res/`.

Chữ W lấy từ tên WholeWell. Nét cuối mở thành lá non, giữ hình ảnh chiếc lá của icon cũ. Bản một màu dùng khoảng trống làm gân lá để giữ hình dáng khi hệ thống đổi màu.

![Mô phỏng cùng một icon trong khung tròn, khung vuông bo góc và bản một màu](preview.png)

Hàng nhỏ dưới mỗi hình lần lượt là 64, 48, 32 và 24 px. Các hình này được dựng từ SVG trong trình duyệt.

## Tệp thiết kế

- [SVG màu](wholewell.svg) có nền xanh đen `#041916`. Nhóm `mark` chứa riêng chữ W và lá.
- [SVG một màu](wholewell-mono.svg) có nền trong suốt, dùng nét trắng.
- [PNG 1024 × 1024](wholewell-1024.png) và [PNG 512 × 512](wholewell-512.png) xuất từ SVG màu, để nguyên góc vuông.

SVG dùng khung 1360 × 1360 tương ứng với vùng hiển thị 72 × 72 dp của [icon hiện tại](../../../tools/icon/gen_icon.py). Hình màu nằm trong đường tròn an toàn đường kính 66 dp.

## Bản phác thảo

[Ảnh ban đầu](wholewell-concept.png) được tạo bằng công cụ ImageGen tích hợp. Bản SVG được vẽ lại và căn chỉnh để chóp lá nằm trong vùng an toàn.

<details>
<summary>Câu lệnh tạo ảnh</summary>

Thiết kế một icon vuông 1:1 cho WholeWell, ứng dụng dinh dưỡng. Một chữ W vẽ riêng, nét rất dày uốn mềm như dải lụa với hai đáy tròn. Đầu nét phải vươn lên thành một chiếc lá non hướng chéo lên phải. Chữ W phải đọc được ngay. Dùng xanh ngọc lục bảo, xanh bạc hà sáng và một chút xanh chanh ở lá. Chuyển sắc mượt vừa phải ở các nếp gấp. Nền xanh đen trơn #081915 phủ kín bốn cạnh. Biểu tượng duy nhất nằm cân giữa, rộng khoảng 69% khung, dáng gọn, rõ ở 32 px. Phong cách logo vector tối giản, sắc nét, hiện đại và thân thiện. Không thêm chữ nào khác, không viền, không bo góc khung ảnh, không đổ bóng, không vật liệu 3D, không mockup, không chi tiết nhỏ.

</details>

## Trong app

| Chỗ dùng | Lấy từ |
|---|---|
| Icon app (icon thích ứng, Android 8+) | Nền `<rect>` + nhóm `mark` của SVG màu, giữ gradient |
| Icon theo màu hình nền (Android 13+) | SVG một màu |
| Icon trên thanh thông báo | SVG một màu, căn giữa khung 24 dp, hình rộng 22 dp |
| Màn chờ lúc mở app (Android 12+) | Nhóm `mark` trên nền tròn màu nền icon, đặt trên nền sáng của app |

SVG phải giữ: `transform` chỉ là `translate(x y)`, gradient tuyến tính dùng `gradientUnits="userSpaceOnUse"`, màu dạng `#rrggbb`. Script dừng và báo nếu gặp dạng khác.
