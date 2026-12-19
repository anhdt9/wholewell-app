# Đặc tả lối vào Nhập theo nhãn và Tạo món nhà nấu

Trạng thái: Đã duyệt

Thiết kế UX: [Lối vào Nhập theo nhãn và Tạo món nhà nấu](../design/food-entry-shortcuts.md)

Thứ tự MVP: Mục 283 trong [trạng thái dự án](../status.md), sau đợt tối ưu màn Ghi món.

## Mục tiêu

Người đã có nhãn thực phẩm hoặc muốn tạo công thức có thể mở đúng màn bằng một chạm khi vào Ghi món. Dù đã lưu nhiều món, họ vẫn thấy cả hai lựa chọn mà không cần cuộn qua lịch sử. Người thường ghi lại món cũ vẫn chạm được ngay món đầu tiên trong Gần đây.

## Người dùng và tình huống

- Người cầm hộp sữa mở Ghi món để nhập các số trên bao bì. Họ đã có đủ 8 món gần đây và nhiều món đã lưu.
- Người muốn lưu công thức gia đình vừa mở ô tìm nhưng chưa gõ. Họ muốn bắt đầu tạo món ngay tại đó.
- Người tìm một món đóng gói không thấy kết quả phù hợp. Họ muốn chuyển sang nhập theo nhãn và giữ tên vừa gõ.

## Ràng buộc

- Mỗi thao tác chỉ xuất hiện một lần trên màn đang tương tác. Không thêm bước chọn qua trình đơn.
- Giữ vị trí ưu tiên của “Vừa ghi” và “Ghi lại bữa…”. Giữ thứ tự Gần đây trong suốt lần mở màn, kể cả khi ghi liên tiếp.
- Giữ nguyên ngày, bữa, cách lưu, phản hồi, cảnh báo và hoàn tác. Dữ liệu vẫn ở trên máy.
- Áp dụng [nguyên tắc thiết kế](../design/README.md) về chữ lớn, vùng chạm và trợ năng. Kiểu trình bày sẽ được quyết định ở bước thiết kế UX.

## Nguồn

- [Rà soát Flutter ngày 08/12, mục 9.3](../audit-flutter-best-practices-2026-12-08.md) ghi nhận danh sách Gần đây đẩy “Nhập theo nhãn” khỏi phần nhìn thấy khi mở màn.
- [Màn Ghi món](../../app/lib/ui/food/widgets/add_food_screen.dart) đặt cả hai thao tác sau danh sách. [AddFoodViewModel](../../app/lib/ui/food/view_models/add_food_view_model.dart) đọc tối đa 8 món gần đây, 20 món tự nhập và 20 món nhà nấu khi chưa tìm.
- Đề xuất chỉ thay vị trí khi chưa có từ khóa trong các luồng [thư viện món](../design/food-library.md), [món nhà nấu](../design/home-recipes.md) và [ghi nhiều món](../design/food-multi-log.md). Giữ cách [ghi lại bữa trước](../design/food-repeat-meal.md). Không thêm số liệu hay quy tắc dinh dưỡng.

## Thiết kế kỹ thuật

### Dữ liệu và giao diện lập trình

Chỉ đổi cách sắp xếp các mục trong `AddFoodScreen`. Dùng lại `_homeCreateEntry`, `_labelEntry` và luồng mở màn hiện có. Không thêm trạng thái, truy vấn, dịch vụ, bảng hay hàm engine. Giữ cách dựng dần danh sách và khóa của từng mục khi tìm.

### Luồng xử lý

1. Khi mở Ghi món, đặt “Tạo món nhà nấu” và “Nhập theo nhãn” sau “Vừa ghi” và “Ghi lại bữa…” nếu có, trước “Gần đây” và “Món bạn đã lưu”. Bỏ hai dòng cũ ở cuối danh sách này.
2. Khi mở màn tìm mà chưa gõ, đặt hai thao tác trước các nhóm món. Dùng `vm.query` đã bỏ khoảng trắng ở hai đầu để nhận biết ô trống. Khi xóa hết chữ, trở về cách sắp xếp này.
3. Khi có từ khóa, giữ hai thao tác ở cuối kết quả, kể cả khi không có món khớp. “Nhập theo nhãn” vẫn điền sẵn tên từ ô tìm. “Tạo món nhà nấu” mở công thức trống như hiện nay.
4. Mở rồi hủy không ghi món. Lưu công thức chỉ tạo món đã lưu và mở Chọn khẩu phần. Chỉ ghi vào nhật ký khi người dùng xác nhận ghi món.

### Lỗi và trường hợp biên

Hai thao tác không phụ thuộc vào việc tải lịch sử thành công. Giữ thông báo lỗi và nút “Thử lại” khi có. Nếu thư viện hỏng, người dùng vẫn nhập theo nhãn được. Việc chọn nguyên liệu vẫn phụ thuộc vào thư viện. Khi “Vừa ghi” dài hoặc chữ lớn, cho phép cuộn để tới cả hai thao tác.

## Tiêu chí đạt

- [ ] Dùng [khung điện thoại mặc định](../../app/test/helpers/pump_app.dart) 360 × 800 dp, chữ 100%, có bữa trước, 8 món gần đây, 20 món tự nhập và 20 món nhà nấu. Khi vừa mở Ghi món, cả hai thao tác và món gần đây đầu tiên đều thấy và chạm được, không cuộn. Kiểm bằng thao tác chạm thực tế, không dùng `ensureVisible`.
- [ ] Khi chưa có dữ liệu, đang tải hoặc tải lịch sử lỗi, vẫn mở được hai màn từ Ghi món. Khi thư viện hỏng, vẫn thấy thông báo và ghi được món theo nhãn.
- [ ] Mở màn tìm với ô trống, nhập toàn khoảng trắng, gõ tên rồi xóa hết. Ở mỗi trạng thái trống, cả hai thao tác đứng trước các nhóm món, mỗi thao tác xuất hiện đúng một lần trên màn tìm.
- [ ] Với từ khóa có kết quả hoặc không khớp, hai thao tác vẫn ở cuối. Tìm “  Sữa hạt  ” rồi chọn “Nhập theo nhãn” sẽ điền “Sữa hạt”. Hủy không thêm dòng nhật ký.
- [ ] Tạo công thức rồi quay lại từ Chọn khẩu phần vẫn giữ công thức và chưa ghi nhật ký. Ghi một khẩu phần hoặc lưu món theo nhãn thêm đúng một món vào ngày và bữa đã chọn. Hoàn tác bỏ đúng món đó.
- [ ] Sau khi ghi liên tiếp, “Vừa ghi” và dòng ghi lại bữa nếu có vẫn đứng trước hai thao tác. Gần đây giữ thứ tự, chạm một lần vẫn ghi được món.
- [ ] Ở cỡ chữ 200%, đọc đủ tên và chạm được từng thao tác, không tràn bố cục. Hai thao tác có nhãn riêng cho trình đọc màn hình và qua kiểm tra trợ năng của `pumpApp`.

## Ngoài phạm vi

Không đổi cách xếp kết quả, nhận giọng nói, biểu mẫu nhập nhãn hoặc soạn công thức. Không thêm ghim món, gợi ý món hay sửa nhanh khẩu phần. Tối ưu hiệu năng khi cuộn và gõ là việc riêng.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt ngày 19/12/2026. Áp dụng vị trí mới ở cả Ghi món và màn tìm khi ô còn trống. Khi có từ khóa, ưu tiên kết quả như hiện nay.
