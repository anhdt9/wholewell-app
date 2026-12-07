# Đặc tả: Nhiều thời gian biểu uống

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/timetables.md](../design/timetables.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 06/12/2026; mục 131 trong [docs/status.md](../status.md). Nối tiếp [đặc tả lịch kế hoạch](planner.md).

## Mục tiêu

Quản lý **nhiều thời gian biểu uống**: mỗi cái có tên, là một tập "giờ → các sản phẩm trong kho (kèm lượng)"; thêm, sửa, xóa, bật, tắt từng cái. **Tại một thời điểm chỉ một thời gian biểu chạy** (hoặc không cái nào): thời gian biểu đang chạy quyết định lịch uống. Vì sao cần: khi hết bộ vi chất cũ và nhập bộ mới, cách uống thường khác hẳn; hiện app chỉ có **một** thời gian biểu chung gồm mọi giờ, nên đổi bộ phải bỏ từng giờ rồi lập lại.

## Đã chốt (chủ dự án, 06/12/2026)

1. Nhiều thời gian biểu, mỗi cái có tên, **bật tắt được**. **Tại một thời điểm chỉ một cái chạy, hoặc không cái nào** (chủ dự án đổi lại 06/12/2026 so với bản đầu "nhiều cái chạy cùng lúc"): bật một cái thì cái đang chạy tự tắt; tạo cái mới thì cái mới chạy và cái cũ tắt; tắt cái đang chạy thì không còn lịch uống nào chạy.
2. **Xóa** một thời gian biểu = kết thúc mọi giờ của nó **từ hôm nay**; lần uống đã ghi và nhật ký giữ nguyên; có Hoàn tác.
3. **Tắt** (giữ lại để bật sau) là việc riêng, tách khỏi Xóa. **Tắt và Xóa kết thúc toàn bộ lịch hôm nay của nó ngay** (kể cả giờ chưa tới và giờ đã đánh dấu; lần uống đã ghi vẫn ở Nhật ký, tính vào số liệu và kho như thường). Lịch uống dừng thì giờ chưa uống không bị trừ kho: lượng đó vẫn nằm trong kho; dự báo "Đủ đến hết" và "Sắp hết" tính từ lịch đang chạy nên tắt hết thì kho chỉ còn dòng "Còn N …".
4. Thời gian biểu hiện có chuyển thành một thời gian biểu đầu tiên, không mất gì.
5. ~~Hai thời gian biểu cùng bật cộng dồn lượng~~ — bỏ, vì không còn hai cái chạy cùng lúc.
6. Tạo thời gian biểu mới có ô tùy chọn **"Sao chép từ"** một thời gian biểu có sẵn.
7. Thời gian biểu hiện có sau khi nâng cấp tên **"Thời gian biểu của tôi"**.
8. **Đặt lịch từ Chi tiết sản phẩm** luôn đính vào một thời gian biểu và **hiện rõ ở ô "Thời gian biểu"** (chủ dự án 07/12/2026; trước đó chỉ hỏi khi không cái nào chạy). Mặc định là thời gian biểu đang chạy; chọn cái khác thì cái đó chạy lại (cái đang chạy tắt); "Thời gian biểu mới" tạo cái mới, chạy ngay (cái đang chạy tắt). Không cái nào chạy mà có thời gian biểu: mặc định "Thời gian biểu mới". Chưa có thời gian biểu nào: ô chỉ có "Thời gian biểu mới" (tên "Thời gian biểu của tôi").
9. **Cảnh báo giới hạn theo tổng cả ngày**: nếu trong một ngày đổi thời gian biểu, tổng vi chất trong ngày vẫn phải cộng đúng. Dòng "Lịch vượt giới hạn" của hôm nay = các lần bổ sung **đã ghi hôm nay** (của mọi thời gian biểu, kể cả cái vừa tắt và lần uống ngoài lịch) + phần **chưa uống** còn lại của lịch đang chạy (lần đã bỏ qua không tính). Các ngày sau chỉ tính thời gian biểu đang chạy. Không tính thức ăn (như hiện nay).

## Người dùng và tình huống

- Người dùng đang uống một bộ vi chất theo thời gian biểu; hết kho bộ cũ, nhập bộ mới: tạo thời gian biểu mới cho bộ mới (có thể sao chép từ cái cũ rồi sửa), xóa hoặc tắt cái cũ.
- Một bộ dùng tạm vài tuần (vd. có thêm sản phẩm theo đợt): tạo thời gian biểu riêng, tắt khi hết đợt, bật lại khi cần.
- Dùng trên điện thoại, ở tab Bổ sung → Thời gian biểu uống.

## Ràng buộc

- Dữ liệu ở máy, trong CSDL mã hóa; không máy chủ.
- Chỉ nhắc và xem trước, không khuyên liều. Cảnh báo vượt giới hạn an toàn (chuẩn Mỹ, NASEM) cho **hôm nay** tính theo quyết định 9; cho các ngày sau tính trên lịch của thời gian biểu đang chạy; thời gian biểu đang tắt không tính.
- Nhắc giờ, thẻ ở Hôm nay, Lần uống hôm nay, dự báo kho và "Sắp hết" chỉ đọc lịch của thời gian biểu đang chạy. Không đổi cách tính của chúng.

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
  - **Tắt:** mọi lịch đang mở hoặc sắp bắt đầu của nó kết thúc **từ hôm nay** (khác `StopSchedule` đơn lẻ: không có ngoại lệ "hôm nay đã đánh dấu thì từ ngày mai"), đánh `suspended = 1`; `enabled = 0`. Nhắc giờ của chúng gỡ.
  - **Bật:** trước hết tắt thời gian biểu đang chạy (nếu có), rồi với các lịch `suspended = 1` còn trong hạn (ngày kết thúc ban đầu `suspended_to` rỗng hoặc chưa qua): nếu bị tắt **cùng ngày** (hoặc chưa bắt đầu) thì **trả đúng lịch cũ**, tức mở lại chính dòng đó với ngày kết thúc ban đầu; nhờ vậy tắt rồi bật lại trong ngày không đổi gì, giờ đã đánh dấu hôm nay vẫn là "đã uống", không sang mục "Đang tạm dừng" (chủ dự án duyệt 06/12/2026). Bị tắt từ **ngày trước** thì tạo lịch mới `StartSchedule.like` từ hôm nay. Cả hai bỏ cờ `suspended`; `enabled = 1`. Sản phẩm đã lưu trữ thì bỏ qua.
  - **Thêm:** như trên, cái mới `enabled = 1` và cái đang chạy tắt (sau khi đã chép xong từ nó). Giờ đã đánh dấu hôm nay của nguồn chép từ ngày mai. Hộp thoại ghi rõ "Thời gian biểu "X" đang chạy sẽ tắt."
  - **Xóa:** như Tắt (kết thúc từ hôm nay), rồi `deleted_on = hôm nay`, cờ `suspended = 0`; thời gian biểu biến khỏi danh sách. Hoàn tác (thông báo nhỏ): bỏ `deleted_on`, mở lại các lịch vừa kết thúc; nếu trong lúc chờ đã có thời gian biểu khác chạy thì cái được hoàn tác ở trạng thái tắt.
  - **Đặt lịch từ Chi tiết sản phẩm:** quyết định 8; ô chọn luôn hiện khi đặt lịch mới (không hiện khi sửa lịch có sẵn). Lưu: cái có sẵn không chạy thì bật nó trước; "Thời gian biểu mới" khi đã có thời gian biểu thì `createSet` (tên "Thời gian biểu của tôi", trùng thì thêm số) rồi đặt lịch vào đó; chưa có thời gian biểu nào thì để kho dữ liệu tạo mặc định.
  - **Cảnh báo giới hạn hôm nay:** `ScheduleSafetyUseCase.todayUlFlags` (lần bổ sung đã ghi hôm nay + lịch chưa đánh dấu của thời gian biểu đang chạy), dùng ở thẻ lịch uống (tab Bổ sung) và ở đầu Lần uống hôm nay.
- **Lỗi và biên:**
  - Xóa hay tắt cái cuối cùng: màn Thời gian biểu về trạng thái trống như khi chưa có lịch.
  - Bật khi sản phẩm đã hết kho: vẫn bật; dự báo kho báo "Sắp hết" như thường.
  - Ghi CSDL lỗi: thông báo "Chưa lưu được. Thử lại", không đổi trạng thái.
  - Đổi tên trùng hoặc trống: lỗi dưới ô.

## Tiêu chí đạt

- [ ] Lược đồ v7: bản v6 nâng lên có đúng một thời gian biểu "Thời gian biểu của tôi" (bật) chứa mọi lịch hiện có; dữ liệu cũ giữ nguyên; bản sao lưu cũ khôi phục được.
- [ ] Tạo thời gian biểu có tên; tên trống hoặc trùng báo lỗi; sao chép từ một thời gian biểu tạo đúng các lịch từ hôm nay.
- [ ] Thêm, sửa, bỏ giờ trong một thời gian biểu không đổi các thời gian biểu khác.
- [ ] Chỉ một thời gian biểu chạy: bật một cái thì cái đang chạy tắt; tạo mới thì cái mới chạy và cái cũ tắt; mọi lúc không quá một cái bật.
- [ ] Tắt: lịch của nó kết thúc từ hôm nay, kể cả giờ đã đánh dấu (lần uống đã ghi vẫn ở Nhật ký); nhắc giờ gỡ, cảnh báo giới hạn theo lịch và dự báo kho không tính nó; Bật cùng ngày trả đúng lịch cũ (giờ đã đánh dấu vẫn "đã uống"); bật ở ngày sau lập lại đúng các giờ, lượng, kiểu lặp từ hôm nay.
- [ ] Xóa: lịch kết thúc từ hôm nay, lần uống đã ghi và "Chưa đánh dấu" của ngày trước giữ nguyên; Hoàn tác khôi phục đủ (về trạng thái tắt nếu đã có cái khác chạy).
- [ ] Lần uống hôm nay, Hôm nay, nhắc giờ, dự báo kho dùng lịch của thời gian biểu đang chạy.
- [ ] Cảnh báo giới hạn hôm nay cộng đúng khi đổi thời gian biểu giữa ngày: lần A đã uống 60 µg vitamin D và lần B chưa uống 60 µg thì báo vượt giới hạn 100 µg.
- [ ] Chi tiết sản phẩm: ô "Thời gian biểu" luôn hiện khi đặt lịch mới, mặc định cái đang chạy; chọn cái khác thì cái đó chạy và cái đang chạy tắt; "Thời gian biểu mới" tạo cái mới chạy ngay; lịch luôn nằm trong thời gian biểu đã chọn.
- [ ] Chữ 200% ở 360 dp: không tràn; vùng chạm đạt 48 dp; có nhãn trợ năng.

## Ngoài phạm vi

- Hẹn tự bật hoặc tự tắt vào một ngày (ngày bắt đầu và kết thúc cho cả thời gian biểu).
- Nhiều thời gian biểu chạy cùng lúc (đã bỏ, quyết định 1).
- Mẫu dùng chung, xuất hoặc chia sẻ thời gian biểu.
- Lịch tập và lịch ăn.
- Nhắc riêng theo thời gian biểu, sắp xếp thứ tự các thời gian biểu bằng kéo thả.

## Câu hỏi còn mở

Không còn. Các câu hỏi đã chốt ở mục "Đã chốt" (6, 7, 8, 9).
