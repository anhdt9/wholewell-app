# Đặc tả: Nhắc sao lưu, xóa có Hoàn tác, giờ mặc định theo bữa (rà soát 03/12/2026: T1, T2, T6)

Trạng thái: Nháp
Thiết kế UX: [docs/design/audit-decisions-2026-12.md](../design/audit-decisions-2026-12.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: mục 92 trong docs/status.md

## Mục tiêu

Làm ba việc trong [báo cáo rà soát 03/12/2026](../audit-flow-perf-ux-2026-12-03.md) theo quyết định của chủ dự án ngày 03/12/2026:

| Mục | Quyết định | Việc |
|---|---|---|
| T1 | Không tự sao lưu | Một dòng trạng thái sao lưu chung cho tệp và Drive, và nhắc nhẹ khi lâu chưa sao lưu. |
| T2 | Xóa ngay, có Hoàn tác 3 giây | Một cách xóa chung cho món, lần uống, nước, buổi tập. |
| T6 | Agent đề xuất | Giờ mặc định khi ghi món theo bữa đã chọn. |

## Người dùng và tình huống

- **T1:** người dùng ghi nhật ký vài tuần mà chưa sao lưu, rồi mất máy thì mất hết. Người đã sao lưu lên Drive lại thấy tab Tôi ghi "Chưa sao lưu qua tệp".
- **T2:**
  - Ở Nhật ký, lần uống và buổi tập vuốt để xóa, kèm hộp xác nhận. Món và nước thì không vuốt được.
  - Màn Sửa món, Sửa nước, Sửa buổi tập hỏi xác nhận trước khi xóa.
  - Lúc ghi thì app dùng Hoàn tác, lúc xóa lại hỏi xác nhận: không thống nhất.
- **T6:** 15:00 mới ghi bữa trưa, chọn "Bữa trưa" nhưng giờ ghi vẫn là 15:00. Món bị xếp sai thời điểm, và có thể bị tính chung bữa với bữa phụ lúc đó khi tính giới hạn đường mỗi bữa.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md.
- **T1:**
  - Không tự sao lưu, không gửi gì lên Drive khi người dùng chưa bấm.
  - Giữ nguyên tắc "khóa chỉ người dùng giữ".
  - Không dùng thông báo của hệ thống để nhắc sao lưu; chỉ nhắc trong app.
- **T2:** không đổi lược đồ CSDL. Xóa lần uống vẫn trả lại kho như hiện nay.
- **T6:** chỉ đổi giờ mặc định. Cách tính giới hạn đường mỗi bữa giữ nguyên.

## Nguồn

Không có số hay quy tắc dinh dưỡng mới. Các mốc sau là quy tắc của app, không phải chuẩn:

- 14 ngày chưa sao lưu (T1);
- 3 giây Hoàn tác (T2): chủ dự án quyết;
- 90 phút quanh giờ bữa (T6): dùng lại mốc đã có ở `defaultMealFor`.

## Thiết kế kỹ thuật

### T1. Trạng thái sao lưu và nhắc nhẹ

**Dữ liệu:** dùng hai khóa đã có, `lastFileBackupAt` và `lastDriveBackupAt`. Thêm `backupReminderSnoozedUntil` (trạng thái giao diện) cho nút "Để sau".

**`BackupStatus`** (domain, hàm thuần) gồm:

- lần sao lưu gần nhất và nơi lưu (tệp hay Drive);
- cần nhắc hay không, khi đủ cả ba điều kiện:
  - chưa sao lưu, hoặc lần gần nhất đã quá 14 ngày;
  - nhật ký có mục ở ít nhất 3 ngày khác nhau, để không nhắc người mới cài chưa ghi gì;
  - không trong thời gian "Để sau".

**Tab Tôi:** dòng "Sao lưu và khôi phục" hiện lần gần nhất của cả hai cách, kèm nơi lưu. Ví dụ "Lần gần nhất: 03/12 · Google Drive". Chưa có lần nào thì hiện "Chưa sao lưu". Cần nhắc thì chữ dòng này dùng màu cảnh báo.

**Hôm nay:** khi cần nhắc, hiện thẻ nhắc ở cuối trang, trên dòng lưu ý chung.

- "Sao lưu" mở màn Sao lưu và khôi phục.
- "Để sau" ẩn thẻ 14 ngày.
- Thẻ chỉ hiện khi đang xem hôm nay.

### T2. Xóa ngay, có Hoàn tác 3 giây

**Áp dụng cho:**

- vuốt một dòng ở Nhật ký, cho cả bốn loại: món, lần uống, nước, buổi tập;
- nút Xóa ở màn Sửa món, Sửa lần uống, Sửa nước, Sửa buổi tập.

Bỏ mọi hộp xác nhận xóa ở các chỗ trên.

**Cách xóa: ẩn trước, xóa thật sau.**

- `JournalDayRepository.deleteSoon(EntryRef)` ẩn mục ngay khỏi mọi màn đọc nhật ký ngày: Hôm nay, Nhật ký, Chi tiết chất. Hàm trả về một `PendingDelete`.
- `undo()` hiện lại mục; `commit()` xóa thật trong CSDL. Xóa lần uống thì trả lại kho như hiện nay.
- Thông báo nhỏ "Đã xóa {tên}" có nút "Hoàn tác" và tự đóng sau 3 giây. Đóng mà không bấm Hoàn tác thì xóa thật.
- **App vào nền:** mọi mục đang chờ xóa được xóa thật ngay, để không còn mục chờ khi hệ thống tắt app.
- **App bị tắt trước khi xóa thật:** mục không bị xóa và hiện lại lần mở sau, không mất dữ liệu.
- **Trình đọc màn hình đang bật:** thông báo nhỏ có nút không tự đóng (hành vi của Flutter khi `accessibleNavigation`). Người dùng có đủ thời gian bấm Hoàn tác; đóng thông báo thì xóa thật.

**Từ màn Sửa:** bấm Xóa thì đóng màn, rồi hiện thông báo nhỏ ở màn trước (Nhật ký, Hôm nay, Lần uống hôm nay).

**Cách xóa không cần vuốt:** mỗi dòng ở Nhật ký có thao tác trợ năng "Xóa" (`CustomSemanticsAction`). Nút Xóa ở màn Sửa vẫn còn.

**Xóa hỏng:** thông báo "Chưa xóa được. Thử lại" và mục hiện lại.

### T6. Giờ mặc định theo bữa

Đổi `defaultAtFor` khi ghi cho hôm nay:

| Bữa chọn | Lúc ghi | Giờ mặc định |
|---|---|---|
| Bữa chính (sáng, trưa, tối) đang bật | Đã qua giờ bữa hơn 90 phút | Giờ của bữa đó, theo "Giờ trong ngày" người dùng đặt (vd. 12:00) |
| Bữa chính | Trong khoảng ±90 phút, hoặc bữa chưa tới | Giờ hiện tại, như cũ |
| Bữa phụ | Bất kỳ | Giờ hiện tại, như cũ |
| Bất kỳ, khi ghi cho ngày cũ | | Như cũ: giờ bữa; bữa phụ 15:00 |

- Đổi bữa ở màn Ghi món thì giờ mặc định đổi theo.
- Ghi bù bữa phụ: không thêm gợi ý. Muốn đổi giờ thì vào Sửa món, như hiện nay.

## Tiêu chí đạt

**T1. Sao lưu**

- [ ] Tab Tôi hiện lần sao lưu gần nhất của cả tệp và Drive, kèm nơi lưu. Người chỉ sao lưu lên Drive không còn thấy "Chưa sao lưu".
- [ ] Thẻ nhắc hiện khi chưa sao lưu, hoặc quá 14 ngày chưa sao lưu, và nhật ký có ít nhất 3 ngày.
- [ ] Thẻ không hiện khi nhật ký dưới 3 ngày, khi đang "Để sau", hay khi xem ngày cũ.
- [ ] "Để sau" ẩn thẻ 14 ngày. "Sao lưu" mở màn Sao lưu và khôi phục.
- [ ] Không có lệnh nào gửi lên Drive khi người dùng chưa bấm.

**T2. Xóa**

- [ ] Vuốt món, lần uống, nước hay buổi tập ở Nhật ký: mục biến mất ngay, không hỏi; có thông báo "Đã xóa …" với nút Hoàn tác.
- [ ] Hoàn tác trong 3 giây thì mục hiện lại, CSDL không đổi.
- [ ] Không bấm thì sau 3 giây mục bị xóa thật. Xóa lần uống thì kho được trả lại.
- [ ] Nút Xóa ở bốn màn Sửa không hỏi xác nhận: đóng màn rồi hiện thông báo có Hoàn tác.
- [ ] App vào nền khi còn mục chờ: mục bị xóa thật.
- [ ] Mỗi dòng có thao tác trợ năng "Xóa".

**T6. Giờ theo bữa**

- [ ] Lúc 15:00 chọn Bữa trưa (giờ trưa 12:00) thì món ghi lúc 12:00.
- [ ] Lúc 12:30 chọn Bữa trưa thì ghi 12:30.
- [ ] Lúc 15:00 chọn Bữa phụ thì ghi 15:00.
- [ ] Ghi cho ngày cũ giữ như cũ.

**Chung**

- [ ] Chữ 200% ở màn 360 dp không tràn với thẻ nhắc sao lưu và thông báo xóa.

## Ngoài phạm vi

- Tự sao lưu lên Drive hay ra tệp (chủ dự án quyết không làm).
- Nhắc sao lưu bằng thông báo của hệ thống.
- Thùng rác, hay khôi phục mục đã xóa sau khi thông báo đóng.
- Xóa nhiều mục một lúc.
- Gợi ý chỉnh giờ khi ghi bù bữa phụ.

## Câu hỏi còn mở

1. **T1, mốc nhắc.**
   - Đề xuất: 14 ngày chưa sao lưu, và nhật ký có ít nhất 3 ngày.
   - Mốc ngắn hơn (7 ngày) nhắc nhiều hơn, dễ làm phiền.
2. **T1, chỗ nhắc.**
   - Đề xuất: thẻ ở cuối Hôm nay, vì người dùng ít mở tab Tôi.
   - Cách khác: chỉ đổi màu dòng sao lưu ở tab Tôi.
3. **T2, 3 giây.** Material khuyên thông báo có nút nên hiện ít nhất 4 giây; app hiện dùng 7 giây cho thông báo sau khi ghi.
   - Đề xuất: giữ 3 giây theo quyết định của chủ dự án.
   - Lý do giữ được: khi trình đọc màn hình đang bật, thông báo có nút không tự đóng, nên người cần thêm thời gian vẫn kịp bấm Hoàn tác.
