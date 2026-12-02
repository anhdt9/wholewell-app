# Đặc tả: Đánh dấu đã đọc mọi cảnh báo trong bảng chuông

Trạng thái: Nháp
Thiết kế UX: [docs/design/alerts-mark-all-read.md](../design/alerts-mark-all-read.md) (làm sau khi đặc tả được duyệt)
Thứ tự MVP: mục 88 trong docs/status.md

## Mục tiêu

Bảng "Cảnh báo hôm nay" (mở từ chuông) có nút **"Đánh dấu đã đọc"** ở góc trên bên phải. Bấm một lần thì mọi chất vượt giới hạn và mọi lưu ý lịch đang có đều thành đã đọc: chuông hết huy hiệu, tab Hôm nay ẩn thẻ vượt giới hạn và thẻ Lưu ý lịch. Hiện nay người dùng phải mở Chi tiết từng chất và bấm "Đã hiểu" ở thẻ Lưu ý lịch. Chủ dự án yêu cầu ngày 02/12/2026.

## Người dùng và tình huống

- Người dùng đã đọc hết bảng chuông (vd. 5 chất vượt, 2 lưu ý như ảnh chủ dự án gửi) và muốn tắt huy hiệu mà không phải mở từng chất.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay lược đồ CSDL; không có số hay quy tắc mới.
- Dùng đúng cách ghi "đã đọc" đang có (đặc tả [alerts-improve-1](alerts-improve-1.md), mục D), không thêm cách lưu mới:
  - chất vượt: khóa trạng thái giao diện `seen_ul_nutrients` ("{ngày}|{chất},{chất}"), qua `SettingsRepository.markUlSeen`;
  - lưu ý lịch: chữ ký bộ lưu ý (`dismissScheduleNotices`), như bấm "Đã hiểu" trên thẻ Lưu ý lịch.
- **Đổi một quyết định cũ:** alerts-improve-1 mục D ghi bảng chuông "không có nút Đã hiểu". Đặc tả này thêm một nút chung cho cả bảng; các phần khác của mục D giữ nguyên.

## Nguồn

Không có số hay quy tắc mới.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi (dùng hai khóa trạng thái giao diện đang có, nằm trong CSDL mã hóa).
- **ViewModel** (`TodayViewModel`), hàm mới `markAllAlertsRead()`:
  - ghi đã đọc mọi chất trong `unseenUlFlags` lúc bấm, một lần ghi (`markUlSeen(now, [các chất])`);
  - có lưu ý chưa "Đã hiểu" (`unacknowledgedNotices` khác rỗng) thì ghi chữ ký của bộ `scheduleNotices` hiện tại (`dismissScheduleNotices`);
  - chỉ chạy khi đang xem hôm nay; ghi lỗi thì bỏ qua (như cách ghi đã đọc hiện nay), nút vẫn còn để bấm lại.
- **Bảng chuông** (`today_alerts_sheet.dart`), hàng tiêu đề "Cảnh báo hôm nay":
  - bên phải có nút chữ "Đánh dấu đã đọc" (`TextButton`, vùng chạm ≥ 48 dp);
  - **chỉ hiện khi còn mục chưa đọc** (`alertsBadgeCount > 0`); đọc hết thì ẩn nút, tiêu đề giữ nguyên vị trí;
  - bấm: rung nhẹ, gọi `markAllAlertsRead()`; **bảng vẫn mở**, nội dung giữ nguyên (bảng luôn hiện cả mục đã đọc), nút biến mất khi ghi xong;
  - nhãn trợ năng: "Đánh dấu đã đọc mọi cảnh báo và lưu ý hôm nay".
- **Sau khi bấm** (theo đúng ý nghĩa "đã đọc" của mục D, không đổi):
  - chuông vẫn hiện (còn chất vượt hoặc lưu ý), không huy hiệu;
  - tab Hôm nay: không còn thẻ vượt giới hạn, không còn thẻ Lưu ý lịch;
  - chất đã đọc tăng thêm: không hiện lại; chất **mới** vượt sau đó: thẻ và huy hiệu hiện lại cho chất đó;
  - bộ lưu ý đổi (thêm lịch sinh lưu ý mới): thẻ và huy hiệu hiện lại;
  - ngày mới: mọi chất thành chưa đọc.
- **Lỗi và biên:**
  - bảng đang mở mà dữ liệu đổi (qua nửa đêm, nhắc giờ ghi lần uống): nút hiện hoặc ẩn theo `alertsBadgeCount` lúc đó; bấm chỉ ghi các mục có lúc bấm;
  - không có hồ sơ: không có chất vượt; nút chỉ đánh dấu lưu ý;
  - cỡ chữ 200%: tiêu đề và nút xuống dòng được, không tràn.

## Tiêu chí đạt

- [ ] Kẽm, sắt vượt chưa đọc và 2 lưu ý chưa "Đã hiểu": bảng có nút "Đánh dấu đã đọc". Bấm: nút biến mất, bảng vẫn đủ 2 chất và 2 lưu ý; đóng bảng thì chuông còn, không huy hiệu; tab Hôm nay không có thẻ vượt giới hạn và thẻ Lưu ý lịch (test màn).
- [ ] Đọc hết rồi (huy hiệu 0): mở bảng không có nút (test màn).
- [ ] Sau khi bấm, ghi bổ sung làm selen mới vượt: huy hiệu 1, thẻ hiện selen (test ViewModel hoặc màn).
- [ ] Sau khi bấm, sang ngày mới (giờ giả lập) có chất vượt: huy hiệu đếm lại (test ViewModel).
- [ ] Ghi đã đọc lỗi: không báo lỗi, nút còn (test ViewModel với repository giả ném lỗi).
- [ ] Cỡ chữ 200%: hàng tiêu đề không tràn; `pumpApp` kiểm trợ năng qua.

## Ngoài phạm vi

- Hoàn tác "đã đọc".
- "Đã hiểu" theo từng lưu ý (đề xuất 8 của alerts-improve-1).
- Thông báo hệ thống, lịch sử cảnh báo ngày trước.

## Câu hỏi còn mở

- Khi không còn mục chưa đọc: **ẩn** nút (đề xuất) hay hiện nút mờ không bấm được?
- Bấm xong: giữ bảng mở (đề xuất, để người dùng thấy huy hiệu đã tắt mà không mất chỗ đang đọc) hay đóng bảng luôn?
