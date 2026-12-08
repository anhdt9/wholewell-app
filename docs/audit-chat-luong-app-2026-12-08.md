# Đánh giá chất lượng ứng dụng WholeWell

Ngày 08/12/2026 · Bản đã kiểm `96220b9` trên nhánh `feat/hom-nay-sliver`, đã gộp vào `main` tại `7b2491e`.

**WholeWell đủ vững để tiếp tục thử nội bộ. Trước khi phát hành rộng, cần sửa hai lỗi làm sai báo cáo ngày và xử lý bản nhật ký đọc được có thể còn sót khi xuất JSON.** Engine tính đúng vẫn có thể cho người dùng kết quả sai nếu đường nhập bỏ mất một chất hoặc biến số liệu còn thiếu thành số 0. Có thể sửa các lỗi này trong kiến trúc hiện tại.

## Các phát hiện cần xử lý

| Mục | Ưu tiên | Ảnh hưởng |
|---|---|---|
| 1 | Cao | Natri trên nhãn bổ sung có thể bị bỏ khỏi tổng ngày và cảnh báo. |
| 2 | Cao | Món thiếu số liệu năng lượng có thể hiện 0 kcal mà không báo thiếu. |
| 3 | Cao về quyền riêng tư | Bản xuất JSON có thể còn trong cache riêng sau khi tiến trình bị ngắt. |
| 4 | Vừa | Món “Cơm trắng” mặc định dùng dữ liệu cơm nấu có muối. |
| 5 | Vừa | Nhập nhãn DSLD có thể cộng trùng chất xơ tổng và chất xơ hòa tan. |
| 6 | Vừa | Khôi phục từ Drive đọc hết tệp vào RAM trước khi kiểm giới hạn dung lượng. |

### 1. Natri trên nhãn bổ sung bị nhận thành chất tự do

Đã tái hiện với nhãn giả `Sodium 200 mg`. Cả bộ đọc chữ và bộ nhập DSLD đều giữ tên và lượng nhưng trả mã chất rỗng. Nếu người dùng xác nhận nguyên trạng, dòng đã ghi đóng góp 0 mg vào tổng natri. Một ngày đã ghi 2.200 mg rồi uống thêm 200 mg vì thế có thể bỏ lỡ cảnh báo khi tổng thực tế là 2.400 mg. Thư viện DSLD đi kèm có **12.064 sản phẩm** có dòng `Sodium` dương theo mg. [Bộ nhận diện chất](../app/lib/domain/supplement_label_parser.dart#L116) · [Ánh xạ DSLD](../app/lib/domain/dsld_ingredient_mapper.dart#L277) · [Ghi dòng chất](../app/lib/domain/dose_lines.dart#L33)

**Tiêu chí kiểm lại.** Nhập nhãn trên bằng từng đường, xác nhận và ghi một khẩu phần. Với 2.200 mg đã có trong nhật ký, màn Hôm nay phải hiện 2.400 mg và cảnh báo vượt giới hạn.

### 2. Món thiếu số liệu năng lượng được tính là 0 kcal

Trong thư viện đóng gói, **59 món** có ít nhất một giá trị đạm, béo hoặc bột đường dương nhưng thiếu dòng năng lượng. Ví dụ, dầu ô liu `usda:748608` có 93,7 g chất béo/100 g. Ghi 10 g dầu đóng góp 9,37 g chất béo và 0 kcal vào báo cáo. Phần xem trước cộng danh sách năng lượng rỗng thành 0. Nhật ký coi năng lượng của mọi món thư viện là đã biết, nên Hôm nay cũng bỏ qua lời báo thiếu. [Xem trước khẩu phần](../app/lib/domain/label_food_builder.dart#L520) · [Trạng thái năng lượng](../packages/journal_db/lib/src/models.dart#L159) · [Tổng hợp ngày](../packages/health_engine/lib/src/assessment.dart#L395)

**Tiêu chí kiểm lại.** Giữ trạng thái “chưa rõ” từ thư viện qua phần chọn khẩu phần đến báo cáo ngày. Kiểm riêng một món có nguồn ghi rõ 0 kcal để giữ đúng số 0, và một món thiếu năng lượng để báo tổng ngày chưa đủ dữ liệu.

### 3. Tệp xuất JSON có thể còn lại sau khi tiến trình bị ngắt

App ghi nội dung nhật ký đọc được vào `wholewell-export.tmp` trong cache riêng, sau đó mới mở bộ chọn nơi lưu. Nếu Android kết thúc tiến trình khi bộ chọn đang mở, khối `finally` không chạy. Khi khởi động, app dọn ảnh nhãn tạm. Danh sách tệp của luồng “Xóa toàn bộ dữ liệu” cũng chưa bao gồm tệp xuất này. Phát hiện dựa trên đường mã. Tình huống ngắt tiến trình chưa được thử trên máy thật. [Xuất và dọn tệp](../app/lib/data/services/backup_file_service.dart#L59) · [Khởi tạo CSDL](../app/lib/config/bootstrap.dart#L106) · [Dọn ảnh khi mở app](../app/lib/config/bootstrap.dart#L283)

**Tiêu chí kiểm lại.** Dùng nhật ký giả, ngắt tiến trình lúc bộ chọn đang mở. Xác minh bản JSON tạm được dọn khi mở lại app và khi người dùng chọn xóa toàn bộ dữ liệu.

### 4. Một bát cơm trắng mặc định ghi 573 mg natri

Mã USDA `168935` có mô tả tiếng Anh kết thúc bằng `with salt` và chứa 382 mg natri/100 g trong thư viện đóng gói. Tên Việt “Cơm gạo tẻ trắng” bỏ mất chi tiết có muối. Sáu công thức dùng mã này, gồm “Cơm trắng” với bát mặc định 150 g. Người dùng ghi một bát cơm nấu không thêm muối vì thế có thể cộng 573 mg natri vào ngày đó. [Tên Việt của nguyên liệu](../tools/build_food_library.py#L45) · [Khẩu phần và thành phần cơm trắng](../tools/data/vn_recipes.json#L38)

**Tiêu chí kiểm lại.** Đối chiếu nguyên liệu USDA với cách nấu định mô tả cho cả sáu công thức. Tên món, khẩu phần và lượng natri phải nhất quán sau khi dựng lại thư viện.

### 5. DSLD giữ cả dòng chất xơ tổng và dòng thành phần

Với nhãn giả gồm `Dietary Fiber 5 g` và `Soluble Fiber 4 g`, OCR trả một dòng 5 g đúng theo đặc tả. DSLD gửi từng dòng qua bộ phân tích riêng nên trả hai dòng cùng mã chất xơ. Màn xác nhận yêu cầu kiểm dòng trùng, nhưng nếu người dùng xác nhận cả hai, nhật ký sẽ cộng thành 9 g. [Vòng lặp nhập DSLD](../app/lib/domain/dsld_ingredient_mapper.dart#L69) · [Quy tắc giữ dòng tổng](../app/lib/domain/supplement_label_parser.dart#L157) · [Test chất xơ](../app/test/fiber_test.dart#L29)

**Tiêu chí kiểm lại.** Đưa cùng nhãn qua cả OCR và DSLD. Sau khi xác nhận và ghi một khẩu phần, cả hai phải cho tổng chất xơ 5 g.

### 6. Drive kiểm dung lượng sau khi đã đọc hết tệp

Bộ chọn tệp trên máy giới hạn dung lượng trong lúc đọc. Đường Drive cộng từng khối tải xuống vào `BytesBuilder`, rồi bộ giải mã mới kiểm giới hạn 50 MiB. Một bản sao cũ vượt giới hạn có thể làm máy ít RAM đóng app trước khi kịp báo lỗi. Đây là rủi ro suy ra từ mã tải tệp. [Tải từ Drive](../app/lib/data/services/drive/google_drive.dart#L231) · [Kiểm dung lượng khi giải mã](../packages/journal_db/lib/src/backup_codec.dart#L152)

**Tiêu chí kiểm lại.** Với luồng tải giả lớn hơn 50 MiB, ngừng đọc ngay khi vượt ngưỡng và trả lỗi có thể hiển thị cho người dùng.

## Điểm mạnh và kết quả kiểm tra

Engine Dart thuần có bộ tính Python để đối chiếu. CSDL mã hóa có test giao dịch thật. Màn Hôm nay có test kiểm số lần dựng lại khi ghi nước, đổi bộ lọc, ghi món và cuộn danh sách. Khoảng trống kiểm thử đáng ưu tiên là đường đi từ nhãn hoặc món trong thư viện qua nhật ký đã lưu đến con số và cảnh báo người dùng nhìn thấy. [Test engine](../packages/health_engine/test/engine_test.dart) · [Test CSDL](../packages/journal_db/test/repository_test.dart) · [Test màn Hôm nay](../app/test/ui/today/today_rebuild_test.dart#L62)

| Kiểm tra trên Windows, Flutter 3.50.1 | Kết quả tại bản đã kiểm |
|---|---|
| Phân tích tĩnh `app` và `packages` | Sạch |
| Test Dart/Flutter của app và bảy package | 1.673 đạt, 12 bỏ qua |
| Test Kotlin/JVM của app và `platform_bridge` | 34 đạt |
| Dựng lại gói dữ liệu và ca kiểm thử bằng Python | Hai bản gói và bộ ca kiểm thử khớp nội dung đã commit |

Phạm vi rà gồm app Flutter, bảy package, Android/Kotlin, công cụ dựng dữ liệu và CI. Đợt này chưa chạy golden trên Linux, đo khung hình trên thiết bị thật hoặc khôi phục qua tài khoản Drive thật.
