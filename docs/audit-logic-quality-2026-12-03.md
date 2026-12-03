# WholeWell — lỗi dữ liệu và chất lượng mã cần xử lý

Ngày 03/12/2026 · Bản kiểm `main` tại `29de4b4` · Các mục dưới đây đang mở.

**Đề nghị chủ dự án ưu tiên bốn lỗi trước khi phát hành**: sửa giờ uống có thể làm mất cảnh báo, Hoàn tác sau khi sửa có thể xóa bản ghi cũ, nhập DSLD có thể cộng trùng thành phần và app có thể tạo bản sao lưu vượt giới hạn khôi phục. Khi giao việc sửa luồng ghi bổ sung, nên xử lý luôn cách báo lỗi trước và sau khi giao dịch hoàn tất.

## Bốn lỗi ưu tiên trước phát hành

### 1. Sửa giờ uống làm thay đổi lượng chất đã lưu

Màn Sửa lần uống nhập tay đưa lượng cũ qua hàm định dạng hiển thị rồi đọc ngược chuỗi đó khi lưu. Với hồ sơ giả lập 30 tuổi, phép kiểm bằng engine cho một dòng vitamin D **100,4 µg** có một cờ vượt giới hạn. Hàm định dạng trả **100**, và khi tính lại với 100 µg thì cờ biến mất. Người dùng chỉ cần sửa giờ cũng đi qua đường ghi này. [Nạp lượng vào ô sửa](../app/lib/ui/supplements/view_models/supplement_dose_view_model.dart#L299) · [Định dạng số](../app/lib/domain/number_format.dart#L6)

**Nghiệm thu:** tạo lần uống trên, đổi giờ rồi mở lại. Lượng, đơn vị, dạng chất và cờ vượt phải giữ nguyên. Thêm ca sửa tên và ca người dùng chủ động đổi lượng.

### 2. Hoàn tác sau khi sửa xóa cả lần uống

Mở lần uống đã có → đổi giờ → Lưu → Hoàn tác. Màn sửa truyền ID bản ghi cũ vào cùng hàm hoàn tác dùng khi tạo mới. Hàm này gọi `deleteDose`, khiến lần uống biến mất và phần kho đã trừ được trả lại. [Nút Hoàn tác](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L108) · [Lệnh xóa theo ID](../app/lib/ui/supplements/view_models/supplement_dose_view_model.dart#L387)

**Nghiệm thu:** sau khi sửa rồi hoàn tác, đối chiếu ID, giờ, dòng chất, liên kết lịch và số dư từng hộp với trạng thái trước khi sửa. Chạy thêm ca tạo mới rồi hoàn tác để bảo toàn hành vi xóa lần vừa ghi.

### 3. DSLD có thể cộng hai lượng của cùng chất vào một khẩu phần

Trong thư viện đóng gói, sản phẩm DSLD **2955**, khẩu phần `2 Capsule(s)`, có hai dòng canxi **400 mg** và **1.200 mg** thuộc cùng nhóm đối tượng. Vitamin D cũng có hai dòng **133 IU** và **400 IU**. Mapper trả nguyên danh sách khi chỉ có một nhóm. Nếu người dùng xác nhận cả hai dòng canxi, một khẩu phần được ghi thành **1.600 mg**. Dữ liệu này chưa đủ để tự chọn lượng đúng. [Xử lý nhóm DSLD](../app/lib/domain/dsld_ingredient_mapper.dart#L100) · [Xác nhận hàng loạt](../app/lib/ui/supplements/view_models/confirm_ingredients_view_model.dart#L133) · [Cộng lượng vào nhật ký](../packages/health_engine/lib/src/intake_line.dart#L70)

**Nghiệm thu:** dùng fixture có cùng cấu trúc với sản phẩm 2955. Nút xác nhận tất cả phải để lại các dòng mâu thuẫn cho người dùng đối chiếu nhãn. Khi ghi một khẩu phần, kiểm cả lượng đã lưu lẫn lượng dùng để xét giới hạn.

### 4. App có thể tạo bản sao lưu mà chính app không khôi phục được

Android cho ghi tệp sao lưu vượt **50 MiB**, nhưng bộ chọn tệp dừng đọc khi vượt mức đó. Một giới hạn độc lập áp dụng cho SQLite **sau giải nén**: bộ khôi phục từ chối dữ liệu vượt **512 MiB**, trong khi bộ tạo bản sao không kiểm kích thước này. Nhật ký nén tốt có thể vướng giới hạn thứ hai dù tệp được chọn thành công. Phát hiện dựa trên hai đường mã tạo và đọc bản sao. [Lưu và chọn tệp Android](../packages/platform_bridge/android/src/main/kotlin/dev/platformbridge/platform_bridge/FileAccessHost.kt#L35) · [Mã hóa và giải mã](../packages/journal_db/lib/src/backup_codec.dart#L69)

**Nghiệm thu:** kiểm đúng ngưỡng và vượt một byte ở cả hai giới hạn. Mọi bản sao app báo tạo thành công phải đi được qua luồng chọn tệp và khôi phục với đúng mật khẩu trên thiết bị hỗ trợ. Nếu từ chối vì kích thước, báo ngay lúc tạo.

## Tính nhất quán khi ghi và độ tin cậy của test

### 5. Màn ghi bổ sung xử lý giống nhau hai tình huống cần hành động khác nhau

- **Ghi thất bại:** repository có thể trả `Ok(DoseLogged(feedback.failed: true))`. UI nhận `Ok`, rung phản hồi và đóng form rồi mới báo lỗi. Người dùng mất nội dung cần thử ghi lại. [Kết quả lỗi](../app/lib/data/repositories/supplement_dose_repository.dart#L78) · [Nhánh đóng màn](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L87)
- **Đã ghi, tải báo cáo thất bại:** sau khi lưu lần uống và trừ kho, repository đọc lại báo cáo trong cùng khối bắt lỗi. Lỗi đọc có thể bị trả thành lỗi lưu. Nếu người dùng thử lại lần uống ngoài lịch, nhật ký và kho có thể bị ghi lần hai. [Đọc sau khi ghi](../app/lib/data/repositories/supplement_dose_repository.dart#L252)

**Nghiệm thu:** chủ động gây lỗi trước khi ghi và sau khi giao dịch hoàn tất. Ca đầu phải giữ form để thử lại, nhật ký và kho giữ nguyên. Ca sau phải trả ID đã ghi, có đúng một lần uống và một lần trừ kho, cho phép tải lại báo cáo.

### 6. CSDL bộ nhớ dùng trong test không hoàn tác khi giao dịch lỗi

Hợp đồng `transaction` yêu cầu hoàn tác toàn bộ và chỉ báo thay đổi sau khi giao dịch thành công. Bản bộ nhớ gọi thẳng `action()`, trong khi helper test giao diện dùng bản này mặc định. Vì vậy test UI dùng bản bộ nhớ chưa chứng minh được tính nguyên tử của luồng ghi nhóm. [Hợp đồng và bản bộ nhớ](../packages/journal_db/lib/src/repository.dart#L156) · [Cấu hình test](../app/test/helpers/pump_app.dart#L108)

**Nghiệm thu:** dùng Drift và SQLite mã hóa để ghi một nhóm, gây lỗi ở lần ghi thứ hai. Kiểm số lần uống, các lần theo lịch, số dư từng hộp và sự kiện thay đổi sau khi quay lui.

### 7. Quy tắc dùng hộp hết hạn được triển khai ở nhiều nơi

Luồng ghi nhóm mô phỏng tồn kho để quyết định lúc nào hỏi người dùng. Drift và bản bộ nhớ cũng tự phân loại hộp và quyết định phần trừ. Khi thay đổi quy tắc, lời hỏi trên UI có thể lệch với giao dịch thực tế. [Kiểm trước khi ghi nhóm](../app/lib/data/repositories/supplement_dose_repository.dart#L189) · [Drift](../packages/journal_db/lib/src/drift_repository.dart#L1218) · [Bản bộ nhớ](../packages/journal_db/lib/src/repository.dart#L885)

**Nghiệm thu:** dùng chung các ca còn hộp hợp lệ, chỉ còn hộp hết hạn và nhiều lần uống dùng chung một sản phẩm. Đối chiếu quyết định hỏi, hộp bị trừ và phần thiếu giữa bước xem trước với lúc ghi. Có thể dùng một hàm thuần cho phần quyết định và giữ thao tác cập nhật kho trong giao dịch.

### 8. Test kiến trúc bỏ sót phụ thuộc chéo giữa các tính năng

Đếm được **21 dòng import hoặc export** giữa các thư mục tính năng. Trong đó **9 dòng** thuộc màn Home ghép các tab. Ngoài Home, ViewModel chi tiết sản phẩm dùng ViewModel sửa lịch và màn Nhật ký dùng trực tiếp màn sửa món. Cả 12 test kiến trúc vẫn qua. [Luật phụ thuộc](architecture.md#L82) · [Chi tiết sản phẩm](../app/lib/ui/supplements/view_models/product_detail_view_model.dart#L20) · [Nhật ký](../app/lib/ui/diary/widgets/diary_screen.dart#L14)

**Nghiệm thu:** thống nhất phạm vi ngoại lệ cho phần ghép tab. Test phải phát hiện cạnh phụ thuộc mới qua cả đường dẫn tương đối và `package:wholewell/...`. Giảm dần các cạnh hiện có khi chuyển điều hướng về routing hoặc đưa thành phần dùng chung về đúng nơi.

## Hiệu năng và bộ nhớ

### 9. Tìm chất vượt giới hạn gần nhất có chi phí tăng theo bình phương

Khi có nhiều cờ chưa đọc, màn Hôm nay xét lại từng đoạn nhật ký bắt đầu từ đầu ngày. Trong phép đo riêng hàm trên Dart VM Windows, với hai chất cùng vượt ở mục cuối, **500 mục mất 73 ms**, **1.000 mục mất 268 ms**. Đây là số mục trong *một ngày* và là số đo của hàm trên máy phát triển. [Vòng lặp](../app/lib/domain/latest_ul_crossing.dart#L22) · [Nơi màn Hôm nay gọi](../app/lib/ui/today/view_models/today_view_model.dart#L337)

**Nghiệm thu:** so kết quả trước và sau tối ưu trên cùng fixture, kể cả trường hợp hai chất vượt cùng lúc. Dùng tổng lũy kế sau bước sắp giờ và đo lại với 100, 500, 1.000 mục trên cùng môi trường.

### 10. Xuất JSON giữ nhiều bản dữ liệu trong RAM cùng lúc

Repository đọc toàn bộ các bảng vào bộ nhớ. App tiếp tục dựng chuỗi JSON có thụt dòng trên isolate giao diện, mã hóa UTF-8 rồi sao chép sang `Uint8List` để lưu. Nguy cơ đứng màn hình hoặc hết RAM tăng theo kích thước nhật ký. Đỉnh RAM và ngưỡng gây lỗi trên Android còn cần đo. [Đọc toàn bộ bảng](../packages/journal_db/lib/src/drift_repository.dart#L1600) · [Dựng JSON và tạo mảng byte](../app/lib/data/repositories/backup_repository.dart#L175)

**Nghiệm thu:** đo thời gian xuất, đỉnh RAM và độ trễ giao diện với nhật ký giả lập kích thước tăng dần trên cùng thiết bị. Nếu chuyển sang đọc theo lô và ghi nối tiếp, đối chiếu đủ bảng, đủ hàng, giá trị và JSON hợp lệ.

## Phạm vi kiểm chứng

- Hai lượt audit quét 360 tệp mã nguồn và script, thống kê 211 tệp Dart trong thư mục `lib` sau khi loại mã sinh `.g.dart` và l10n. Các luồng trên được đọc sâu. Khoảng trống còn lại gồm kiểm thủ công từng dòng, test Android native, golden Linux và đo heap trên thiết bị.
- `verify_pack.py` qua. App và bảy package có tổng cộng **983 test qua**, một ca ở app được bỏ qua. Các lệnh test Flutter trong lượt này loại golden. Bộ 12 test kiến trúc chạy lại riêng và đều qua.
- `flutter analyze --no-pub` trong `app/` trả mã 1 với hai lint mức `info` ở tệp cục bộ chưa được Git theo dõi `app/tool/stress/seed_main.dart`, dòng 155 và 176. Chủ dự án có thể xử lý khi đưa công cụ stress vào repo.
