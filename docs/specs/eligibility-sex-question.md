# Đặc tả: Hỏi giới tính ở bước Điều kiện, nam không bị hỏi mang thai

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt; chủ dự án duyệt 05/12/2026 -->
Thiết kế UX: [docs/design/eligibility-sex-question.md](../design/eligibility-sex-question.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 05/12/2026
Bổ sung cho: [điều kiện dùng app](eligibility-caution-water.md)

## Mục tiêu

Người dùng nam không bị hỏi "Đang mang thai hoặc cho con bú?" và không thấy câu chữ về mang thai khi cài đặt.

## Người dùng và tình huống

- Người mới cài app: chọn giới tính ngay ở bước Điều kiện (1/3). Chỉ khi chọn "Nữ" mới có câu mang thai, cho con bú.
- Người đang dùng app: không đổi gì, vì đã qua bước này.

## Ràng buộc

- Quy tắc trong AGENTS.md áp dụng. Giới hạn MVP giữ nguyên: từ 18 tuổi, không mang thai, không cho con bú.
- Không ghi đĩa, không tạo khóa trước khi đồng ý: giới tính chọn ở 1/3 chỉ nằm trong RAM tới khi bấm "Đồng ý và tiếp tục".
- Không đổi engine, gói dữ liệu, lược đồ CSDL (cột `profile.sex` đã có).
- Không đổi văn bản đồng ý và phiên bản đồng ý: bản đầy đủ đã liệt kê giới tính sinh học.

## Nguồn

Không có số liệu hay quy tắc chuẩn mới; chỉ đổi luồng hỏi.

## Thiết kế kỹ thuật

- **Dữ liệu:** `ConsentInput` thêm `sex`; `DbOpener.createNew` ghi `profile.sex` cùng tuổi và câu thận trọng. `ConsentProfileState` thêm `sex`; `upgradeHealthConsent` nhận và ghi `sex`. Kho trong RAM (`InMemoryJournalRepository`) làm tương ứng.
- **Interface:** `OnboardingRepository.completeFirstConsent` và `completeUpgradeConsent` thêm `sex`. Luật điều kiện vẫn ở `OnboardingViewModel`: nữ phải không mang thai, không cho con bú; nam không xét câu này. Không có interface nền tảng mới.
- **Luồng xử lý:**
  1. Điều kiện (1/3): Tuổi → Giới tính sinh học (Nam, Nữ, không chọn sẵn) → chỉ khi chọn Nữ: "Đang mang thai hoặc cho con bú?" → câu thuốc theo chỉ định, bệnh mạn tính.
  2. "Tiếp tục" bật khi đã có tuổi, giới tính, câu thận trọng và, nếu là nữ, câu mang thai. Đổi sang Nam thì câu mang thai ẩn và câu trả lời của nó bị bỏ qua.
  3. Chưa dùng được: với nam (chỉ do dưới 18 tuổi), câu chữ không nhắc mang thai, cho con bú.
  4. Hồ sơ cơ thể (3/3): không hỏi lại giới tính, còn chiều cao, cân nặng, mức vận động. Chọn nhầm thì sửa ở Tôi → Hồ sơ.
  5. Nâng cấp CSDL `khung-tam-0`: bước Điều kiện điền sẵn tuổi và giới tính từ hồ sơ cũ (nếu có); các câu Có/Không vẫn không chọn sẵn.
- **Lỗi và biên:**
  - CSDL tạo trước bản này, dừng ở 3/3, chưa có giới tính: 3/3 vẫn hiện ô giới tính. Không hỏi lại mang thai, vì đã trả lời "Không" ở 1/3 mới tới được đây.
  - Đổi Nam thành Nữ ở Hồ sơ: không hỏi lại; khung nhắc mang thai ở Hồ sơ hiện khi chọn Nữ (đã làm 05/12/2026).

## Tiêu chí đạt

- [x] Điều kiện chưa chọn giới tính: không có câu mang thai, "Tiếp tục" tắt (test màn).
- [x] Chọn Nam: không có câu mang thai; có tuổi từ 18 và câu thận trọng là sang được Đồng ý (test màn).
- [x] Chọn Nữ: có câu mang thai, phải trả lời mới tiếp tục được; trả lời "Có" thì sang Chưa dùng được (test màn).
- [x] Chọn Nữ, trả lời "Có", rồi đổi sang Nam: dùng được (test màn và ViewModel).
- [x] Nam dưới 18 tuổi: màn Chưa dùng được không có chữ "mang thai" (test màn).
- [x] Đồng ý xong: CSDL lưu giới tính đã chọn; 3/3 không có ô giới tính; hồ sơ lưu đúng giới tính (test CSDL và màn).
- [x] CSDL chưa có giới tính, dừng ở 3/3: vẫn hỏi giới tính (test màn).
- [x] Trước khi đồng ý không tạo tệp hay khóa (giữ test hiện có).
- [x] Nâng cấp `khung-tam-0` có giới tính cũ: điền sẵn ở Điều kiện (test màn).

## Ngoài phạm vi

- Hỗ trợ mang thai, cho con bú (giai đoạn 2).
- Hỏi lại câu mang thai khi đổi giới tính ở Hồ sơ.

## Quyết định khi duyệt

- Bước 3/3 ẩn hẳn ô giới tính khi đã chọn ở 1/3, để không hỏi hai lần (chốt 05/12/2026).
