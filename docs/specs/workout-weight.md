# Đặc tả: Giữ calo buổi tập theo cân nặng lúc ghi

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/workout-weight.md](../design/workout-weight.md)
Thứ tự MVP: việc còn treo của [rà soát Flutter 08/12/2026](../audit-flutter-best-practices-2026-12-08.md), mục 9.1 ("Đổi cân nặng làm lệch calo vận động quá khứ"; [status.md](../status.md), mục 158). Chủ dự án giao làm liền đặc tả, thiết kế và code trong một PR (16/12/2026: "làm hết 1 lần luôn đi"); duyệt lại cả ba khi duyệt PR.

## Mục tiêu

Calo của buổi tập theo thư viện = MET × cân nặng × số giờ. Hiện cân nặng lấy từ Hồ sơ lúc mở app, nên khi người dùng sửa cân nặng, calo của **mọi buổi tập đã ghi** (kể cả các ngày trước) đổi theo. Calo đã đốt là việc đã xảy ra, không nên đổi khi cân nặng hôm nay đổi. Cần lưu cân nặng vào từng buổi tập lúc ghi, và tính calo theo số đã lưu.

## Người dùng và tình huống

- Người dùng ghi buổi tập hằng ngày. Sau một tháng cân nặng giảm từ 70 xuống 66 kg, họ sửa Hồ sơ. Hiện calo đốt của cả tháng trước giảm khoảng 6%, số ở Nhật ký các ngày cũ đổi mà người dùng không sửa gì. Sau khi sửa: buổi tập cũ giữ số cũ, buổi tập ghi từ lúc này tính theo 66 kg.

## Hiện trạng

- `workout_entries` có `start_at`, `tz_offset`, `day`, `activity_code`, `minutes`, `plan_id`, `plan_day`; không có cân nặng.
- `workoutKcal` (`packages/health_engine/lib/src/energy.dart`) dùng `Profile.weightKg` hiện tại. Nơi gọi: báo cáo ngày (`dailyReport`, dòng "Vận động" của thẻ Năng lượng), Nhật ký (`DiaryViewModel.kcalFor`), màn ghi buổi tập (`WorkoutLogViewModel.kcal`).
- Hoạt động tự thêm tính theo số calo một giờ người dùng nhập, không theo cân nặng (đặc tả custom-activity); sửa số đó thì buổi cũ tính theo số mới (chủ ý của đặc tả đó, giữ nguyên).

## Ràng buộc

- Chuẩn không đổi: MET của 2024 Adult Compendium, công thức kcal ≈ MET × kg × giờ.
- Dữ liệu ở máy; thêm cột bằng di chuyển lược đồ, không mất dữ liệu cũ. Bản sao lưu cũ khôi phục được.
- Đổi engine thì đổi cả `tools/reference_engine.py` và sinh lại fixtures (AGENTS.md, quy tắc 2).

## Nguồn

- Không thêm số hay quy tắc mới. Công thức calo theo MET: [2024 Adult Compendium](https://pacompendium.com/) (đã có trong gói).

## Thiết kế kỹ thuật

### 1. Dữ liệu (lược đồ v15)

- `workout_entries.weight_kg REAL CHECK (weight_kg IS NULL OR weight_kg > 0)`: cân nặng trong Hồ sơ lúc ghi buổi tập.
- Di chuyển v14 → v15: thêm cột, rồi điền cân nặng hiện tại của Hồ sơ cho mọi buổi đã có. Buổi cũ vì vậy giữ đúng số đang hiện lúc nâng cấp; không có buổi nào đổi số khi cập nhật app.
- Hồ sơ chưa có cân nặng (chưa xong bước Hồ sơ) thì cột để `NULL`.

### 2. Ghi

- Thêm buổi tập (ghi tay, "Đã tập" theo lịch): lấy cân nặng trong cùng câu lệnh `INSERT` (`(SELECT weight_kg FROM profile WHERE id = 1)`). Interface `addWorkout`, `logWorkoutPlanSession` không đổi.
- Sửa buổi tập (giờ, hoạt động, số phút): **giữ** cân nặng đã lưu. Cân nặng là của lúc tập, không phải của lúc sửa.
- Ghi buổi cho một ngày đã qua: dùng cân nặng hiện tại (app không có cân nặng theo ngày).
- Sửa Hồ sơ: không đụng buổi tập đã ghi.

### 3. Tính

- `WorkoutEntry.weightKg` (mới, có thể `null`): đọc từ cột.
- `workoutKcal`: `MET × (w.weightKg ?? p.weightKg) × giờ`. `null` (dòng chưa có cân nặng, buổi tập chưa ghi như số xem trước lúc chọn hoạt động) thì dùng Hồ sơ hiện tại như trước.
- Màn sửa buổi tập: số calo xem trước dùng cân nặng đã lưu của buổi đó.
- Hoạt động tự thêm: không đổi (không theo cân nặng).

### 4. Ngoài cột mới, không đổi

- Mục tiêu calo, mục tiêu đạm (theo cân nặng) của mọi ngày, kể cả ngày đã qua, vẫn tính theo Hồ sơ hiện tại. Lý do: mục tiêu là mức tham chiếu cho người dùng lúc này, không phải việc đã xảy ra; lưu Hồ sơ theo ngày là thay đổi lớn hơn nhiều (mọi chỗ dùng Hồ sơ) mà chưa có nhu cầu.
- Gợi ý mức vận động từ buổi tập tính theo số phút, không theo calo: không đổi.

### 5. Lỗi và biên

- Ghi bằng giao dịch như cũ; câu `INSERT` lấy cân nặng trong cùng câu nên không có lúc nào buổi tập đã ghi mà chưa có cân nặng (trừ khi Hồ sơ không có).
- Bản sao lưu cũ (lược đồ < 15): khôi phục rồi di chuyển như CSDL cũ, buổi tập nhận cân nặng của Hồ sơ trong bản sao lưu.
- Xuất JSON đọc được: có thêm trường `weight_kg` của buổi tập.

## Tiêu chí đạt

- [ ] Ghi buổi tập lưu cân nặng của Hồ sơ lúc ghi; sửa Hồ sơ sau đó không đổi cân nặng đã lưu, không đổi calo của buổi đó.
- [ ] Sửa giờ, hoạt động, số phút của buổi tập giữ cân nặng đã lưu.
- [ ] "Đã tập" theo lịch lưu cân nặng như ghi tay.
- [ ] Nâng CSDL v14 lên v15: buổi cũ nhận cân nặng hiện tại của Hồ sơ.
- [ ] Engine (Dart và Python, fixtures): buổi có cân nặng tính theo cân nặng đó; buổi không có tính theo Hồ sơ; hoạt động tự thêm không đổi.
- [ ] Nhật ký, thẻ Năng lượng ngày cũ và số xem trước khi sửa buổi tập dùng cân nặng đã lưu.

## Ngoài phạm vi

- Lưu Hồ sơ theo ngày (mục tiêu calo, đạm của ngày đã qua theo Hồ sơ lúc đó).
- Cho người dùng sửa cân nặng của từng buổi tập.
- Hiện cân nặng đã lưu trên giao diện.
