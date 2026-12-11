# Đặc tả: Vận động theo tuần

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/activity-weekly.md](../design/activity-weekly.md) (chưa viết)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 6/7); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

Engine đã tính phút vận động vừa, mạnh, phút tương đương vừa và số ngày tập tăng cơ theo Physical Activity Guidelines (`activitySummary`), nhưng app chỉ dùng số này để **gợi ý mức vận động** trong hồ sơ. Người dùng ghi buổi tập mà không thấy tuần này đã được bao nhiêu phút so với mức khuyến nghị. Đặc tả này thêm:

1. **Thẻ "Vận động tuần này"** ở Hôm nay (bật tắt được như các thẻ khác).
2. **Màn "Vận động"**: tuần này và 4 tuần trước, mỗi tuần phút tương đương vừa và số ngày tập tăng cơ.

## Người dùng và tình huống

- **Giữa tuần:** người dùng thấy "90 phút vận động vừa (tương đương) · mức khuyến nghị 150–300 phút mỗi tuần", "Tập tăng cơ 1 / 2 ngày".
- **Xem lại tháng:** màn Vận động cho thấy 4 tuần trước, tuần nào dưới 150 phút.

## Ràng buộc

- **Chỉ chuẩn đã dùng:** người lớn 150–300 phút vận động vừa hoặc 75–150 phút vận động mạnh mỗi tuần, 1 phút mạnh ≈ 2 phút vừa; tập tăng cơ từ 2 ngày mỗi tuần (Physical Activity Guidelines for Americans, bản 2). Số lấy từ gói dữ liệu (`weeklyModerateMinRange`, `strengthDaysTarget`), không viết cứng.
- **Không gợi ý giáo án**, không đề xuất bài tập, không nhắc "hãy tập thêm".
- **Không có chuẩn mới**, không có mục tiêu bước chân, không lấy dữ liệu từ thiết bị đeo hay Health Connect.
- **Vận động nhẹ** không tính vào phút (như hiện nay).
- **Chế độ thận trọng:** hiện như người dùng thường kèm dòng nhắc chung (đề xuất câu hỏi 3).
- **Tuổi 18:** dùng chuẩn người lớn như hiện nay (gói dữ liệu quyết định).

## Nguồn

- Physical Activity Guidelines for Americans, bản 2 (HHS), đã có trong gói và AGENTS.md; link và ngày tra theo gói hiện có. Nếu thiết kế thêm câu giải thích mới về chuẩn, phải đối chiếu câu gốc bằng Claude in Chrome trước và ghi ngày tra.
- MET và ngưỡng vừa, mạnh: 2024 Adult Compendium, gói hiện có.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ. Đọc buổi tập bằng `workoutsBetween` có sẵn.
- **Interface:**
  - **Engine:** không có hàm mới; dùng `activitySummary(pack, workouts)` cho từng tuần. Không đổi `tools/reference_engine.py`.
  - **`JournalDayRepository.watchActivityWeeks(DateTime today, int weeks)`** (mới, thay hoặc mở rộng `watchActivityWeek`): buổi tập của tuần này và 4 tuần trước, một truy vấn, theo dõi bảng buổi tập.
  - **`ActivityWeeklyViewModel`**, màn `ActivityWeeklyScreen` ở `ui/activity/` (tính năng mới); thẻ Hôm nay ở `ui/today/widgets/`.
  - **Cài đặt thẻ:** thêm công tắc "Vận động tuần này" vào nhóm "Thẻ ở màn Hôm nay" (lưu như các công tắc thẻ hiện có).
- **Luồng xử lý:**
  1. **Thẻ ở Hôm nay** (khi bật): "Vận động tuần này" · "{x} phút vận động vừa (tương đương)" với thanh có vạch 150 và 300 · "Tập tăng cơ {k} / 2 ngày". Chạm mở màn Vận động.
  2. **Màn Vận động:** tuần này trên cùng (phút vừa, phút mạnh, phút tương đương, số ngày tăng cơ, danh sách buổi tập theo ngày); dưới là 4 tuần trước, mỗi tuần một hàng có thanh và số.
  3. Câu cố định dưới thanh: "Mức khuyến nghị cho người lớn: 150–300 phút vận động vừa mỗi tuần, hoặc 75–150 phút vận động mạnh; 1 phút mạnh tính bằng 2 phút vừa." (chữ cuối cùng do thiết kế chốt, số lấy từ gói).
  4. Ghi, sửa, xóa buổi tập: thẻ và màn cập nhật ngay.
- **Lỗi và biên:**
  - **Tuần chưa có buổi tập:** thẻ hiện "Chưa ghi buổi tập nào tuần này"; màn vẫn hiện thanh 0.
  - **Buổi tập qua nửa đêm:** tính vào ngày bắt đầu (như hiện nay).
  - **Hoạt động tự thêm đã ẩn:** vẫn tính theo mức gắng sức đã chọn (như hiện nay).
  - **Trên 300 phút:** thanh đầy, số vẫn hiện đúng; không có cảnh báo (chuẩn không đặt giới hạn trên).
  - **Ngày tập tăng cơ:** một ngày có nhiều buổi tăng cơ vẫn là 1 ngày.

## Tiêu chí đạt

- [ ] Tuần có 60 phút vừa và 30 phút mạnh: phút tương đương 120, khớp `activitySummary`.
- [ ] Hai buổi tăng cơ cùng một ngày: "Tập tăng cơ 1 / 2 ngày".
- [ ] Buổi tập nhẹ không làm tăng phút.
- [ ] Đầu tuần (theo câu hỏi 1) thẻ về 0; tuần trước xuất hiện ở màn Vận động.
- [ ] Màn Vận động hiện đúng 5 tuần (tuần này và 4 tuần trước); số của từng tuần khớp `activitySummary` với buổi tập của tuần đó.
- [ ] Tắt công tắc "Vận động tuần này": thẻ không hiện, không đọc buổi tập cho thẻ.
- [ ] Số 150, 300, 75, 150, 2 đọc từ gói dữ liệu, không viết cứng trong app (test đổi gói giả thì chữ đổi theo).
- [ ] Không có chuỗi ARB mới khuyên tập thêm hay gợi ý bài tập.
- [ ] Trình đọc màn hình đọc được thanh: số phút và mức khuyến nghị.

## Ngoài phạm vi

- Mục tiêu tự đặt, bước chân, nhịp tim, thiết bị đeo.
- Nhắc tập, thông báo tổng kết tuần.
- Lịch kế hoạch buổi tập (đã có ở planner, không đổi).
- Hơn 4 tuần trước.

## Câu hỏi còn mở

1. **Tuần tính thế nào:** đề xuất tuần lịch thứ hai tới chủ nhật (dễ hiểu, khớp "mỗi tuần" của chuẩn). Phương án khác: 7 ngày gần nhất (đang dùng cho gợi ý mức vận động).
2. **Thẻ ở Hôm nay mặc định bật hay tắt:** đề xuất tắt cho người đã cài (không đổi Hôm nay đang gọn), bật cho người cài mới.
3. **Chế độ thận trọng:** đề xuất hiện như thường kèm dòng nhắc chung, vì chuẩn vận động không thuộc phần bị ẩn (ODA) của chế độ thận trọng.
