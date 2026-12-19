# Đặc tả độ mượt khi cuộn Hôm nay và tìm món

Trạng thái: Đã duyệt

Thiết kế UX: [Cuộn Hôm nay và tìm món](../design/scroll-food-search-perf.md)

Thứ tự MVP: Mục 284 trong [trạng thái dự án](../status.md), tiếp nối PR #313 và #314.

## Mục tiêu

Giảm số khung hình mất hơn 8 ms để vẽ khi cuộn Hôm nay, nhất là lúc đổi hướng hoặc về đầu danh sách. Khi tìm món, giảm thời gian dựng kết quả ở những ký tự đầu mà vẫn phản hồi nhanh khi người dùng đổi từ khóa.

## Người dùng và tình huống

- Người dùng cuộn xuống xem các chất, đổi hướng để mở lại thanh tab, rồi cuộn về đầu trang.
- Người dùng gõ “c”, “ca”, gõ tiếp tên món, xóa bớt rồi tìm món khác. Họ có thể chạm kết quả hoặc xóa hết chữ để nhập theo nhãn.

## Ràng buộc

- Giữ nội dung chạy sau thanh tab, khoảng chừa cuối danh sách, thời điểm ẩn hiện thanh, nút Ghi, hiệu ứng đầu trang, TalkBack và tùy chọn tắt chuyển động.
- Giữ số lượng, thứ tự, cách khớp tên và thời điểm tìm. Không trì hoãn truy vấn, bớt kết quả hoặc rút gọn chữ để giảm thời gian dựng.
- Chỉ đo bản dev với dữ liệu giả. Không thu tên món, nội dung gõ hay nhật ký người dùng. Không thêm theo dõi vào bản phát hành.

## Nguồn

- [Kế hoạch cải tổ, mục 3.5](../refactor-plan.md) đặt mục tiêu thời gian dựng ở phân vị 90 khi cuộn dưới 8 ms. [Bộ đo của app](../../app/lib/platform/perf_probe.dart) ghi khung có thời gian dựng hoặc vẽ lớn hơn 8.000 µs. Đây là ngưỡng theo dõi nội bộ. Vượt ngưỡng ở một bước chưa đủ để kết luận máy đã bỏ khung hình.
- [Số đo trước PR #314](../perf/2026-12-19-s24-dev-after4.json) và [số đo trên main sau PR #314](../perf/2026-12-19-s24-main-314.json). Các số đo mô tả từng đợt chạy. Không suy ra tác động riêng của PR từ chênh lệch giữa hai đợt.

### Mốc kiểm tra trên Galaxy S24 Ultra

Máy SM-S928B, Android API 37, màn hình 120 Hz, bản profile ARM64 của `ac456ef`. Mỗi phân vị trong bảng là trung vị của các lượt, đơn vị ms. Cột cuối cộng khung của tất cả lượt hoàn tất. Một khung vượt cả hai bước chỉ tính một lần.

| Thao tác | Lượt | Dựng p90 | Dựng p99 | Vẽ p90 | Vẽ p99 | Khung vượt 8 ms |
|---|---:|---:|---:|---:|---:|---:|
| Cuộn Hôm nay | 3 | 1,25 | 3,33 | 4,57 | 14,15 | 45/1.880 |
| Gõ tìm món | 3 | 4,51 | 8,91 | 4,21 | 6,47 | 14/513 |

Khi cuộn, cả 45 khung vượt ngưỡng đều ở bước vẽ. Thời gian vẽ p99 dao động từ 13,69 đến 17,60 ms. Khi gõ, 11 khung vượt ở bước dựng và 3 ở bước vẽ. Thời gian dựng p99 dao động từ 7,73 đến 14,22 ms. Đã loại lượt gõ bị ngắt kết nối ADB và đo lại đủ ba lượt.

Mốc trước PR #314 là 14,29 ms khi vẽ lúc cuộn và 9,50 ms khi dựng lúc gõ, cùng ở p99. Cả hai đều nằm trong khoảng dao động của lần đo mới. Lần này công cụ kiểm tra bản dev đang nhận tương tác trước mỗi lần gõ nên nhịp gõ có thể khác. Chưa có căn cứ kết luận việc đổi vị trí hai dòng làm nhanh hay chậm hơn.

## Thiết kế kỹ thuật

### Dữ liệu và giao diện lập trình

Giữ nguyên CSDL, gói dữ liệu, engine, dịch vụ và hợp đồng của ViewModel. Dùng [công cụ đo](../../tools/perf/run_perf.py) và `PerfProbe` hiện có. Chỉ lưu thông số máy, phiên bản mã và thống kê khung hình.

### Luồng xử lý

1. Đo riêng từng thay đổi trên cùng máy, cùng dữ liệu. Mỗi lần so sánh chạy ít nhất 3 lượt cho mỗi bản và mỗi thao tác. Xen kẽ bản gốc với bản thử để hạn chế ảnh hưởng của nhiệt độ máy. Trước mỗi thao tác, kiểm tra bản dev đang nhận tương tác. Lọc log `WW_PERF` theo thời điểm bắt đầu lượt đo.
2. **Cuộn.** Mỗi lượt khởi động lại bản dev, chờ Hôm nay sẵn sàng, tách khung lúc khởi động rồi chạy `scroll_today` với 8 lần vuốt luân phiên. Đo bổ sung khi cuộn giữa danh sách và khi về đầu trang. Tách chi phí đổi độ mờ của `AmbientTopGlow`, đổi nền `DsAppBar` và trượt `FloatingTabBar`. Thử giữ nguyên lớp vẽ có nội dung cố định và chỉ cập nhật phần thay đổi. Kiểm tra riêng từng giả thuyết trước khi chọn cách sửa.
3. **Tìm món.** Mỗi lượt dùng `type_search` với chuỗi gõ, xóa và gõ tiếp có sẵn. Tách thời gian mở màn tìm khỏi thời gian nhận kết quả bằng phép đo bổ sung. Kiểm tra số dòng thực sự dựng lại khi kết quả thay đổi. Chỉ tái sử dụng dòng khi dữ liệu hiển thị, thao tác chạm và các thiết lập hiển thị vẫn đúng.
4. **So kết quả.** So cả p90, p99 và tỷ lệ khung vượt ngưỡng của từng bước. Nếu chênh lệch không lặp lại được, đo lại trước khi quyết định. Chỉ giữ thay đổi giúp giảm p99 và tỷ lệ khung chậm của bước đang tối ưu, không làm chậm thao tác còn lại.

### Lỗi và trường hợp biên

Loại lượt mất kết nối, app mất tiêu điểm ngoài kịch bản, thiếu mốc hoặc không có khung. Không thay bằng số 0. Nếu không thể giảm thêm mà vẫn giữ giao diện, ghi lại giới hạn và trình phương án thay đổi riêng để duyệt.

## Tiêu chí đạt

- [ ] Có số đo đối chiếu trên cùng máy cho từng thay đổi được giữ. Khi cuộn, thời gian dựng p90 vẫn dưới 8 ms. Báo riêng thời gian vẽ p99 và tỷ lệ khung vẽ quá 8 ms.
- [ ] Khi gõ, báo riêng thời gian dựng p99, tỷ lệ khung dựng quá 8 ms và thời gian từ gõ đến khi thấy kết quả. Kết quả cũ không ghi đè từ khóa mới.
- [ ] Cuộn, đảo hướng, chạm tab về đầu và cuộn đến cuối không làm nội dung nhảy hoặc che dòng cuối. TalkBack, tắt chuyển động và vị trí nút Ghi vẫn theo thiết kế đã duyệt.
- [ ] Mở tìm, gõ, xóa hết sau khi cuộn sâu, nhập bằng giọng nói và chạm kết quả đều đến đúng màn. Hai lối tạo món xuất hiện đúng một lần trên màn đang dùng.
- [ ] Khẩu phần, nhãn ước tính, ẩn số calo, giao diện sáng và tối, chữ 200% và trợ năng vẫn đạt các kiểm tra hiện có.

## Ngoài phạm vi

Đổi bố cục thanh tab, bỏ hiệu ứng đầu trang, đổi cách xếp hạng món, thay đổi số liệu dinh dưỡng hoặc mở rộng sang các màn khác. Không dùng thời gian trên máy chạy CI để thay số đo thiết bị thật.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt ngày 19/12/2026. Ưu tiên bước vẽ khi cuộn trước, sau đó đến bước dựng kết quả tìm món. Giữ nguyên giao diện ở cả hai phần.

Kết quả (PR #315, [trạng thái dự án](../status.md) mục 285 và 286): khung vẽ chậm khi cuộn Hôm nay đến từ hiệu ứng kéo giãn khi chạm mép của Android. Chủ dự án chọn giữ hiệu ứng ngày 19/12/2026 và ghi là giới hạn đã biết.
