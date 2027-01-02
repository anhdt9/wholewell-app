# Đặc tả: Đọc to khi đến giờ uống

Trạng thái: Đã duyệt (chủ dự án, 02/01/2027, theo cả bốn đề xuất)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/doc-to-nhac-uong.md](../design/doc-to-nhac-uong.md)
Thứ tự MVP: bổ sung theo yêu cầu của chủ dự án

## Mục tiêu

Đến giờ uống bổ sung, máy đọc to giờ, tên sản phẩm và lượng đã đặt trong thời gian biểu, để người dùng biết cần uống gì mà không phải cầm máy. Tên tiếng Anh đọc bằng giọng Anh, phần tiếng Việt đọc bằng giọng Việt, tên tiếng khác đọc bằng giọng của tiếng đó.

Ví dụ lúc 07:30:

| Phần | Chữ | Giọng |
|---|---|---|
| 1 | Đến giờ uống, 7 giờ 30. | Việt |
| 2 | Life Extension Calcium Citrate with Vitamin D | Anh |
| 3 | 2 viên nang. | Việt |

## Người dùng và tình huống

- Đang nấu ăn, điện thoại để trên bàn: nghe là biết uống gì, mấy viên.
- Người mắt kém hoặc không đọc được tên tiếng Anh trên hộp.

## Ràng buộc

- **Tùy chọn, mặc định tắt.** Người xung quanh nghe được tên sản phẩm, nên người dùng phải tự bật. Màn cài đặt nói rõ điều này.
- **Chỉ dùng giọng đọc có sẵn trên máy.** App bỏ qua giọng cần mạng (`Voice.isNetworkConnectionRequired`) và giọng chưa tải về. Không dịch vụ đọc trên mạng, không AI tạo sinh, không nhúng thêm bộ giọng vào app.
- Chữ cần đọc được chuyển cho bộ đọc của máy (Google hoặc Samsung). Chính sách quyền riêng tư ghi thêm điều này.
- Chỉ đọc lượng người dùng đã đặt. Không thêm lời khuyên, không nói đủ hay thiếu.
- Không đọc khi máy để im lặng hoặc rung, đang bật Không làm phiền, đang có cuộc gọi. Thông báo vẫn hiện như cũ.

## Nguồn

Không có con số hay quy tắc dinh dưỡng mới. Nền tảng (tra 02/01/2027):

- [TextToSpeech](https://developer.android.com/reference/android/speech/tts/TextToSpeech), [Voice](https://developer.android.com/reference/android/speech/tts/Voice): chọn giọng theo ngôn ngữ, biết giọng nào cần mạng; từ Android 11 phải khai `TTS_SERVICE` trong `<queries>`.
- [Giới hạn âm thanh chạy nền của Android 17](https://developer.android.com/about/versions/17/changes/bg-audio): app không hiện trên màn hình mà phát tiếng thì phải có dịch vụ nền đang chạy, loại `shortService` không tính; thiếu thì máy tắt tiếng mà không báo lỗi. S24 đang chạy Android 17.
- [Mở dịch vụ nền từ báo thức](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start): báo thức đúng giờ theo yêu cầu của người dùng được phép.

## Đọc đúng tiếng

Bộ đọc chỉ phát âm đúng khi được giao đúng ngôn ngữ, nên app tách câu thành từng đoạn rồi gọi giọng riêng cho mỗi đoạn.

1. Câu của app, giờ, số lượng và đơn vị: luôn là tiếng Việt.
2. Tên sản phẩm, xét theo thứ tự:
   - Chữ Nhật (kana), Hàn, Trung, Nga, Thái: theo loại chữ. Tên có cả kana và chữ Hán là tiếng Nhật.
   - Từ có dấu riêng của tiếng Việt (ă, đ, ơ, ư, dấu hỏi, ngã, nặng…): tiếng Việt. Từ không dấu đứng ngay sau một từ tiếng Việt và viết đúng khuôn âm tiết tiếng Việt cũng là tiếng Việt ("Sữa **non** trẻ").
   - Còn lại: tiếng Anh. Phần lớn nhãn trong thư viện là hàng Mỹ.
3. Viết lại cho dễ đọc trước khi giao: "1000 IU" thành "1000 I U", "mcg" thành "micrograms", bỏ ® và ™, "D3+K2" thành "D3, K2". Chỉ đổi chữ để đọc, không đổi tên đã lưu.

**Giới hạn cần biết:** tên tiếng Pháp, Đức, Tây Ban Nha viết bằng chữ cái Latin thường không phân biệt chắc chắn được với tiếng Anh, và tên hãng tự đặt thì không có cách đọc chuẩn. Vì vậy Chi tiết sản phẩm có dòng **"Giọng đọc tên"**: Tự động (mặc định), Việt, Anh, Pháp, Đức, Tây Ban Nha, Nhật, Hàn, Trung; kèm nút **"Nghe thử"**. Nghe sai thì đổi một lần, app nhớ cho sản phẩm đó.

Máy thiếu giọng của một tiếng:

- Thiếu giọng Việt: không bật được, màn cài đặt có nút mở phần tải giọng của máy.
- Thiếu giọng Anh: vẫn bật được, báo "Tên tiếng Anh sẽ đọc bằng giọng Việt" kèm nút tải.
- Thiếu giọng khác: đọc tên bằng giọng Anh, báo ở dòng "Giọng đọc tên".

App không tự tải giọng.

## Thiết kế kỹ thuật

- **Dữ liệu:** lược đồ CSDL 20 (sau bản 19 của PR #391): `products.speech_lang` (trống là tự động). Công tắc lưu ở `ui_state`, khóa `reminder_speech` (không có là tắt), như các công tắc khác của màn Nhắc giờ nên không cần thêm cột. Có trong sao lưu; bản sao lưu cũ nhận giá trị mặc định.
- **Tách đoạn ở Dart:** `app/lib/domain/reminder_speech.dart`, hàm thuần, trả danh sách đoạn (ngôn ngữ, chữ). Tính khi đồng bộ lịch nhắc rồi gửi kèm từng lịch qua Pigeon. Tắt tùy chọn thì không gửi và xóa phần đã lưu. Phía Android không tự đoán ngôn ngữ.
- **Interface:** `SpeechOutputService` (kèm `FakeSpeechOutputService`): hỏi giọng đã có, nghe thử, dừng, mở phần tải giọng.
- **Android:** `ReminderSpeechService`, dịch vụ nền loại `mediaPlayback`, chạy khi chuông đến và tự tắt khi đọc xong, tối đa 60 giây. Nó dùng chính thông báo nhắc uống, không thêm thông báo thứ hai. Thêm quyền `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK` (không hỏi người dùng).
- **Luồng:** chuông → hiện thông báo như cũ → tiếng thông báo xong thì đọc → đọc hết thì tắt dịch vụ. Dùng âm lượng thông báo; nhạc đang phát thì nhỏ lại trong lúc đọc.
- **Nhiều sản phẩm một giờ:** câu mở đầu đọc một lần, rồi lần lượt từng sản phẩm kèm lượng, nghỉ ngắn ở giữa.
- **Dừng đọc:** bấm "Đã uống", "Nhắc sau 30 phút", gạt thông báo, hoặc mở app. "Nhắc sau 30 phút" tới giờ thì đọc lại.
- **Lỗi:** bộ đọc không mở được, máy không cho chạy dịch vụ: bỏ qua phần đọc, thông báo không bị ảnh hưởng, ghi nhật ký lỗi không kèm tên sản phẩm.
- **Quy tắc chạy nền:** AGENTS.md đang ghi chỉ có một việc chạy nền. Tính năng này thêm việc thứ hai, nên cần ADR 0017 và sửa dòng đó trong cùng PR.

### Thử trước khi code phần còn lại

Tài liệu Android không nói giới hạn âm thanh của Android 17 tính cho app hay cho bộ đọc, nên làm bản thử nhỏ trước:

1. Trên S24, khóa máy, app đã đóng: chuông đến có đọc thành tiếng không. Nếu bị tắt tiếng thì cho bộ đọc xuất ra tệp tạm rồi app tự phát và xóa tệp.
2. Máy có sẵn giọng Việt và Anh dùng không cần mạng không.
3. Đổi giọng giữa các đoạn mất bao lâu.

Cả hai cách ở bước 1 đều không được thì dừng và báo chủ dự án.

**Kết quả trên S24 (Android 17, 02/01/2027):** khóa máy, app đã đóng, cả hai cách đều đọc thành tiếng. Cách xuất ra tệp có lúc mất phần "2 viên nang" ở cuối câu, nên chọn cách đọc trực tiếp.

## Tiêu chí đạt

- [ ] Mặc định tắt; tắt thì không mở bộ đọc, không lưu đoạn đọc.
- [ ] 07:30, "Life Extension Calcium Citrate with Vitamin D", 2 viên nang ra đúng ba đoạn như bảng ở trên.
- [ ] Bảng test ít nhất 40 tên (Anh, Việt, lẫn hai tiếng, Nhật, Hàn, Trung, tên có IU, mcg, D3, B12, CoQ10) tách đúng đoạn và đúng tiếng.
- [ ] Lượng đọc ra luôn bằng lượng của lịch, kể cả nửa viên và 1,5 viên.
- [ ] Đổi "Giọng đọc tên" thì lần nhắc sau dùng giọng đó.
- [ ] Không bao giờ chọn giọng cần mạng.
- [ ] Im lặng, rung, Không làm phiền, đang gọi: không đọc, thông báo vẫn hiện.
- [ ] Bấm nút trên thông báo thì dừng đọc ngay.
- [ ] Trên S24: app đã đóng, máy khóa, vẫn đọc. Chủ dự án nghe 20 tên sản phẩm thật và xác nhận đọc đúng.

## Bổ sung: tên ngắn khi đọc

Trạng thái phần này: Nháp (chủ dự án yêu cầu 02/01/2027)

Tên trên nhãn thường dài, nghe lâu và khó nhận ra. Người dùng tự gõ tên ngắn cho từng sản phẩm, ví dụ "Life Extension Calcium Citrate with Vitamin D" đọc là "Canxi". Lúc 07:30 máy đọc: "Đến giờ uống, 7 giờ 30. Canxi. 2 viên nang."

- **Chỗ gõ:** ô "Tên khi đọc" ở đầu bảng "Giọng đọc tên". Để trống thì đọc tên đầy đủ như hiện nay. App không tự đặt hay gợi ý tên ngắn.
- **Chỉ dùng để đọc.** Thông báo, thời gian biểu, kho và mọi màn khác vẫn hiện đúng tên trên nhãn.
- **Giọng:** chọn giọng áp dụng cho chữ sẽ được đọc. Để Tự động thì app nhận tiếng theo tên ngắn: "Canxi" đọc bằng giọng Việt. "Nghe thử" đọc đúng chữ đang gõ, kể cả khi chưa lưu.
- **Giới hạn:** tối đa 60 ký tự, bỏ khoảng trắng hai đầu. Phải có ít nhất một chữ hoặc số, nếu không thì báo lỗi ngay ở ô.
- Sửa tên sản phẩm không làm mất tên ngắn. Hai sản phẩm được đặt trùng tên ngắn: app vẫn đọc cả hai như đã gõ.
- **Dữ liệu:** lược đồ CSDL 21, thêm cột `products.speech_name` (trống là đọc tên đầy đủ). Có trong sao lưu; bản sao lưu cũ nhận giá trị trống. Giọng và tên ngắn lưu trong cùng một lần ghi.
- **Android:** không đổi, vì câu đọc đã được tách sẵn ở Dart.
- **Chính sách quyền riêng tư:** thêm "hoặc tên ngắn bạn đặt" vào câu về bộ đọc của máy.

Tiêu chí đạt:

- [ ] Đặt "Canxi": câu đọc có đúng ba đoạn, đều giọng Việt; thông báo vẫn hiện tên đầy đủ.
- [ ] Xóa tên ngắn: đọc lại tên đầy đủ.
- [ ] Nghe thử đọc chữ đang gõ; đóng bảng mà chưa lưu thì không đổi gì.
- [ ] Lưu xong thì lần nhắc kế tiếp dùng tên mới, không cần khởi động lại app.
- [ ] CSDL bản 20 và bản sao lưu cũ mở được, mọi sản phẩm đọc tên đầy đủ.

## Ngoài phạm vi

- Đọc nhắc uống nước, lịch tập, sắp hết hàng, cảnh báo vượt giới hạn.
- Trả lời bằng giọng nói ("đã uống rồi").
- iOS.

## Quyết định đã chốt (02/01/2027)

1. Chữ trên thông báo nhắc uống có thêm lượng đã đặt ("2 viên nang"), kể cả khi không bật đọc to. Thay quyết định 11/12/2026 (chỉ hiện tên). Vẫn không hiện tên chất hay hàm lượng.
2. Máy khóa vẫn đọc tên sản phẩm, vì màn hình khóa đã hiện tên.
3. Máy để rung, im lặng hoặc Không làm phiền thì không đọc.
4. Thêm dịch vụ chạy nền thứ hai, chỉ chạy trong lúc đọc (ADR 0017).
