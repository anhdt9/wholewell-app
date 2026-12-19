# Đặc tả: Nhập bằng giọng nói (trên máy)

Trạng thái: Đã duyệt (chủ dự án gộp PR #307 ngày 18/12/2026)
Thiết kế UX: [docs/design/voice-input.md](../design/voice-input.md)
Thứ tự MVP: giai đoạn 1 theo [plan](../plan.md) (bảng tính năng, dòng "Nhật ký ăn": "giọng nói (trên máy)"); rủi ro "Giọng nói tiếng Việt trên máy", phương án dự phòng "Ẩn tính năng"; chủ dự án giao làm 18/12/2026

## Mục tiêu

Ở ô tìm của Ghi món, người dùng nói tên món thay vì gõ; chữ nhận được điền vào ô tìm như khi gõ. Âm thanh không rời máy.

## Người dùng và tình huống

- Đang cầm bát cơm một tay, mở Ghi món, bấm micro, nói "phở bò", danh sách kết quả hiện như gõ.

## Ràng buộc

- **Chỉ nhận dạng trên máy.** Dùng `SpeechRecognizer.createOnDeviceSpeechRecognizer`, chỉ từ **Android 13 (API 33)** vì từ bản này mới hỏi được máy đã có gói tiếng Việt chưa (`checkRecognitionSupport`); Android 12 chỉ biết khi đã nghe xong mà báo lỗi ngôn ngữ (chốt 18/12/2026 khi code). **Không** dùng `SpeechRecognizer.createSpeechRecognizer` mặc định hay `RecognizerIntent` (có thể gửi âm thanh lên máy chủ của Google). Không dùng plugin `speech_to_text` nếu không ép được bộ nhận dạng trên máy.
- **Không AI tạo sinh** (quyết 12/12/2026): không dùng chế độ Advanced của ML Kit GenAI Speech Recognition (chạy Gemini). Chế độ Basic là mô hình nhận dạng truyền thống; chỉ cân nhắc nếu `SpeechRecognizer` trên máy không có tiếng Việt (câu hỏi 2).
- Chỉ điền chữ vào ô tìm. **Không** tách số lượng, khẩu phần, bữa từ câu nói; không tự ghi món. Người dùng vẫn chọn món và lượng như khi gõ.
- Máy không có bộ nhận dạng trên máy, không có gói tiếng Việt, hoặc Android dưới 13: **ẩn nút micro** (phương án dự phòng của plan). Gói tiếng Việt có nhưng chưa tải: cũng ẩn nút; app không tự tải (câu hỏi 3, theo đề xuất).
- Quyền micro: xin lúc bấm micro lần đầu, từ chối thì giữ ô tìm như cũ, có dòng giải thích; không xin lúc mở app.
- App không ghi, không lưu âm thanh.

## Nguồn

Không có con số hay quy tắc dinh dưỡng mới. Nền tảng: [SpeechRecognizer](https://developer.android.com/reference/android/speech/SpeechRecognizer) (`createOnDeviceSpeechRecognizer`, `isOnDeviceRecognitionAvailable`, `checkRecognitionSupport`), [RecognitionSupport](https://developer.android.com/reference/android/speech/RecognitionSupport) (`getInstalledOnDeviceLanguages`, `getSupportedOnDeviceLanguages`).

**Thử ngày 18/12/2026:** Trên S24 Ultra (SM-S928B, API 37), ứng dụng thử hỏi `checkRecognitionSupport` cho `vi-VN`. Ban đầu tiếng Việt chỉ có trong danh sách có thể tải. Sau khi yêu cầu hệ thống tải và nhận kết quả thành công, kiểm tra lại thấy tiếng Việt trong danh sách đã cài. App phải hỏi từng máy lúc chạy.

Ứng dụng thử dùng `createOnDeviceSpeechRecognizer`, nhận âm thanh PCM đơn kênh 16 kHz qua `EXTRA_AUDIO_SOURCE`, không khai quyền micro hay Internet. Với cùng 20 tên món phát theo nhịp thời gian thực, giọng tổng hợp eSpeak NG khớp 4/20, giọng Piper vais1000 khớp 12/20 (bỏ qua hoa thường và dấu câu cuối, giữ dấu tiếng Việt). Ở lượt Piper, 5 tên ra chữ khác, 3 tên không có kết quả. Ví dụ “xôi đậu xanh” ra “sôi đậu xanh”, “phở bò” không có kết quả. Thử nghiệm xác nhận đường nhận dạng trên máy hoạt động. Còn kiểm tra người nói thật qua micro trong luồng Ghi món.

## Thiết kế kỹ thuật

- **Interface:** `SpeechInputService` (`app/lib/data/services/speech_input_service.dart`, kèm `FakeSpeechInputService`): `Future<bool> isAvailable()` (đã có gói tiếng Việt trên máy), `Future<bool> ensurePermission()`, `Stream<SpeechEvent> listen()` (chữ tạm, chữ cuối, lỗi; đóng sau chữ cuối hay lỗi), `stop()`, `cancel()`. Kênh Pigeon trong `app/pigeons/messages.dart`; phần Kotlin chỉ gọi `createOnDeviceSpeechRecognizer` với `EXTRA_LANGUAGE = "vi-VN"`.
- **Luồng:** mở Ghi món → ViewModel hỏi `isAvailable()` một lần → có thì ô tìm có nút micro → bấm → (xin quyền nếu cần) → đang nghe (chữ tạm hiện mờ trong ô) → chữ cuối điền vào ô, chạy tìm như gõ → người dùng chọn món.
- **Dữ liệu:** không có bảng mới, không lưu gì.
- **Lỗi và biên:** không nghe thấy gì sau vài giây, lỗi nhận dạng, bị gọi đến giữa chừng → dừng, ô giữ chữ cũ, báo ngắn "Không nghe rõ, thử lại hoặc gõ tên món". Rời màn → `cancel()`.

## Tiêu chí đạt

- [ ] Máy có tiếng Việt trên máy: có nút micro ở ô tìm Ghi món; chữ cuối điền vào ô và ra kết quả như gõ.
- [ ] Máy không có (giả bằng `FakeSpeechInput.unavailable`): không có nút micro, màn như cũ.
- [ ] Từ chối quyền micro: không lỗi, có dòng giải thích, gõ vẫn dùng được.
- [ ] Code Kotlin không gọi `createSpeechRecognizer` mặc định hay `RecognizerIntent` (luật kiểm toán đọc mã nguồn).
- [ ] Không có tệp âm thanh nào được ghi (test kiểm service).

## Ngoài phạm vi

- Nói cả câu "hai bát phở bò bữa trưa" để tự ghi (cần bộ tách câu; làm sau nếu cần, vẫn theo quy tắc, không AI tạo sinh).
- Giọng nói ở ô tìm khác (bổ sung, hoạt động): làm sau khi Ghi món chạy tốt.
- iOS.

## Câu hỏi còn mở

1. Đồng ý giới hạn bản đầu: chỉ điền chữ vào ô tìm của Ghi món?
2. Nếu S24 không có tiếng Việt trên máy qua `SpeechRecognizer`: ẩn tính năng (đề xuất), hay thử chế độ Basic của ML Kit GenAI Speech Recognition (thư viện alpha, cần xác minh có tiếng Việt và không gửi dữ liệu ra ngoài)?
3. Gói tiếng Việt có nhưng chưa tải (`needsDownload`): app gọi `triggerModelDownload` (hệ thống tải qua Google Play), hay chỉ hướng dẫn người dùng tự tải trong cài đặt máy? Đề xuất: hướng dẫn, app không tự tải.
