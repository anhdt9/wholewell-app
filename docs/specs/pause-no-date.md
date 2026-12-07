# Đặc tả: Tạm dừng lịch uống khi chưa biết ngày uống lại

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/pause-no-date.md](../design/pause-no-date.md)
Thứ tự MVP: việc thêm, chủ dự án hỏi 07/12/2026. Nối tiếp phần "Tạm dừng" của [lịch kế hoạch, đợt 1](planner.md) và [thời gian biểu](timetables.md).

## Mục tiêu

Hiện bảng "Tạm dừng lịch uống" **bắt buộc có ngày uống lại** (điền sẵn sau 7 ngày, chọn từ ngày mai tới 1 năm). Có lúc người dùng ngừng uống mà chưa biết bao giờ uống lại (đi khám, hết hộp chờ mua, bác sĩ dặn nghỉ chưa nói bao lâu). Cho tạm dừng **không hẹn ngày**: lịch được giữ nguyên (giờ, lượng, các thứ), không có lần uống, không nhắc, tới khi người dùng bấm "Uống lại" hoặc đặt ngày.

## Người dùng và tình huống

- Hết hộp Canxi, chưa biết khi nào mua: tạm dừng Canxi, "Chưa biết ngày uống lại". Mua xong, mở sản phẩm đó trong "Đang tạm dừng", bấm "Uống lại từ hôm nay".
- Biết chừng nào uống lại thì đặt ngày như hiện nay, hoặc sau này vào "Đang tạm dừng" và "Đặt ngày uống lại".
- Trên điện thoại, tab Bổ sung → Thời gian biểu uống → "Tạm dừng…", hoặc Chi tiết sản phẩm → "Tạm dừng sản phẩm này".

## Ràng buộc

- Dữ liệu ở máy, không số liệu hay quy tắc mới, không nhắc hỏi lại (app chỉ nhắc theo lịch). Không khuyên khi nào nên uống lại.
- Tạm dừng không ngày **không đổi lược đồ CSDL**: dùng đúng cách hiện có (kết thúc lịch cũ, lịch mới bắt đầu từ một ngày sau) với ngày đặc biệt "chưa rõ".
- Lần đã đánh dấu hôm nay giữ nguyên (như tạm dừng có ngày).

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Ngày "chưa rõ":** hằng `indefiniteResumeDay = '2999-12-31'` trong `journal_db` (`models.dart`, cùng các hàm `isIndefiniteResume(String day)`); lịch tạm dừng không ngày có `valid_from` bằng ngày này. Chọn năm 2999 để `nextDay` và so sánh chuỗi vẫn đúng, không đụng ngày thật (ô chọn ngày chỉ tới 1 năm). Dữ liệu đã có không đổi; sao lưu cũ đọc bình thường.
- **Miền (`timetable.dart`):** `pauseEdits(..., resumeDay: indefiniteResumeDay)` dùng lại như cũ (dừng lịch cũ, `StartSchedule.like(validFrom: ngày chưa rõ)`). `PausedGroup.resumeDay` có thể là ngày chưa rõ; thêm `bool get indefinite`. `previewEdits` bỏ qua ngày chưa rõ khi gom "ngày bắt đầu sau hôm nay" để xét giới hạn an toàn (không có ngày thật để xét); `resumeUlFlags` (uống lại ngay) không đổi.
- **ViewModel (`SchedulePauseViewModel`):** thêm `resumeUnknown` (bool, mặc định false), `setResumeUnknown(bool)`; `resumeDay` trả ngày chưa rõ khi `resumeUnknown`.
- **Chữ hiển thị ngày uống lại:** `resumeDayText` trả "chưa rõ ngày" khi gặp ngày chưa rõ (một chỗ chung, mọi nơi hiện ngày uống lại tự đúng: Thời gian biểu, Chi tiết sản phẩm, Sửa giờ, Lần uống hôm nay).
- **Nhắc giờ, Lần uống hôm nay, kho, "ngày đủ uống":** không đổi code: lịch bắt đầu năm 2999 không bao giờ tới hạn nên không có lần uống, không nhắc, không tính vào ngày đủ uống (đã đúng cho tạm dừng có ngày).
- **Lỗi và biên:**
  - Chọn "Chưa biết ngày uống lại" rồi chọn ngày: ngày thật thắng, bỏ tích.
  - Đổi một nhóm đang chưa rõ ngày sang ngày thật: "Đặt ngày uống lại" (như "Đổi ngày uống lại" hiện nay). Không có đường đổi ngược từ ngày thật về chưa rõ trong bảng này; muốn vậy thì "Uống lại từ hôm nay" rồi tạm dừng không ngày.
  - "Uống lại từ hôm nay" từ nhóm chưa rõ ngày: như nhóm có ngày (có bảng cảnh báo giới hạn nếu vượt; lần đã đánh dấu hôm nay thì từ ngày mai).

## Tiêu chí đạt

- [ ] Bảng Tạm dừng có tùy chọn "Chưa biết ngày uống lại"; tích thì ô ngày mờ đi, hiện "Chưa rõ"; "Tạm dừng" ghi lịch không ngày.
- [ ] Sau khi tạm dừng không ngày: sản phẩm nằm ở "Đang tạm dừng" với chữ "chưa rõ ngày uống lại"; không có lần uống, không nhắc, kho và "ngày đủ uống" không tính; lần đã đánh dấu hôm nay giữ nguyên.
- [ ] "Uống lại từ hôm nay" và "Đặt ngày uống lại" ở bảng sản phẩm đang tạm dừng chạy đúng với nhóm chưa rõ ngày; "Đặt ngày uống lại" chọn được ngày thật.
- [ ] Chi tiết sản phẩm, Thời gian biểu, Sửa giờ, Lần uống hôm nay hiện đúng chữ cho nhóm chưa rõ ngày (không hiện năm 2999).
- [ ] Sao lưu rồi phục hồi giữ nhóm chưa rõ ngày; dữ liệu cũ có ngày không đổi.
- [ ] Chữ 200% ở 360 dp: không tràn; vùng chạm 48 dp.
- [ ] Test miền (`pauseEdits`, `Timetable.paused`), ViewModel, màn và dữ liệu thật; test tạm dừng có ngày hiện có vẫn qua.

## Tệp tài liệu phải sửa khi duyệt

- `docs/specs/planner.md` (mục Tạm dừng) và `docs/design/planner.md`, `docs/status.md`.

## Ngoài phạm vi

- Nhắc hỏi lại sau một thời gian ("đã uống lại chưa?").
- Tạm dừng theo từng giờ hay từng thứ của một sản phẩm (vẫn theo sản phẩm).
- Bỏ ngày kết thúc của lịch đã có ngày kết thúc (ở Đặt lịch).

## Câu hỏi còn mở

1. Ngày "chưa rõ" dùng ngày đặc biệt (năm 2999) để khỏi đổi lược đồ CSDL: đề xuất làm vậy. Cách khác là thêm cột mới (nhiều việc hơn, cần nâng lược đồ). Chủ dự án chọn?
2. Có cần giới hạn thời gian tạm dừng không ngày (vd. tự hỏi sau 30 ngày)? Đề xuất: không, nằm ngoài phạm vi.
