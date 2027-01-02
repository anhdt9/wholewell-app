# Đặc tả: Bố cục thẻ lần uống kế tiếp

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/next-dose-card.md](../design/next-dose-card.md)
Thứ tự MVP: mục 80 trong docs/status.md

## Mục tiêu

Thẻ lần uống kế tiếp ở tab Hôm nay gọn và cân đối, cùng bố cục với thẻ Nước uống (chủ dự án yêu cầu 01/12/2026). Hiện nay icon nhỏ hơn các thẻ khác, "Xem tất cả ›" lơ lửng cạnh tiêu đề, tên sản phẩm và nút không thẳng lề với tiêu đề.

## Người dùng và tình huống

- Mở Hôm nay, thấy lần uống sắp tới và đánh dấu đã uống.

## Ràng buộc

- Quy tắc trong AGENTS.md. Không đổi hành vi: cùng nút, cùng chữ trên nút, cùng màn mở ra. Không đổi dữ liệu, engine.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- `_NextDoseCard` (`today_screen.dart`), khi còn lần uống chưa đánh dấu:
  - **Hàng đầu** như thẻ Nước uống: icon viên thuốc tròn 40 dp, cạnh đó hai dòng "Lần uống {giờ}" (cỡ `titleSmall`) và tên sản phẩm (`bodyMedium`, nhiều sản phẩm nối bằng dấu phẩy, tối đa 2 dòng rồi "…"), mũi tên › ở lề phải. Chạm hàng đầu mở màn Lần uống hôm nay (thay nút chữ "Xem tất cả ›").
  - **Nút** ("Đã uống", "Đã uống cả {n}", "Uống sớm?", "Đánh dấu") ở dưới, thẳng lề trái với chữ "Lần uống" (lùi 40 dp + khoảng cách), rộng tới lề phải của thẻ, cao 44 dp.
  - Giữ màu nền và viền nhấn của thẻ.
  - Từ 05/12/2026 (chủ dự án duyệt): thẻ này chỉ vào khung "Đã uống" từ đúng giờ uống tới hết +2 giờ (`classifyNextDosePhase`); trước giờ uống là "Uống sớm?" dù đã trong khung ±2 giờ. Màn Lần uống hôm nay: từ 06/12/2026 (chủ dự án) dùng đúng quy tắc này như thẻ, không còn mở nút "Đã uống" sớm 2 giờ: sớm hơn 1 giờ trước giờ uống không có nút, trong 1 giờ trước là "Uống sớm?", từ đúng giờ tới +2 giờ là "Đã uống", quá đó là "Đánh dấu"; lịch không giờ cố định luôn "Đã uống".
  - Cũng từ 05/12/2026 (chủ dự án yêu cầu): "Uống sớm?" chỉ hiện trong 1 giờ trước giờ uống (`offersTakeEarly`); sớm hơn thẻ không có nút, chạm cả hàng vẫn mở Lần uống hôm nay.
  - Từ 08/12/2026 (chủ dự án chọn): bấm "Uống sớm?" ở thẻ **ghi ngay** lần theo lịch (như "Đã uống"), không mở màn Lần uống hôm nay; "Đánh dấu" (quá giờ) vẫn mở màn để chọn giờ.
  - **Từ 02/01/2027 (chủ dự án yêu cầu): một nút "Đã uống", ghi đúng giờ của thời gian biểu.** Từ giờ lịch trở đi, kể cả quá 2 giờ hay hôm sau, bấm "Đã uống" là đánh dấu lần đã uống mà quên ghi: app ghi ngay giờ lịch (`doseTimeAtTap`), không hỏi giờ; nút "Đánh dấu" bỏ. Uống lệch giờ thì chạm lần đã uống để sửa; lần quá giờ ở Lần uống hôm nay có thêm nút "Sửa" như màn Chưa đánh dấu. "Uống sớm?" và lịch không giờ cố định vẫn ghi lúc bấm. Áp dụng cho thẻ Hôm nay, Lần uống hôm nay, thông báo, bảng Đến giờ uống (điền sẵn giờ lịch), widget và thời gian biểu uống nước. Quy tắc này thay mọi chỗ ghi "giờ lúc bấm", "hỏi giờ đã uống" trong các đặc tả và thiết kế cũ.
  - Từ 07/12/2026 (chủ dự án yêu cầu): **sớm hơn 1 giờ trước giờ uống thì không có thẻ** (không chừa chỗ); thẻ tự hiện lúc còn 1 giờ, với "Uống sớm?" và ✕. Bộ hẹn giờ của thẻ đã có mốc 1 giờ trước (`nextSchedulePhaseChange`). Thẻ "Lần uống trong ngày" (lịch không giờ) và thẻ "Lần uống hôm nay" khi đã đánh dấu hết không đổi.
- Ẩn khi chưa tới giờ (chủ dự án duyệt 05/12/2026):
  - Pha `early` (trước giờ uống) có nút ✕. Chạm ghi `ui_state` `hidden_dose_slot` = "{ngày}|{phút trong ngày}"; "Hoàn tác" xóa khóa.
  - Tôi → Hiển thị, mục "Thẻ ở màn Hôm nay": "Bạn có biết" (đang có, `settings.show_tip_card`) và "Lần uống sắp tới" (`ui_state` `upcoming_dose_card` = "0" khi tắt).
  - Thẻ không dựng khi pha `early` và (đã tắt, hoặc khóa trùng lần uống đầu tiên chưa đánh dấu); bộ hẹn giờ của thẻ vẫn chạy để hiện lại đúng giờ.
  - Không đổi lược đồ CSDL, engine, nhắc giờ.
- Khi đã đánh dấu hết ("Lần uống hôm nay" / "Đã hoàn tất…"): cùng hàng đầu như trên (icon 40 dp, hai dòng, mũi tên ›), nền thẻ thường như hiện nay.
- Chuỗi "Xem tất cả ›" không còn dùng ở thẻ thì bỏ khỏi ARB nếu không chỗ nào khác dùng. Nhãn trợ năng của hàng đầu: "Lần uống {giờ}, {sản phẩm}. Xem tất cả lần uống hôm nay".

### Lỗi và biên

- Tên sản phẩm dài hoặc nhiều sản phẩm: tối đa 2 dòng, "…". Cỡ chữ 200%: không tràn, nút cao ít nhất 44 dp.

## Tiêu chí đạt

- [x] Icon thẻ lần uống cùng cỡ icon thẻ Nước uống (40 dp); chữ "Lần uống" và tên sản phẩm thẳng lề trái với nhau và với nút.
- [x] Không còn nút chữ "Xem tất cả ›"; chạm hàng đầu mở màn Lần uống hôm nay.
- [x] Bấm "Đã uống" ghi như hiện nay.
- [x] Cỡ chữ 200%, rộng 360 dp: không tràn (test màn).
- [x] Sớm hơn 1 giờ chưa có thẻ (07/12/2026; trước đó thẻ không nút); trong 1 giờ trước giờ uống thẻ tự hiện với "Uống sớm?"; đúng giờ thẻ tự hiện "Đã uống" (test màn).
- [x] Chưa tới giờ có ✕: ẩn thẻ không chừa chỗ, "Hoàn tác" đưa lại, đúng giờ tự hiện; từ giờ uống không có ✕ (test màn).
- [x] Tắt "Lần uống sắp tới": thẻ chỉ hiện từ đúng giờ; ghi lỗi thì báo và giữ nguyên (test màn, repository).

## Ngoài phạm vi

- Đổi màu thẻ, đổi luồng đánh dấu, màn Lần uống hôm nay.
- Ẩn thẻ lần uống đã tới giờ, thẻ "đã hoàn tất", các thẻ cảnh báo.

## Câu hỏi còn mở

- Không.
