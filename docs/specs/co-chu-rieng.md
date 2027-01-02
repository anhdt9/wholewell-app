# Đặc tả: Cỡ chữ riêng của app

Trạng thái: Đã duyệt (chủ dự án, 02/01/2027)
Thiết kế UX: [docs/design/co-chu-rieng.md](../design/co-chu-rieng.md)
Thứ tự MVP: chủ dự án yêu cầu 02/01/2027

## Mục tiêu

Người dùng chọn cỡ chữ riêng cho WholeWell mà không phải đổi cỡ chữ cả máy. Các mức giống hệt thanh cỡ chữ trong Cài đặt của chính máy đó.

## Người dùng và tình huống

- Để cỡ chữ máy nhỏ cho gọn nhưng muốn đọc số trong app to hơn, hoặc ngược lại.

## Ràng buộc

- Chưa chọn lần nào: app giữ nguyên như hiện nay, dùng cỡ chữ của máy.
- Đã chọn mức riêng thì app dùng mức đó, kể cả khi cỡ chữ máy đổi.
- Chỉ áp dụng trong app. Thông báo, widget màn hình chính, hộp thoại xin quyền do Android vẽ nên vẫn theo máy.
- Mọi màn dùng được ở mọi mức, từ nhỏ nhất tới 200%.

## Nguồn

Không có số liệu dinh dưỡng. Cách Android phóng chữ:

- Android gốc có bảy mức: 85%, 100%, 115%, 130%, 150%, 180%, 200% (danh sách `entryvalues_font_size`; đã đọc trong app Cài đặt của máy ảo Android 16 ngày 02/01/2027).
- Từ Android 14, chữ đã lớn sẵn phóng ít hơn chữ nhỏ ([Flutter: nonlinear font scaling](https://docs.flutter.dev/release/breaking-changes/android-14-nonlinear-text-scaling-migration); bảng quy đổi trong `FontScaleConverterFactory` của Android SDK 36.1). Ví dụ ở mức 200%, chữ 14 thành 26, chữ 30 thành 38.
- Samsung dùng thang riêng: 80%, 90%, 100%, 108%, 115%, 130%, 150%, 170%, 200% (danh sách `sec_entryvalues_8_step_font_size`; đã đọc trong app Cài đặt của S24, Android 17, One UI 9, ngày 02/01/2027). App Cài đặt của Samsung có cả danh sách của Android gốc; S24 đang ở 80%, mức chỉ có trong danh sách của Samsung, nên lấy danh sách này. Chưa đếm nấc trên thanh thật.

## Thiết kế kỹ thuật

- **Dữ liệu:** một giá trị trong trạng thái giao diện, cạnh lựa chọn Sáng/Tối. Không có giá trị là chưa chọn, dùng cỡ của máy. Không đổi lược đồ CSDL.
- **Các mức:** đọc danh sách mức từ app Cài đặt của máy lúc chạy: danh sách của Samsung trước, không có thì danh sách của Android gốc. Không đọc được cả hai thì dùng bảy mức của Android gốc.
- **Cách phóng:** hỏi Android kết quả phóng của mức đã chọn rồi áp cho toàn app, nên chữ trong app to đúng bằng khi đặt cả máy ở mức đó, kể cả cách phóng của Android 14.
- **Interface:** `TextScaleService` (danh sách mức, bảng phóng của một mức) qua Pigeon, có bản giả để test. App đặt `TextScaler` ở gốc, trên mọi màn, bảng đáy và hộp thoại. Hỏi máy ở luồng nền, song song với mở CSDL, nên không kéo dài lúc mở app (lần đầu mất khoảng 0,4 giây ở bản debug trên máy ảo).
- **Luồng:** kéo thanh, thả tay → lưu → cả app đổi ngay, không khởi động lại. Mở app thì đúng cỡ từ khung hình đầu, không nháy.
- **Lỗi và biên:**
  - lưu lỗi thì giữ cỡ cũ và báo, như lựa chọn Sáng/Tối;
  - mức đã lưu không có trong danh sách của máy (vd. khôi phục bản sao lưu từ máy khác): vẫn dùng đúng mức đó, thanh chọn chỉ vào mức gần nhất;
  - cài đặt "cỡ hiển thị" và "chữ đậm" của máy vẫn theo máy.

## Tiêu chí đạt

- [ ] Chưa chọn: app theo cỡ chữ máy, đổi cỡ chữ máy thì app đổi theo.
- [ ] Đã chọn: mọi màn, bảng đáy, hộp thoại theo mức đã chọn; đổi cỡ chữ máy thì app không đổi.
- [ ] Danh sách mức trong app trùng với thanh cỡ chữ của Cài đặt trên S24 và máy ảo Android 16.
- [ ] Ở từng mức, cỡ chữ trong app bằng cỡ khi đặt cả máy ở mức đó (đo trên máy ảo Android 11 và 16).
- [ ] Mở lại app vẫn đúng mức, không nháy cỡ cũ.
- [ ] Các màn chính không tràn ở mức nhỏ nhất và 200%.

## Ngoài phạm vi

- Đổi phông chữ, chữ đậm.
- Cỡ chữ của thông báo và widget.
- Cỡ riêng cho từng màn.

## Đã chốt

1. **Chỗ đặt** (duyệt 02/01/2027): tab Tôi, dòng "Cỡ chữ" ngay dưới "Giao diện", ghi mức đang chọn. Thanh trượt các mức như trong Cài đặt của máy nằm cùng hàng với tên dòng, không mở bảng (chủ dự án yêu cầu 02/01/2027, thay bảng có chữ mẫu).
2. **Chỉ một thanh cỡ chữ của app**, không có lựa chọn "Theo cỡ chữ của máy" (chủ dự án yêu cầu 02/01/2027).
