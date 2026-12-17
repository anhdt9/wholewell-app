# WholeWell: rà soát logic các luồng

Ngày 17/12/2026 · Bản kiểm `main` tại `8e90506` · Đã sửa toàn bộ ở nhánh `fix/audit-logic-luong-1712` (chủ dự án duyệt 17/12/2026), xem bảng Kết quả ở cuối; phần mô tả giữ như lúc rà soát.

Phần lớn logic các luồng ổn. **Nên sửa bốn lỗi đầu trước khi phát hành:** mất bản sao lưu Drive mới tạo, sai đơn vị khi sửa lần uống của sản phẩm đã xóa, lịch không giờ cố định không nhận lần uống ghi tay, hai thông báo đè nhau.

| # | Vấn đề | Mức | Cách xác nhận | Loại việc |
|---|---|---|---|---|
| 1 | Bản sao lưu Drive mới bị xóa theo cờ chờ xóa cũ | Cao | Test tạm | Sửa lỗi; chữ báo mới cần duyệt |
| 2 | Sai đơn vị, dạng khi sửa lần uống của sản phẩm đã xóa hẳn | Cao | Test tạm | Sửa lỗi |
| 3 | Lịch không giờ cố định không nhận lần uống ghi tay | Cao | Test tạm | Sửa lỗi |
| 4 | Nhắc uống nước và nhắc hết hạn dùng chung mã thông báo | Cao | Đọc mã | Sửa lỗi |
| 5 | Lỗi gửi xuống phần Android không được thử lại | Vừa | Test tạm | Sửa lỗi |
| 6 | Lịch tập bắt đầu sau hơn 8 ngày có thể không nhắc | Vừa | Đọc mã | Sửa lỗi |
| 7 | Chỉ sửa giờ lần uống cũng trừ kho lại | Vừa | Test tạm | **Chủ dự án quyết** |
| 8 | Phần trăm omega-3 gấp đôi khi nhãn có dòng tổng | Vừa | Test tạm | Sửa lỗi, bổ sung đặc tả |
| 9 | Năm điểm nhỏ | Nhẹ | Đọc mã | Xem từng dòng |

"Test tạm" là test viết riêng cho lần rà soát này, chạy trên nhật ký bộ nhớ và bản giả của repo, đã xóa sau khi chạy. Khi sửa cần viết lại thành test chính thức theo phần Nghiệm thu.

## Nên sửa trước khi phát hành

### 1. Bản sao lưu Drive mới bị xóa theo cờ chờ xóa cũ

1. Người dùng xóa bản trên Drive lúc mất mạng. App ghi cờ chờ xóa kèm mã tài khoản.
2. Có mạng lại, người dùng kết nối cùng tài khoản và tạo bản sao lưu mới. Không bước nào kiểm cờ.
3. Lần mở app hoặc quay lại app kế tiếp, app đăng nhập im lặng, thấy đúng tài khoản và xóa mọi bản trên Drive.

Test tạm: trước khi quay lại app có 2 bản (bản cũ và bản vừa tạo), sau đó còn 0. Nếu sau đó người dùng mất máy mà không có tệp sao lưu riêng thì không khôi phục được.

[Xóa im lặng](../app/lib/data/services/drive_service.dart#L76) · [Tạo bản sao lưu](../app/lib/data/repositories/backup_repository.dart#L230) · [Nút kết nối, sao lưu Drive](../app/lib/ui/backup/widgets/backup_restore_screen.dart#L153)

**Cách sửa:** còn cờ thì phải xử lý xong (xóa các bản cũ hoặc bỏ cờ) trước khi tải bản mới lên. Kiểm ở repository, không chỉ khóa nút trên màn.

**Nghiệm thu:** xóa lỗi mạng, đăng nhập lại cùng tài khoản, tạo bản mới, gọi `checkState(fromResume: true)`: bản mới còn nguyên. Thêm ca bỏ cờ và ca đăng nhập tài khoản khác.

### 2. Sai đơn vị khi sửa lần uống của sản phẩm đã xóa hẳn

Xóa hẳn sản phẩm thì các lần uống cũ thành "ghi một lần" và [đặc tả product-delete](specs/product-delete.md) cho sửa lượng từng chất. Màn sửa lấy số trên nhãn nhưng hiện và lưu lại theo đơn vị của gói dữ liệu, bỏ đơn vị gốc, dạng và dấu "hợp chất".

| Dòng đã lưu | Ô nhập hiện | Sửa thành | App lưu | Đúng ra |
|---|---|---|---|---|
| Đồng 2 mg (2.000 µg) | 2 µg | 1 | 1 µg | 1.000 µg |
| Canxi carbonat 1.000 mg (400 mg canxi) | 1.000 mg | 500 | 500 mg canxi | 200 mg canxi |

Trường hợp đồng ghi thấp hơn 1.000 lần nên có thể làm mất cảnh báo vượt giới hạn. Lỗi vi phạm tiêu chí "0 lỗi đơn vị". Dòng không sửa thì được giữ nguyên, nhưng đơn vị hiện trên màn vẫn sai.

[Nạp và lưu dòng chất](../app/lib/ui/supplements/view_models/supplement_dose_view_model.dart#L534-L604) · [Đơn vị hiện ở ô nhập](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L599)

**Cách sửa:** hiện đúng đơn vị trên nhãn và nhân dòng đã lưu theo tỷ lệ số mới trên số cũ (cả lượng tính mức khuyến nghị lẫn lượng tính giới hạn).

**Nghiệm thu:** hai ca trong bảng qua đường xóa sản phẩm thật (`archiveProduct`, `deleteProduct`), thêm folate có axit folic, vitamin D theo IU và vitamin E theo từng dạng. Lượng, đơn vị, dạng và cờ vượt phải đúng sau khi lưu.

### 3. Lịch không giờ cố định không nhận lần uống ghi tay

[Thiết kế planner](design/planner.md) ghi lịch loại này "không dính khung giờ: lúc nào cũng Đã uống được". Khi ghi từ kho hoặc ghi nhanh, app vẫn khớp trong khoảng ±2 giờ quanh giờ nhắc.

Test tạm: lịch nhắc lúc 20:00, ghi tay 1 viên lúc 14:00. Lần uống thành "uống thêm" và lịch không có dấu. Tới 20:00 app vẫn nhắc, người dùng dễ uống hai lần.

[Tìm lịch khớp](../app/lib/data/repositories/supplement_dose_repository.dart#L495)

**Cách sửa:** lịch không giờ cố định khớp với mọi giờ trong cùng ngày. Nếu sản phẩm còn lịch có giờ nằm trong ±2 giờ thì ưu tiên lịch đó.

**Nghiệm thu:** ca trên phải thành lần theo lịch, kể cả khi lịch tắt nhắc. Thêm ca sản phẩm có cả lịch có giờ và lịch không giờ, và ca sát nửa đêm.

### 4. Nhắc uống nước và "Có hộp tới tháng hết hạn" đè nhau

Hai thông báo dùng chung mã 9003, nên thông báo tới sau thay thông báo đang hiện:

- Nhắc nước thay mất thông báo hết hạn. Hộp đó đã được ghi là đã báo nên không báo lại.
- Thông báo hết hạn (9 giờ sáng) thay mất nhắc nước cùng nút "Đã uống".
- Gỡ một thông báo cũng gỡ luôn thông báo kia.

[Mã của nhắc hết hạn](../app/android/app/src/main/kotlin/vn/wholewell/app/ReminderScheduler.kt#L46) · [Mã của nhắc nước](../app/android/app/src/main/kotlin/vn/wholewell/app/WaterReminderScheduler.kt#L20)

**Cách sửa:** đổi mã của nhắc hết hạn sang số chưa dùng (9001 tới 9004 đã dùng). Nên tách luôn số gốc 410.000 của mã yêu cầu mà hai bên đang dùng chung.

**Nghiệm thu:** test JVM kiểm mọi mã thông báo trong app khác nhau. Trên máy ảo, cho hai thông báo cùng hiện rồi gỡ từng cái.

## Mức vừa

### 5. Lỗi gửi xuống phần Android không được thử lại

App ghi nhớ "đã gửi" trước khi lệnh gửi xong và không bỏ ghi nhớ khi lỗi. Test tạm: cho lệnh báo lịch đã đánh dấu (`markHandled`) lỗi một lần, sau đó dữ liệu khác đổi thì app không gửi lại. Phần Android không biết lần uống đã đánh dấu nên chuông vẫn có thể kêu.

Thông báo "sắp hết" và "hết hạn" có cùng cách viết. Phần nước và buổi tập đã đặt lại đúng khi lỗi. [Đồng bộ nhắc giờ](../app/lib/config/app_coordinator.dart#L601-L631)

**Nghiệm thu:** với từng lệnh, lỗi lần đầu thì lần đồng bộ sau phải gửi lại.

### 6. Lịch tập bắt đầu sau hơn 8 ngày có thể không nhắc

Phần Android chỉ tìm buổi kế tiếp trong 8 ngày, tính cả hôm nay. Không thấy thì hủy chuông và không đặt lại cho tới khi mở app, khởi động lại máy hoặc đổi giờ máy. Nếu không có việc nào trong số đó xảy ra khi buổi đầu đã vào khoảng 8 ngày thì buổi đó không được nhắc. [Tìm chuông kế tiếp](../app/android/app/src/main/kotlin/vn/wholewell/app/WorkoutReminderLogic.kt#L48-L68)

**Cách sửa:** bắt đầu tìm từ ngày muộn hơn giữa hôm nay và ngày bắt đầu sớm nhất của các lịch.

**Nghiệm thu:** test JVM với lịch bắt đầu sau 9 và 30 ngày.

### 7. Chỉ sửa giờ lần uống cũng trừ kho lại

Mỗi lần sửa, app trả lại số đã trừ rồi trừ lại từ các hộp hiện có. Test tạm: ghi 2 viên khi chưa có hộp, thêm hộp 40 viên, đổi giờ lần uống. Kho còn 38 dù 40 là số người dùng vừa đếm. [Sửa lần uống](../packages/journal_db/lib/src/drift_repository.dart#L2032)

[Đặc tả label-scan-inventory](specs/label-scan-inventory.md) ghi cách "hoàn rồi trừ lại", nên đây không hẳn là lỗi.

**Cần chủ dự án quyết:** đề xuất chỉ trừ kho lại khi số lượng đổi; đổi giờ hay ghi chú thì giữ nguyên kho.

### 8. Phần trăm omega-3 gấp đôi khi nhãn có dòng tổng

App cộng mọi dòng có chữ EPA hoặc DHA. Nhãn ghi "Total EPA + DHA 600 mg", "EPA 360 mg", "DHA 240 mg" và dầu cá 2.000 mg thì app hiện 60% (1.200 mg), đúng ra là 30% (600 mg). [Tính phần trăm](../app/lib/domain/omega3_purity.dart)

**Cách sửa:** có dòng tổng thì chỉ dùng dòng đó. Bổ sung trường hợp này vào [đặc tả omega3-purity](specs/omega3-purity.md).

**Nghiệm thu:** nhãn trên ra 30%. Nhãn chỉ có dòng tổng hoặc chỉ có dòng riêng giữ kết quả như hiện nay.

## 9. Mức nhẹ

- **Hoàn tác thất bại thì không báo gì.** Các nút Hoàn tác của lần uống theo lịch bỏ qua kết quả, người dùng tưởng đã hoàn tác. [Hoàn tác lần uống](../app/lib/ui/schedule/view_models/scheduled_dose_actions.dart#L52) · [Hoàn tác bỏ qua](../app/lib/ui/schedule/view_models/unmarked_doses_view_model.dart#L106)
- **Không nhắc bù sau khi bật lại máy.** Máy tắt lúc 08:00, bật lại lúc 08:10 thì app chỉ đặt giờ uống bổ sung kế tiếp, dù khung 2 giờ vẫn còn. Muốn nhắc bù thì cần chốt trong đặc tả. [Xử lý khi máy bật](../app/android/app/src/main/kotlin/vn/wholewell/app/ReminderReceiver.kt#L39)
- **Màn mở qua nửa đêm giữ ngày cũ.** Màn khung giờ, tạm dừng lịch và chi tiết sản phẩm lấy "hôm nay" lúc mở màn, nên lưu sau 0 giờ vẫn áp dụng theo ngày trước. [Ví dụ](../app/lib/ui/schedule/view_models/time_slot_view_model.dart#L43)
- **Lưu ý sắt và kẽm vẫn hiện với cùng một viên.** Lưu ý canxi và sắt đã bỏ qua trường hợp này vì không tách giờ được. [Quy tắc theo ngưỡng](../packages/health_engine/lib/src/schedule.dart#L187)
- **Chỉ nêu cặp sản phẩm đầu.** Hai cặp sản phẩm cùng gặp lưu ý canxi và sắt ở cùng giờ thì cặp sau không được nêu. [Gộp theo giờ](../packages/health_engine/lib/src/schedule.dart#L162-L171)

Hai điểm cuối đổi logic engine, nên phải sửa cả `tools/reference_engine.py` và sinh lại fixtures.

## Phạm vi và giới hạn

**Đã đọc, không thấy lỗi logic đáng kể:** ghi và sửa món, món từ nhãn, món tự nấu, Nhật ký, ghi nước, ghi buổi tập, tổng kết tuần, tạm dừng lịch, dự kiến ngày hết, xuất báo cáo, mã hóa tệp sao lưu, đồng ý lần đầu, hồ sơ.

**Chưa đọc kỹ:** nhận chữ từ ảnh, phần lớn bộ đọc nhãn, tạo và giữ khóa CSDL, điều hướng, phần vẽ của các màn.

**Chưa chạy:** bộ test đầy đủ, `flutter analyze`, thử trên máy thật hay máy ảo. Mục 4 và 6 chưa được tái hiện trên Android.

## Kết quả (17/12/2026)

| # | Đã làm |
|---|---|
| 1 | `DriveService.upload` xóa bản cũ và bỏ cờ trước khi tải lên (đúng tài khoản); xóa và tải lên không chạy xen nhau. Không thêm chữ báo mới. |
| 2 | Ô nhập theo đơn vị trên nhãn; đổi số thì nhân theo tỷ lệ. Thêm dòng "Tính vào ngày: …" khi lượng tính khác số trên nhãn. |
| 3 | Lịch không giờ khớp cả ngày, ưu tiên lịch có giờ trong ±2 giờ. |
| 4 | Nhắc hết hạn dùng mã 9005, số gốc 430.000; mọi mã khai ở `NotificationIds.kt`. Máy ảo: hai thông báo cùng hiện, đóng nhắc nước thì nhắc hết hạn còn. |
| 5 | Bốn lệnh (sắp hết, hết hạn, đã đánh dấu, đóng thông báo) lỗi thì gửi lại lần đồng bộ sau, và không chặn lệnh khác. |
| 6 | Tìm buổi kế tiếp riêng cho từng lịch, từ ngày bắt đầu của lịch đó. Chỉ lấy ngày bắt đầu sớm nhất như đề xuất thì vẫn sót khi có lịch khác đang chạy mà sắp hết. |
| 7 | Chủ dự án chốt: chỉ tính lại kho khi số lượng đổi. |
| 8 | Đủ dòng EPA và DHA riêng thì cộng hai dòng đó, thiếu thì dùng dòng tổng. Không ưu tiên dòng tổng như đề xuất vì dòng "không gồm EPA, DHA" cũng có cả hai tên. |
| 9 | Hoàn tác lỗi thì báo "Chưa hoàn tác được." (cả món, nước, đặt nhắc, sửa lần uống); nhắc bù khi máy bật lại trong khung 2 giờ; màn khung giờ, tạm dừng, chi tiết sản phẩm theo ngày mới sau 0 giờ; sắt và kẽm cùng một viên không nhắc; nêu đủ mọi cặp sản phẩm. |
