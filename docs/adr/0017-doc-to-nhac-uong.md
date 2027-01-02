# ADR 0017: Dịch vụ nền đọc to lời nhắc uống

Trạng thái: Đã duyệt việc thêm dịch vụ nền (02/01/2027, quyết định 4 của [đặc tả doc-to-nhac-uong](../specs/doc-to-nhac-uong.md)); chi tiết thực hiện duyệt cùng PR.

## Quyết định

Khi chuông nhắc uống kêu và người dùng đã bật "Đọc to khi đến giờ uống", `ReminderReceiver` hiện thông báo như cũ rồi mở `ReminderSpeechService`, **dịch vụ nền loại `mediaPlayback`**, để đọc bằng bộ đọc có sẵn trên máy (`TextToSpeech`).

- Dịch vụ gắn với **chính thông báo nhắc uống**, không thêm thông báo thứ hai. Đọc xong hoặc bị dừng thì tách ra (`STOP_FOREGROUND_DETACH`), thông báo ở lại.
- Tự tắt khi đọc xong, dài nhất 60 giây. Không chạy lúc nào khác.
- Dart tách câu thành đoạn kèm tiếng (`reminder_speech.dart`) và gửi cùng lịch nhắc; Android chỉ chọn giọng và phát. Không mở Flutter engine, không đọc CSDL.
- Chỉ dùng giọng đã tải và không cần mạng. Không có giọng Việt thì không đọc.

Đây là việc chạy nền thứ hai của app, sau nút "Đã uống" ([ADR 0016](0016-ghi-nen-tu-thong-bao.md)). Việc khác vẫn cần quyết định riêng.

## Không chọn

- **Đọc ngay trong `BroadcastReceiver`:** chỉ có vài giây, và từ Android 17 app không hiện trên màn hình mà không có dịch vụ nền thì bị tắt tiếng.
- **Dịch vụ loại `shortService`:** không đủ để phát tiếng ở nền từ Android 17.
- **Xuất câu ra tệp rồi tự phát:** đã thử trên S24 ngày 02/01/2027, có lúc mất phần cuối câu ("2 viên nang"). Đọc trực tiếp thì đủ câu.
- **Giọng cần mạng, dịch vụ đọc bên ngoài:** gửi tên sản phẩm ra khỏi máy.

## Hệ quả

- Thêm quyền `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK` (không hỏi người dùng), và khai `TTS_SERVICE` trong `<queries>`. Phát hành trên Play phải khai lý do dùng `mediaPlayback`.
- Thông báo đang gắn với dịch vụ thì không gỡ được: mọi chỗ gỡ hay thay thông báo nhắc uống đều đi qua `ReminderScheduler.cancelNotice` hoặc dừng đọc trước. Sắp đóng thông báo thì dừng kiểu bỏ luôn (`STOP_FOREGROUND_REMOVE`): tách ra sau khi người dùng đã gạt thì Android 16 hiện và kêu lại nó.
- Dịch vụ không mở được hay bộ đọc lỗi: bỏ phần đọc, lời nhắc vẫn hiện. Nhật ký máy không ghi tên sản phẩm.
