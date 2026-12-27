# Đặc tả: Hoạt động tự thêm

Trạng thái: Đã duyệt (11/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/custom-activity.md](../design/custom-activity.md) (làm sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026

## Mục tiêu

Người dùng tự thêm hoạt động chưa có trong thư viện (vd. pickleball), kèm số calo của 1 giờ tập. Sau đó ghi buổi tập bằng hoạt động này như mọi hoạt động khác.

## Hiện nay

- Thư viện có 57 hoạt động, mỗi hoạt động có MET lấy từ 2024 Adult Compendium (`tools/build_pack.py`).
- Calo của buổi tập tính theo công thức MET × cân nặng × số giờ.
- Mức vừa và mạnh xác định theo ngưỡng MET (vừa từ 3 MET, mạnh từ 6 MET) để đếm phút vận động mỗi tuần theo Physical Activity Guidelines. Cờ "tăng cơ" dùng để đếm số ngày tập tăng cơ.
- Hoạt động không có trong thư viện thì không ghi được.

## Người dùng và tình huống

- Người chơi pickleball tìm "pickleball", không thấy. Họ chạm "Thêm hoạt động", nhập tên, chọn mức gắng sức, nhập "1 giờ khoảng 400 kcal", lưu. Hoạt động vừa thêm được chọn sẵn, họ ghi buổi tập 60 phút.
- Lần sau, "Pickleball" nằm trong nhóm "Hoạt động của bạn" ở màn Thêm buổi tập.

## Ràng buộc

- Số calo là **số người dùng tự nhập**, app không kiểm và không gợi ý. Chỗ hiện số ghi rõ "số bạn nhập". App không dựng MET cho hoạt động tự thêm và không thêm chuẩn mới.
- Mức gắng sức do người dùng chọn. App dùng mức này để đếm phút vừa và mạnh như với hoạt động của thư viện. Mức "Nhẹ" không tính vào phút vận động, giống hoạt động dưới 3 MET trong thư viện.
- Dữ liệu ở trên máy, nằm trong CSDL mã hóa, có trong bản sao lưu.
- Không có quảng cáo, không gửi dữ liệu ra ngoài.

## Nguồn

Không có con số mới. Ngưỡng vừa, mạnh và cách đếm phút tương đương vừa giữ như hiện nay (Physical Activity Guidelines, bản 2). Calo của hoạt động tự thêm là dữ liệu do người dùng nhập, giống món tự nhập theo nhãn.

## Thiết kế kỹ thuật

- **Dữ liệu (đổi lược đồ, có di chuyển):**
  - Bảng mới `custom_activities`:
    - `id`;
    - `name` (bắt buộc, 1–40 ký tự, không trùng tên khác trong bảng hay tên trong thư viện, so không phân biệt hoa thường và dấu);
    - `kcal_per_hour` (REAL, lớn hơn 0, tối đa 2.000, có thể để trống);
    - `intensity` (`light` | `moderate` | `vigorous`);
    - `muscle_strengthening` (0/1);
    - `aerobic` (0/1, mặc định 1; lược đồ v18, thêm 27/12/2026): 0 là chỉ tập tăng cơ, phút không tính vào phút vận động;
    - `archived` (0/1).
  - Buổi tập dùng hoạt động tự thêm lưu `activity_code = 'custom:<id>'`, không đổi bảng `workout_entries`.
  - Bản sao lưu cũ khôi phục được như trước (bảng mới để trống).
- **Engine (`health_engine`, kèm `tools/reference_engine.py` và ca test):**
  - `WorkoutEntry` có thêm phần tùy chọn `custom` (`kcalPerHour`, `intensity`, `muscleStrengthening`).
  - `workoutKcal`: nếu có `custom` thì tính `kcalPerHour × số giờ`, không nhân cân nặng. Nếu `kcalPerHour` để trống thì trả `NotComputed`.
  - `activitySummary`: lấy mức vừa, mạnh từ `intensity`, và cờ tăng cơ từ `muscleStrengthening`; `aerobic` tắt thì không cộng phút (như bài tạ có sẵn).
  - Engine vẫn không đọc CSDL: app đọc hoạt động tự thêm rồi gắn vào `WorkoutEntry` trước khi gọi engine.
- **App:**
  - `journal_db` có thêm các hàm `customActivities()`, `addCustomActivity()`, `updateCustomActivity()`, `archiveCustomActivity()`.
  - Repository buổi tập đọc thư viện cùng danh sách hoạt động tự thêm. ViewModel của màn Thêm buổi tập có thêm nhóm "Hoạt động của bạn".
- **Màn Thêm buổi tập (chủ dự án gợi ý 11/12/2026; chỗ đặt chốt ở thiết kế UX, duyệt 11/12/2026):**
  - Dòng "Thêm hoạt động" là dòng cuối của nhóm "Hoạt động của bạn" (nhóm luôn hiện, ngay dưới "Gần đây"), không ở cuối cả màn.
  - Tìm không thấy thì màn tìm có nút "Thêm “{chữ đang gõ}”", mở biểu mẫu điền sẵn tên.
  - Hoạt động tự thêm nằm trong nhóm "Hoạt động của bạn", ngay dưới "Gần đây".
  - Đang bật "Ẩn số calo": biểu mẫu không có ô calo, danh sách không hiện số calo (thiết kế UX, duyệt 11/12/2026).
- **Biểu mẫu thêm, sửa:**
  - Các ô: tên, mức gắng sức (Nhẹ, Vừa, Mạnh, kèm một dòng giải thích mỗi mức), số kcal của 1 giờ (không bắt buộc), "Tập tăng cơ" (bật/tắt).
  - Bật "Tập tăng cơ" thì có thêm "Có cả vận động liên tục" (từ 27/12/2026, [kiem-toan-dinh-duong-quyet-dinh](kiem-toan-dinh-duong-quyet-dinh.md), mục 8), mặc định tắt. Hoạt động tạo trước đó mở ra với công tắc này bật, nên kết quả cũ không đổi.
  - Lưu xong thì quay lại màn Thêm buổi tập, hoạt động mới được chọn sẵn.
- **Sửa, xóa:**
  - Mở từ dòng của hoạt động tự thêm (cách mở chốt ở thiết kế UX).
  - Sửa số calo hay mức gắng sức thì mọi buổi tập cũ của hoạt động đó tính lại theo số mới, vì buổi tập chỉ lưu mã hoạt động.
  - Xóa một hoạt động đã có buổi tập thì app chỉ ẩn hoạt động khỏi danh sách chọn. Buổi tập cũ vẫn hiện tên và vẫn tính.
- **Lỗi và biên:**
  - Tên trống hay trùng thì báo ngay dưới ô.
  - Số kcal phải lớn hơn 0 và không quá 2.000.
  - Hoạt động để trống kcal: buổi tập không có số calo (hiện "Chưa có số calo"), vẫn tính phút vận động.

## Tiêu chí đạt

- [x] Thêm "Pickleball", Vừa, 400 kcal/giờ: ghi 90 phút thì hiện 600 kcal, cộng 90 phút vừa vào tổng tuần.
- [x] Mạnh: phút tính gấp đôi trong phút tương đương vừa. Nhẹ: không tính vào phút vận động.
- [x] Bật "Tập tăng cơ": ngày có buổi tập đó được đếm vào số ngày tập tăng cơ; phút chỉ cộng khi bật thêm "Có cả vận động liên tục".
- [x] Calo không đổi theo cân nặng: đổi cân nặng trong hồ sơ, số calo vẫn là 600.
- [x] Để trống kcal: buổi tập ghi được, không có số calo, phút vẫn tính.
- [x] Tên trùng với hoạt động của thư viện hay hoạt động tự thêm khác (không phân biệt hoa thường và dấu): báo lỗi, không lưu.
- [x] Tìm "pickle" không thấy: có nút "Thêm “pickle”", mở biểu mẫu điền sẵn tên.
- [x] Sửa kcal từ 400 thành 500: buổi tập 90 phút cũ thành 750 kcal.
- [x] Xóa hoạt động đã có buổi tập: không còn trong danh sách chọn; Nhật ký vẫn hiện "Pickleball" và số calo.
- [x] Sao lưu rồi khôi phục giữ nguyên hoạt động tự thêm; khôi phục bản sao lưu cũ (chưa có bảng mới) vẫn được.
- [x] Engine Dart và `reference_engine.py` cho cùng kết quả trên ca test của hoạt động tự thêm.
- [x] Máy hẹp 320 dp, chữ 200%: biểu mẫu không tràn, đạt chuẩn trợ năng.

## Ngoài phạm vi

- Nhập MET, nhập calo theo nhịp tim, đồng hồ hay thiết bị đeo.
- Gợi ý số calo cho người dùng.
- Chia sẻ hoạt động giữa các máy.
- Thêm hoạt động mới vào thư viện chung (chủ dự án chốt 11/12/2026).

## Đã chốt (chủ dự án, 11/12/2026)

1. Người dùng nhập **kcal của 1 giờ**, không nhập MET; calo không đổi theo cân nặng.
2. Mức gắng sức (Nhẹ, Vừa, Mạnh) do **người dùng tự chọn**, app không suy ra.
3. Chỉ làm hoạt động tự thêm; không thêm hoạt động vào thư viện chung.

## Đã làm thêm khi code

- Buổi tập đọc ra kèm tên hoạt động tự thêm (`WorkoutRecord.customName`, kể cả hoạt động đã xóa), để Nhật ký hiện tên mà không phải đọc thêm danh sách hoạt động.
- Xóa hoạt động là ẩn ngay, có Hoàn tác (`ActivityRepository.delete` trả mục để Hoàn tác), như xóa mục ở Nhật ký. Hàm của `journal_db` là `setCustomActivityArchived(id, bool)` thay cho `archiveCustomActivity()`.
- Nhóm "Gần đây" chỉ có hoạt động của thư viện; hoạt động tự thêm đã ở nhóm "Hoạt động của bạn" ngay dưới, nên không lặp dòng.
- Đang bật "Ẩn số calo" mà chọn hoạt động tự thêm thì không có dòng tóm tắt (dòng này chỉ có số calo; hoạt động của thư viện vẫn hiện mức gắng sức như trước).
- Ô tên giới hạn 40 ký tự, không hiện bộ đếm (ảnh mẫu không có).
