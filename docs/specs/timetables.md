# Đặc tả: Nhiều thời gian biểu uống

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/timetables.md](../design/timetables.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 06/12/2026; mục 131 trong [docs/status.md](../status.md). Nối tiếp [đặc tả lịch kế hoạch](planner.md).

## Mục tiêu

Quản lý **nhiều thời gian biểu uống**: mỗi cái có tên, là một tập "giờ → các sản phẩm trong kho (kèm lượng)"; thêm, sửa, xóa, bật, tắt từng cái. Vì sao cần: khi hết bộ vi chất cũ và nhập bộ mới, cách uống thường khác hẳn; hiện app chỉ có **một** thời gian biểu chung gồm mọi giờ, nên đổi bộ phải bỏ từng giờ rồi lập lại.

## Đã chốt (chủ dự án, 06/12/2026)

1. Nhiều thời gian biểu, mỗi cái có tên, **bật tắt được**; nhiều cái có thể **chạy cùng lúc** (vd. lúc chuyển từ kho cũ sang kho mới).
2. **Xóa** một thời gian biểu = kết thúc mọi giờ của nó **từ hôm nay**; lần uống đã ghi và nhật ký giữ nguyên; có Hoàn tác.
3. **Tắt** (giữ lại để bật sau) là việc riêng, tách khỏi Xóa.
4. Thời gian biểu hiện có chuyển thành một thời gian biểu đầu tiên, không mất gì.
5. Hai thời gian biểu cùng bật có cùng sản phẩm và giờ: **cho cộng dồn lượng** và báo một dòng nhẹ (chủ dự án duyệt theo đề xuất, 06/12/2026).
6. Tạo thời gian biểu mới có ô tùy chọn **"Sao chép từ"** một thời gian biểu có sẵn.
7. Thời gian biểu hiện có sau khi nâng cấp tên **"Thời gian biểu của tôi"**.

## Người dùng và tình huống

- Người dùng đang uống một bộ vi chất theo thời gian biểu; hết kho bộ cũ, nhập bộ mới: tạo thời gian biểu mới cho bộ mới (có thể sao chép từ cái cũ rồi sửa), xóa hoặc tắt cái cũ.
- Một bộ dùng tạm vài tuần (vd. có thêm sản phẩm theo đợt): tạo thời gian biểu riêng, tắt khi hết đợt, bật lại khi cần.
- Dùng trên điện thoại, ở tab Bổ sung → Thời gian biểu uống.

## Ràng buộc

- Dữ liệu ở máy, trong CSDL mã hóa; không máy chủ.
- Chỉ nhắc và xem trước, không khuyên liều. Cảnh báo vượt giới hạn an toàn (chuẩn Mỹ, NASEM) tính trên **tổng lịch của các thời gian biểu đang bật**; thời gian biểu đang tắt không tính.
- Nhắc giờ, thẻ ở Hôm nay, Lần uống hôm nay, dự báo kho và "Sắp hết" chỉ đọc lịch của các thời gian biểu đang bật. Không đổi cách tính của chúng.

## Nguồn

- Không có số liệu hay quy tắc mới. Giới hạn an toàn dùng dữ liệu hiện có (xem [planner.md](planner.md)).

## Thiết kế kỹ thuật

- **Tên trong mã:** `ScheduleSet` (bộ lịch) cho thực thể lưu; chữ hiển thị là "thời gian biểu". Lớp `Timetable` hiện có trong `domain/timetable.dart` là bản dựng để hiển thị, giữ nguyên.
- **Dữ liệu (lược đồ v7):**
  - Bảng mới `schedule_sets(id INTEGER PK, name TEXT NOT NULL, enabled INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL, deleted_on TEXT NULL)`. `deleted_on` là ngày xóa (xóa mềm): bản ghi giữ để các lịch cũ vẫn có chỗ tham chiếu và nhật ký, "Chưa đánh dấu" của ngày trước đọc được.
  - Cột `schedules.set_id INTEGER NOT NULL REFERENCES schedule_sets(id)`; chỉ số `schedules(set_id)`.
  - Cột `schedules.suspended INTEGER NOT NULL DEFAULT 0 CHECK (suspended IN (0,1))` và `schedules.suspended_to TEXT NULL`: lịch bị kết thúc do **Tắt**; `suspended_to` giữ ngày kết thúc ban đầu (null: không ngày kết thúc) để Bật lập lại đúng. `set_id` là số nguyên thường, không `REFERENCES` (SQLite không cho thêm cột tham chiếu có giá trị mặc định khác null khi đang bật khóa ngoại).
  - Di chuyển v6 → v7: tạo một `schedule_sets` tên "Thời gian biểu của tôi" (bật), gán `set_id` cho **mọi** lịch hiện có (kể cả đã kết thúc). Bản sao lưu cũ khôi phục vào app mới được nâng như mọi lần; bản sao lưu mới vào app cũ báo "cần cập nhật" như hiện nay.
- **Interface** (`ScheduleRepository`, Drift và bản trong bộ nhớ): `scheduleSets()`, `createScheduleSet(name, {copyFrom})`, `renameScheduleSet`, `setScheduleSetEnabled(id, enabled, today)`, `deleteScheduleSet(id, today)` trả dữ liệu hoàn tác, `undoDeleteScheduleSet`; `addSchedule` và `applyEdits` nhận `setId`.
- **Luồng xử lý:**
  - **Thêm:** tên (bắt buộc, tối đa 40 ký tự, không trùng tên một thời gian biểu chưa xóa, không phân biệt hoa thường); tùy chọn "Sao chép từ" một thời gian biểu: tạo lịch mới từ hôm nay giống từng lịch đang mở của nó (`StartSchedule.like`), rồi mở màn Sửa. Không sao chép thì rỗng, thêm giờ như hiện nay.
  - **Sửa:** đổi tên; thêm, sửa, bỏ từng giờ trong thời gian biểu như hiện nay ([Thêm giờ, Sửa giờ](planner.md)), phạm vi theo thời gian biểu đang xem.
  - **Tắt:** mọi lịch đang mở hoặc sắp bắt đầu của nó kết thúc từ hôm nay bằng `StopSchedule` (cùng quy tắc "hôm nay đã đánh dấu thì từ ngày mai"), đánh `suspended = 1`; `enabled = 0`. Nhắc giờ của chúng gỡ.
  - **Bật:** với các lịch `suspended = 1` còn trong hạn (`validTo` rỗng hoặc chưa qua), tạo lịch mới `StartSchedule.like` từ hôm nay, bỏ cờ `suspended`; `enabled = 1`. Sản phẩm đã lưu trữ thì bỏ qua.
  - **Xóa:** như Tắt, rồi `deleted_on = hôm nay`, cờ `suspended = 0`; thời gian biểu biến khỏi danh sách. Hoàn tác (thông báo nhỏ): bỏ `deleted_on`, mở lại các lịch vừa kết thúc, như "Bỏ cả giờ" hiện có.
  - **Đặt lịch từ Chi tiết sản phẩm:** thêm ô chọn thời gian biểu (mặc định cái đang bật dùng gần nhất), chỉ hiện khi có từ hai thời gian biểu đang bật.
- **Lỗi và biên:**
  - Xóa hay tắt cái cuối cùng: màn Thời gian biểu về trạng thái trống như khi chưa có lịch.
  - Hai thời gian biểu cùng bật có cùng sản phẩm và giờ: **cộng dồn lượng** (hai lịch riêng); giới hạn an toàn tính tổng; lúc tạo hoặc bật gây trùng thì báo một dòng nhẹ.
  - Bật khi sản phẩm đã hết kho: vẫn bật; dự báo kho báo "Sắp hết" như thường.
  - Ghi CSDL lỗi: thông báo "Chưa lưu được. Thử lại", không đổi trạng thái.
  - Đổi tên trùng hoặc trống: lỗi dưới ô.

## Tiêu chí đạt

- [ ] Lược đồ v7: bản v6 nâng lên có đúng một thời gian biểu "Thời gian biểu của tôi" (bật) chứa mọi lịch hiện có; dữ liệu cũ giữ nguyên; bản sao lưu cũ khôi phục được.
- [ ] Tạo thời gian biểu có tên; tên trống hoặc trùng báo lỗi; sao chép từ một thời gian biểu tạo đúng các lịch từ hôm nay.
- [ ] Thêm, sửa, bỏ giờ trong một thời gian biểu không đổi các thời gian biểu khác.
- [ ] Tắt: lịch của nó kết thúc từ hôm nay, nhắc giờ gỡ, cảnh báo giới hạn và dự báo kho không tính nó; Bật lập lại đúng các giờ, lượng, kiểu lặp từ hôm nay.
- [ ] Xóa: lịch kết thúc từ hôm nay, lần uống đã ghi và "Chưa đánh dấu" của ngày trước giữ nguyên; Hoàn tác khôi phục đủ.
- [ ] Lần uống hôm nay, Hôm nay, nhắc giờ, dự báo kho dùng lịch của mọi thời gian biểu đang bật.
- [ ] Chi tiết sản phẩm: ô chọn thời gian biểu hiện khi có từ hai cái đang bật; lịch mới vào đúng cái đã chọn.
- [ ] Chữ 200% ở 360 dp: không tràn; vùng chạm đạt 48 dp; có nhãn trợ năng.

## Ngoài phạm vi

- Hẹn tự bật hoặc tự tắt vào một ngày (ngày bắt đầu và kết thúc cho cả thời gian biểu).
- Mẫu dùng chung, xuất hoặc chia sẻ thời gian biểu.
- Lịch tập và lịch ăn.
- Nhắc riêng theo thời gian biểu, sắp xếp thứ tự các thời gian biểu bằng kéo thả.

## Câu hỏi còn mở

Không còn. Ba câu hỏi ban đầu đã chốt ở mục "Đã chốt" (5, 6, 7).
