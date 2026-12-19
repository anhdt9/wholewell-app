# Đặc tả: Nhiều hồ sơ trên một máy, một hộp nhiều người

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/nhieu-ho-so.md](../design/nhieu-ho-so.md) (làm sau khi đặc tả được duyệt)
Thứ tự: [plan](../plan.md) mục 2, dòng "Gia đình". "Nhiều hồ sơ trên một máy" thuộc giai đoạn 2. "Một hộp nhiều người" ghi ở giai đoạn 1, nhưng [rà soát tính năng 11/12/2026](../audit-tinh-nang-2026-12-11.md) đã dời sang làm cùng nhiều hồ sơ, vì chia một hộp cho nhiều người làm thay đổi cách trừ kho và cách tính ngày hết. Chủ dự án yêu cầu làm ngày 20/12/2026. Kho chung giữa nhiều máy, nhiều tài khoản có đặc tả riêng: [kho-chung.md](kho-chung.md).

## Mục tiêu

Một gia đình dùng chung một điện thoại. Mỗi người có hồ sơ riêng gồm tuổi, giới, cân nặng, lịch uống, nhật ký ăn, nước và buổi tập, và có mức khuyến nghị, giới hạn an toàn, cảnh báo riêng. Tủ thuốc bổ thì dùng chung: một hộp canxi cả nhà cùng uống được trừ đúng theo lượng của từng người, và ngày dự kiến hết tính theo lịch của mọi người dùng hộp đó.

## Người dùng và tình huống

- Hai vợ chồng dùng chung máy tính bảng ở nhà. Vợ mở app, chạm tên mình ở đầu màn Hôm nay, chọn "Chồng", rồi ghi bữa trưa cho chồng.
- Mẹ và con gái 25 tuổi cùng uống một hộp vitamin D. Mẹ uống 1 viên lúc 08:00, con uống 1 viên lúc 20:00. Kho báo hộp còn 40 viên, hết sau khoảng 20 ngày.
- 08:00 có nhắc giờ uống cho cả bố và mẹ. Mỗi người có một thông báo riêng, bấm "Đã uống" trên thông báo nào thì chỉ ghi cho người đó.
- Con trai đi du học, không dùng máy nữa. Bố xóa hồ sơ của con: nhật ký và lịch của con mất, hộp thuốc dùng chung vẫn còn.

## Ràng buộc

- Theo [AGENTS.md](../../AGENTS.md):
  - Dữ liệu chỉ ở trên máy, trong CSDL mã hóa.
  - Không máy chủ, không thêm SDK.
  - Không thêm chuẩn tham chiếu, không đổi số liệu hay cách tính của engine.
  - Không quảng cáo.
- **Đối tượng không đổi:** mỗi hồ sơ qua đúng màn Điều kiện như hiện nay: từ 18 tuổi, không mang thai, không cho con bú, có câu hỏi chế độ thận trọng. Trẻ em, mang thai và cho con bú là tính năng giai đoạn 2 riêng, cần thêm số liệu vào gói, phương trình mục tiêu calo cho trẻ em và bước rà pháp lý dữ liệu trẻ em. Đặc tả này chỉ để chỗ cho các tính năng đó, không làm.
- **Đồng ý dữ liệu sức khỏe theo từng người** ([plan](../plan.md) mục 5; Luật 91/2025/QH15): sức khỏe là dữ liệu nhạy cảm, nên người có dữ liệu phải tự đồng ý.
  - Người cầm máy không đồng ý thay người lớn khác. Mỗi hồ sơ có bản ghi đồng ý riêng, qua màn đồng ý riêng, ô không đánh sẵn.
  - Rút đồng ý của một hồ sơ thì xóa ngay mọi dữ liệu của hồ sơ đó trên máy.
- **Không có bức tường giữa các hồ sơ:** ai cầm máy đã mở khóa cũng xem được mọi hồ sơ. Màn đồng ý và chính sách quyền riêng tư phải nói rõ điều này, không hứa kín giữa các người dùng chung máy.
- Thông báo trên màn hình khóa vẫn chỉ hiện chữ chung, không hiện tên chất, tên sản phẩm hay liều ([đặc tả nhắc giờ](schedule-reminders.md)).
- Theo kiến trúc: màn chỉ ghép thành phần; ViewModel không import `material_ui`; repository không import repository khác. Thêm vi phạm thì test kiểm toán báo lỗi.
- Nâng cấp từ bản một hồ sơ không mất dữ liệu: người dùng hiện có trở thành hồ sơ đầu tiên, mọi số trên màn giữ nguyên.

## Nguồn

Không có số liệu hay quy tắc dinh dưỡng mới. Mỗi hồ sơ dùng đúng nhóm tham chiếu NASEM theo tuổi và giới như hiện nay.

Ba điểm sau là **quy tắc của app**, không phải chuẩn:
- Tối đa 6 hồ sơ.
- Lượng thuốc của mọi người cùng trừ vào một hộp.
- Ngày dự kiến hết tính theo tổng lịch của mọi hồ sơ.

## Thiết kế kỹ thuật

### Chia dữ liệu: của từng người và của cả máy

| Của từng hồ sơ | Của cả máy (dùng chung) |
|---|---|
| Hồ sơ cơ thể, điều kiện, chế độ thận trọng | Sản phẩm bổ sung, thành phần, dạng chất |
| Đồng ý dữ liệu sức khỏe; bước hướng dẫn ban đầu | Hộp (số còn lại, hạn dùng) |
| Cài đặt: giờ trong ngày, bữa có hay không, ẩn calo, chi tiết nhắc | Món tự tạo, món nhà nấu, hoạt động tự tạo |
| Thời gian biểu, lịch uống, dấu đã uống hay bỏ qua | Đồng ý thông báo, đồng ý Google Drive, sao lưu |
| Nhật ký món, lần uống, dòng chất nạp vào | Nhật ký lỗi |
| Nước: nhật ký, thời gian biểu, dấu | |
| Buổi tập, lịch tập | |
| Cảnh báo đã đọc, trạng thái giao diện riêng (`ui_state` theo hồ sơ) | |

Dữ liệu dùng chung không gắn với người nào. Riêng lần trừ hộp (`dose_box_deductions`) nối với lần uống, nên vẫn biết lần trừ đó của ai. Xóa một hồ sơ thì xóa luôn các lần trừ của hồ sơ đó, nhưng **không hoàn lại** số viên vào hộp, vì thuốc đã uống thật.

### Dữ liệu (lược đồ v17)

- **Bảng mới `profiles`** thay cho bảng một dòng `profile`:
  - Các cột cũ, cộng thêm `nickname` (1–20 ký tự, không trùng), `color` (chỉ số màu 0–5 của `design_system`), `created_at`, `onboarding_step`.
  - Dòng cũ `id = 1` chuyển sang với tên gọi mặc định "Tôi" và bước hướng dẫn lấy từ `meta.onboarding_step`.
- **`settings`, `water_schedule`:** bỏ ràng buộc `id = 1` bằng cách tạo lại bảng, chép dữ liệu rồi đổi tên. Thêm `profile_id` làm khóa.
- **Thêm `profile_id INTEGER NOT NULL DEFAULT 1`** vào:
  - `consents`, chỉ khi `kind = 'health_data'`; hai loại còn lại để `NULL`, tức là của cả máy.
  - `schedule_sets`, `schedules`.
  - `dose_entries`, `food_entries`, `intake_lines`, `water_entries`, `water_slots`.
  - `workout_entries`, `workout_plans`.
- **Index theo ngày** đổi thành `(profile_id, day)`, giữ được tốc độ truy vấn hiện tại.
- **`ui_state`:** khóa của hồ sơ thêm tiền tố `p<id>:`. Khóa của cả máy giữ nguyên.
- **`meta`:** thêm `active_profile_id`, là hồ sơ mở lần cuối.
- **Di chuyển:** chạy trong một giao dịch. Lỗi thì không đổi gì và báo lỗi như các lần nâng lược đồ trước. Mọi dòng cũ nhận `profile_id = 1`.

### Interface

Repository được chia theo phạm vi, giữ chữ ký các hàm hiện có để không phải viết lại 3.000 dòng code ghi và đọc:

- **`JournalRepository.forProfile(int profileId)`** trả một repository chỉ đọc và ghi dữ liệu của hồ sơ đó, dùng chung kết nối CSDL. Mọi câu SQL trên bảng của từng người thêm điều kiện `profile_id = ?`.
- **`DeviceRepository`** gồm sản phẩm, hộp, món tự tạo, món nhà nấu, hoạt động tự tạo, sao lưu, đồng ý cấp máy, và các hàm hồ sơ:
  - `profiles()`, `addProfile(...)`, `renameProfile(...)`, `deleteProfile(id)`, `setActiveProfile(id)`.
- **`stock_forecast`:** ngày dự kiến hết của một hộp cộng lịch của mọi hồ sơ đang dùng sản phẩm đó. Hiện nay chỉ tính lịch của một người.
- **Ứng dụng:** `ActiveProfile` (ChangeNotifier) giữ hồ sơ đang mở.
  - Provider cấp repository theo hồ sơ cho các ViewModel.
  - Đổi hồ sơ thì dựng lại cây màn dưới một `key` mới, nên mọi ViewModel đọc lại từ đầu, không có nguy cơ lẫn số của người trước.
- **Ghi nền từ thông báo ([ADR 0016](../adr/0016-ghi-nen-tu-thong-bao.md)):** payload của nút "Đã uống" mang `profileId`.
  - Engine không giao diện mở `forProfile(profileId)`, không dựa vào hồ sơ đang mở.
  - Hồ sơ đã bị xóa thì không ghi, chỉ mở app.
- **Mã thông báo:** mã báo thức phải không trùng giữa các hồ sơ, nên mã của mỗi hồ sơ nằm trong một khoảng riêng. Ví dụ: `profileId * 100000 + mã cũ`, vẫn vừa số nguyên 32 bit.
- **Widget:** mỗi widget đặt trên màn hình chính gắn với một hồ sơ (xem câu hỏi 3). Bản chụp trong `SharedPreferences` tách theo hồ sơ, và xóa khi hồ sơ bị xóa hoặc rút đồng ý.

### Luồng xử lý

1. **Thêm hồ sơ** (Tôi → Hồ sơ trong máy → Thêm người):
   1. Nhập tên gọi.
   2. Người đó tự đọc màn đồng ý dữ liệu sức khỏe. Màn này ghi rõ "ai dùng máy này cũng xem được hồ sơ của bạn".
   3. Qua màn Điều kiện. Không đủ điều kiện thì không lưu gì.
   4. Nhập hồ sơ cơ thể và giờ trong ngày.
   5. Chuyển sang hồ sơ mới.
2. **Đổi hồ sơ:** chạm tên hồ sơ ở đầu màn Hôm nay, chọn người khác. App ghi `active_profile_id` rồi dựng lại cây màn.
3. **Uống từ hộp chung:** đánh dấu đã uống thì trừ hộp như hiện nay (hộp mở trước, hạn gần trước) và ghi lần trừ gắn với lần uống của hồ sơ đó. Kho và ngày dự kiến hết hiện giống nhau ở mọi hồ sơ.
4. **Nhắc giờ:**
   - Mỗi hồ sơ có thông báo riêng.
   - Màn hình khóa chỉ hiện chữ chung. Ví dụ: "Đến giờ uống, 2 loại".
   - Khi đã mở khóa, thêm tên gọi. Ví dụ: "Mẹ · Đến giờ uống, 2 loại". Xem câu hỏi 2.
   - Nhắc uống nước cũng tách theo hồ sơ.
5. **Xóa hồ sơ hoặc rút đồng ý của một hồ sơ:**
   1. Xác nhận bằng cách gõ tên gọi.
   2. Xóa dữ liệu của hồ sơ, hủy báo thức, xóa bản chụp widget.
   3. Đặt lại các hộp đang dùng chung nếu cần.
   4. Không xóa được hồ sơ cuối cùng; muốn thế thì dùng "Xóa toàn bộ dữ liệu" như hiện nay.
6. **Sao lưu, khôi phục:**
   - Một tệp sao lưu chứa mọi hồ sơ, vì sao lưu thuộc cả máy.
   - Khôi phục bản cũ một hồ sơ vào bản mới thì lên lược đồ v17 như nâng cấp.
   - Bản sao lưu trên Google Drive của người bật Drive chứa dữ liệu của mọi hồ sơ, nên màn bật Drive phải nói rõ điều này.
7. **Xuất báo cáo, xuất dữ liệu ([đặc tả report-export](report-export.md)):** theo hồ sơ đang mở. Quyền xuất và xóa dữ liệu của mỗi người áp dụng cho hồ sơ của người đó.

### Lỗi và biên

- **Đủ 6 hồ sơ:** nút Thêm người tắt, kèm dòng giải thích.
- **Tên gọi trùng hoặc rỗng:** báo ngay tại ô nhập.
- **Hồ sơ bị xóa khi thông báo của nó còn hiện:** bấm "Đã uống" chỉ mở app, không ghi.
- **Hai hồ sơ cùng uống làm hộp về 0:** hộp hết như hiện nay. Lần trừ sau lấy hộp kế tiếp hoặc ghi không trừ kho, đúng như quy tắc trừ hộp hiện có.
- **Nâng lược đồ lỗi giữa chừng:** giao dịch hoàn lại, app mở bản cũ và báo lỗi theo luồng hiện có.
- **Hồ sơ đến tuổi đổi nhóm, hoặc trả lời mang thai ở màn Hồ sơ:** xử lý riêng cho từng hồ sơ như hiện nay. Báo "bản này chưa hỗ trợ" cho đúng hồ sơ đó, cho xuất hoặc xóa riêng hồ sơ đó.

## Tiêu chí đạt

- [ ] Nâng từ lược đồ v16 có dữ liệu lên v17:
  - mọi số ở Hôm nay, Kho, Lịch, lịch sử 30 ngày giống hệt trước khi nâng;
  - hồ sơ đầu có tên gọi "Tôi";
  - test chạy trên cả CSDL bộ nhớ và CSDL mã hóa.
- [ ] Hai hồ sơ ghi món cùng ngày: tổng chất, cảnh báo và calo của mỗi hồ sơ chỉ tính món của hồ sơ đó.
- [ ] Hồ sơ A 30 tuổi nữ, hồ sơ B 60 tuổi nam: mức khuyến nghị và giới hạn đúng nhóm NASEM của từng người, đối chiếu với ca test của engine.
- [ ] Hai hồ sơ cùng một lịch hằng ngày 1 viên trên hộp 40 viên:
  - mỗi lần uống trừ 1 viên;
  - ngày dự kiến hết là 20 ngày;
  - xóa một hồ sơ thì số còn lại giữ nguyên, ngày dự kiến hết tính lại theo lịch còn lại.
- [ ] Đổi hồ sơ thì mọi ViewModel đọc lại, không còn số nào của hồ sơ trước. Test chuyển qua lại trên Hôm nay, Ghi món, Kho, Lịch.
- [ ] "Đã uống" trên thông báo của hồ sơ B ghi cho B, kể cả khi hồ sơ đang mở là A, và cả khi app đã đóng. Hồ sơ đã xóa thì không ghi.
- [ ] Mã báo thức của các hồ sơ không trùng nhau. Xóa hồ sơ thì hủy hết báo thức của hồ sơ đó.
- [ ] Màn hình khóa không hiện tên chất, tên sản phẩm hay liều. Kiểm toán quyền riêng tư hiện có chạy với nhiều hồ sơ.
- [ ] Thêm hồ sơ:
  - không lưu gì trước khi người đó tự đồng ý và đủ điều kiện;
  - bản ghi đồng ý gắn đúng hồ sơ;
  - rút đồng ý thì xóa mọi bảng của hồ sơ đó, không đụng hồ sơ khác hay kho chung.
- [ ] Tối đa 6 hồ sơ. Không xóa được hồ sơ cuối cùng. Tên gọi không trùng.
- [ ] Sao lưu rồi khôi phục giữ đủ mọi hồ sơ. Khôi phục bản sao lưu cũ một hồ sơ cũng chạy được.
- [ ] Test kiểm toán kiến trúc và quyền riêng tư không thêm vi phạm. Đo lại gõ tìm món và cuộn Hôm nay trên S24: không chậm hơn [số đo hiện tại](../perf/2026-12-20-s24-ab-o-tim-tai-cho.json).
- [ ] Cập nhật [chính sách quyền riêng tư](../privacy-policy.md) và chữ trong app: nhiều người dùng chung máy, không kín giữa các hồ sơ, bản sao lưu chứa mọi hồ sơ.

## Chia đợt (mỗi đợt một PR, đều qua CI)

1. Lược đồ v17, di chuyển dữ liệu, `forProfile` và `DeviceRepository`, test di chuyển. Giao diện chưa đổi, app vẫn chỉ có một hồ sơ.
2. Quản lý hồ sơ (thêm, đổi tên, xóa), đồng ý theo từng hồ sơ, đổi hồ sơ ở Hôm nay.
3. Nhắc giờ, ghi nền và widget theo hồ sơ.
4. Hộp chung: ngày dự kiến hết theo mọi hồ sơ, xóa hồ sơ không hoàn kho; chính sách quyền riêng tư.

## Ngoài phạm vi

- Hồ sơ trẻ em, mang thai, cho con bú (giai đoạn 2, đặc tả riêng).
- Khóa riêng từng hồ sơ bằng mã PIN hay vân tay.
- Kho chung giữa nhiều máy hoặc nhiều tài khoản ([kho-chung.md](kho-chung.md)).
- So sánh hay tổng hợp số liệu giữa các hồ sơ, ví dụ "cả nhà hôm nay".
- Chép lịch uống từ hồ sơ này sang hồ sơ khác. Có thể làm sau nếu cần.
- Desktop, iOS.

## Câu hỏi còn mở

1. **Thời điểm:** theo plan, nhiều hồ sơ thuộc giai đoạn 2, sau cổng 2, trong khi MVP sắp thử kín. Đề xuất: duyệt đặc tả và thiết kế ngay, code trên nhánh riêng, gộp sau khi bản MVP đã lên thử kín, để bản thử kín không phải mang thêm lần nâng lược đồ lớn này. Hay anh/chị muốn đưa vào bản đầu?
2. **Tên gọi trên thông báo:** khi máy đã mở khóa, thông báo hiện "Mẹ · Đến giờ uống, 2 loại". Màn hình khóa thì không hiện tên. Đề xuất như vậy. Phương án khác là không bao giờ hiện tên, nhưng khi đó có hai thông báo giống hệt nhau mà không biết của ai.
3. **Widget:** đề xuất chọn hồ sơ khi đặt widget, mỗi widget gắn một hồ sơ, widget đang có gắn với hồ sơ đầu. Phương án khác: widget luôn theo hồ sơ đang mở trong app, đơn giản hơn nhưng dễ nhầm.
4. **Món tự tạo, món nhà nấu, hoạt động tự tạo:** đề xuất dùng chung cả máy, vì món nhà nấu thường cả nhà ăn chung. "Món gần đây" vẫn riêng từng người, vì lấy từ nhật ký. Hay anh/chị muốn tách riêng?
5. **Giới hạn 6 hồ sơ:** đề xuất 6, đủ cho một gia đình và giữ danh sách đổi hồ sơ gọn. Anh/chị muốn số khác?
