# Đặc tả: Kho dùng chung trong nhà

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/kho-dung-chung.md](../design/kho-dung-chung.md) (làm sau khi đặc tả được duyệt)
Thứ tự: [plan](../plan.md) mục 2, dòng "Gia đình", phần "Một hộp nhiều người" (giai đoạn 1). [Rà soát tính năng 11/12/2026](../audit-tinh-nang-2026-12-11.md) từng dời mục này sang làm cùng nhiều hồ sơ. Ngày 20/12/2026 chủ dự án chốt lại: đây là một tính năng tùy chọn, bật ở tab Tôi, để xem tình trạng dùng chung kho vi chất trên một điện thoại. Không làm thành nhiều hồ sơ đầy đủ, không đồng bộ giữa nhiều máy.

## Mục tiêu

Người am hiểu vi chất trong nhà mua thuốc bổ về cho cả nhà, nhập mọi hộp vào kho trên điện thoại của mình, rồi đặt lịch uống cho từng người: loại nào, giờ nào, bao nhiêu. App trừ kho theo lịch của mọi người và cho biết mỗi hộp còn bao nhiêu, ai đang dùng, khi nào hết.

## Người dùng và tình huống

- Chị Lan (chủ máy) mua canxi, vitamin D, omega-3, sắt về cho cả nhà 4 người. Chị bật "Kho dùng chung" trong tab Tôi, thêm "Anh Minh", "Mẹ", "Bé Na" (con 20 tuổi).
- Chị đặt lịch cho từng người:
  - Mẹ: canxi 1 viên lúc 08:00 và 20:00.
  - Anh Minh: omega-3 2 viên lúc 12:00.
  - Bé Na: sắt 1 viên thứ 2, 4, 6.
  - Chị: vitamin D 1 viên lúc 07:00.
- Mở tab Kho, chị thấy hộp canxi còn 38 viên, chỉ Mẹ dùng, 2 viên mỗi ngày, hết khoảng 19 ngày nữa. Hộp vitamin D còn đủ hơn 2 tháng.
- Hôm nay Mẹ quên uống liều tối. Sáng hôm sau chị mở màn của Mẹ và đánh dấu "Không uống" cho liều đó, hộp canxi được cộng lại 1 viên.
- Chị tắt "Kho dùng chung": app trở lại như hiện nay. Lịch của người nhà được giữ nguyên, nhưng ngừng trừ kho cho tới khi bật lại.

## Ràng buộc

- Theo [AGENTS.md](../../AGENTS.md): dữ liệu chỉ ở trên máy, trong CSDL mã hóa. Không máy chủ, không SDK mới, không thêm chuẩn, không đổi engine, không quảng cáo.
- **Tắt là mặc định.** Khi tắt, mọi màn giống hệt hiện nay. Đây là tính năng thêm, không đổi luồng của người chỉ dùng cho mình.
- **Người nhà chỉ là tên gọi kèm lịch uống.** Không hỏi tuổi, giới, cân nặng, bệnh hay thuốc của người nhà, nên **không đối chiếu mức khuyến nghị hay giới hạn an toàn cho người nhà**, không cảnh báo cho họ.
  - Lý do pháp lý: chỉ người có dữ liệu mới tự đồng ý cho dữ liệu sức khỏe của mình ([plan](../plan.md) mục 5). Đánh giá lượng nạp cho người khác cần hồ sơ và đồng ý của chính họ, việc đó thuộc nhiều hồ sơ đầy đủ ở giai đoạn 2.
  - Lịch uống của người nhà chỉ dùng để tính kho.
- **Số liệu của chủ máy không đổi:** lần uống của người nhà không tính vào lượng nạp, cảnh báo, lịch sử 30 ngày, báo cáo hay widget của chủ máy.
- Khi bật, màn giải thích ghi rõ: chỉ nhập tên gọi, nên hỏi ý người nhà trước; app không đánh giá lượng uống của người nhà.
- Theo kiến trúc: màn chỉ ghép thành phần của `design_system`; ViewModel không import `material_ui`; test kiểm toán không thêm vi phạm.

## Nguồn

Không có số liệu hay quy tắc dinh dưỡng mới. Ba điểm sau là **quy tắc của app**:
- Tối đa 5 người nhà, ngoài chủ máy.
- Lần uống theo lịch của người nhà tự trừ kho khi tới giờ (xem câu hỏi 1).
- Ngày dự kiến hết tính theo lịch của mọi người.

## Thiết kế kỹ thuật

### Dữ liệu (lược đồ v17)

- **Bảng mới `household_members`:**
  - Cột: `id`, `name` (1–20 ký tự, không trùng giữa người còn dùng), `color` (chỉ số 0–5 của `design_system`), `created_at`, `deleted_at`.
  - Chủ máy không có dòng trong bảng này; mọi chỗ khác ghi chủ máy là `member_id IS NULL`.
- **Thêm cột `member_id INTEGER` (null là chủ máy):**
  - `schedule_sets`: mỗi người nhà có đúng một thời gian biểu riêng, tạo khi thêm người, tên là tên gọi của họ.
  - `schedules`: lấy theo thời gian biểu, ghi thêm để truy vấn nhanh.
  - `dose_entries`.
- **Lần uống của người nhà:**
  - Có `dose_entries`, `dose_occurrences`, `dose_box_deductions` như của chủ máy, nên trừ hộp đúng theo quy tắc hiện có: hộp mở trước, hạn gần trước.
  - **Không ghi `intake_lines`.** Vì vậy mọi truy vấn lượng nạp, cảnh báo, lịch sử của chủ máy tự động không thấy lần uống của người nhà, không phải sửa từng truy vấn.
  - `dose_occurrences` thêm trạng thái `auto` (tự trừ theo lịch), bên cạnh `taken` và `skipped`.
- **Cài đặt:** thêm `settings.household_enabled` (0 hoặc 1, mặc định 0).
- **Di chuyển:**
  - Mọi cột mới nhận null, tức là thuộc chủ máy. Không đổi dữ liệu hiện có.
  - Chạy trong một giao dịch; lỗi thì giữ bản cũ và báo lỗi theo luồng nâng lược đồ hiện có.

### Interface

- **`JournalRepository`:**
  - Người nhà: `householdMembers()`, `addHouseholdMember(name, color)`, `renameHouseholdMember(...)`, `deleteHouseholdMember(id)`.
  - Bật tắt: `setHouseholdEnabled(bool)`.
  - Lần uống của người nhà:
    - `memberDoses(memberId, day)`;
    - `autoDeductDue(now)`: trừ các lần đã tới giờ mà chưa trừ, chạy một lần mỗi khi mở app hoặc quay lại app;
    - `skipMemberDose(...)`: bỏ một lần đã trừ, cộng lại hộp;
    - `undoSkipMemberDose(...)`.
  - Các hàm đọc lịch, lần uống hiện có của chủ máy thêm điều kiện `member_id IS NULL`. Hàm cho kho thì đọc mọi người.
- **`stock_forecast`:** không đổi cách tính. Chỗ gọi truyền lịch của mọi người đang bật thay vì chỉ của chủ máy. Hàm hiện có đã cộng mọi lịch của một sản phẩm.
- **Chi tiết sản phẩm** thêm phần "Ai đang dùng": tên gọi, lượng mỗi ngày.
- **Trừ tự động** chạy trong app ở tiền cảnh, không thêm việc chạy nền:
  - Mở app sau nhiều ngày thì trừ bù mọi lần đã qua.
  - Chỉ trừ bù tính từ lúc bật tính năng và từ ngày bắt đầu của lịch.
  - Không trừ hai lần nhờ khóa `(schedule_id, day)` của `dose_occurrences`.

### Luồng xử lý

1. **Bật** (Tôi → Hồ sơ và lịch sinh hoạt → Kho dùng chung):
   1. Màn giải thích.
   2. Bật công tắc.
   3. Thêm người nhà: tên gọi và màu.
2. **Đặt lịch cho người nhà:** từ màn "Kho dùng chung" chọn một người, mở thời gian biểu của người đó và dùng đúng màn sửa lịch hiện có, chỉ được chọn sản phẩm trong kho. Không có nhắc giờ cho người nhà (xem câu hỏi 2).
3. **Xem tình trạng kho** ở màn "Kho dùng chung":
   - Mỗi người một thẻ: lịch hôm nay, mỗi lần ghi "Đã trừ", "Chưa tới giờ" hoặc "Không uống".
   - Phần sản phẩm: số còn, người dùng, ngày dự kiến hết.
   - Tab Kho hiện như cũ, nhưng ngày dự kiến hết đã tính cả người nhà.
4. **Không uống:** chạm một lần "Đã trừ", chọn "Không uống". Hộp được cộng lại, có Hoàn tác.
5. **Tắt:**
   - Ngừng trừ tự động. Lịch của người nhà ngừng tính vào ngày dự kiến hết.
   - Lịch và lần đã trừ được giữ lại.
   - Bật lại thì chỉ trừ từ lúc bật lại, không trừ bù quãng đã tắt.
6. **Xóa người nhà:**
   - Xác nhận, rồi xóa thời gian biểu, lịch và lần uống của người đó.
   - Không hoàn lại số đã trừ vào hộp, vì thuốc đã uống thật.
7. **Xóa toàn bộ dữ liệu, rút đồng ý, sao lưu:** người nhà nằm trong CSDL nên được xóa, sao lưu và khôi phục cùng mọi dữ liệu khác. Khôi phục bản sao lưu cũ thì lên v17 như nâng cấp.

### Lỗi và biên

- **Hộp hết khi tới lần trừ:** lấy hộp kế tiếp. Không còn hộp thì ghi lần uống không trừ kho, như quy tắc hiện có, và kho báo hết.
- **Sản phẩm bị ẩn hoặc xóa khi người nhà còn lịch:** dùng đúng quy tắc hiện có cho lịch của chủ máy.
- **Đổi múi giờ, đổi giờ máy:** ngày và giờ tới hạn tính như lịch của chủ máy hiện nay.
- **Đủ 5 người nhà:** nút Thêm tắt, kèm dòng giải thích. Tên gọi trùng hoặc rỗng thì báo ngay tại ô nhập.

## Tiêu chí đạt

- [ ] Nâng từ v16 có dữ liệu lên v17: mọi số ở Hôm nay, Kho, Lịch, lịch sử 30 ngày giống hệt trước. Test chạy trên CSDL bộ nhớ và CSDL mã hóa.
- [ ] Tắt (mặc định): không màn nào khác hiện nay. Test các màn chính so với bản trước.
- [ ] Mẹ có lịch canxi 1 viên lúc 08:00 và 20:00 trên hộp 40 viên. Lúc 20:05 mở app thì hộp còn 38 viên; mở lại không trừ thêm.
- [ ] Mở app sau 3 ngày không mở: trừ bù đúng 6 lần. Không trừ quãng trước khi bật hay quãng đã tắt.
- [ ] Lần uống của người nhà không làm đổi lượng nạp, cảnh báo, lịch sử 30 ngày, báo cáo hay widget của chủ máy.
- [ ] Ngày dự kiến hết tính cả lịch của mọi người đang dùng sản phẩm. Ví dụ: chủ máy 1 viên mỗi ngày, Mẹ 1 viên mỗi ngày, hộp 40 viên thì hết sau 20 ngày.
- [ ] "Không uống" cộng lại đúng lượng vào đúng hộp; Hoàn tác trừ lại.
- [ ] Xóa người nhà: số còn trong hộp giữ nguyên, ngày dự kiến hết tính lại. Tối đa 5 người nhà, tên gọi không trùng.
- [ ] Không có thông báo hay báo thức nào cho người nhà. Kiểm toán quyền riêng tư hiện có không thêm ngoại lệ.
- [ ] Sao lưu rồi khôi phục giữ đủ người nhà, lịch và lần trừ.
- [ ] Test kiểm toán kiến trúc không thêm vi phạm. Màn mới qua kiểm trợ năng của `pumpApp`.

## Ngoài phạm vi

- Hồ sơ đầy đủ cho người nhà (tuổi, giới), đối chiếu mức khuyến nghị và cảnh báo cho họ. Thuộc nhiều hồ sơ giai đoạn 2, cùng hồ sơ trẻ em, đặc tả riêng.
- Nhật ký ăn, nước, buổi tập của người nhà.
- Đồng bộ kho giữa nhiều máy hoặc nhiều tài khoản.
- Nhắc giờ cho người nhà (xem câu hỏi 2).
- Lưu ý lịch trái quy tắc (ví dụ uống cách giờ) cho lịch của người nhà.

## Câu hỏi còn mở

1. **Cách trừ kho cho người nhà:** đề xuất tự trừ khi tới giờ. Chị chỉ đánh dấu "Không uống" khi ai đó bỏ liều, vì đánh dấu tay mỗi ngày cho 3–4 người sẽ rất mệt. Phương án khác: chị tự đánh dấu "Đã uống" cho từng người, kho chính xác hơn nhưng tốn công.
2. **Nhắc giờ cho người nhà:** đề xuất không có, vì điện thoại của chị không nên reo theo giờ của người khác. Nếu cần, có thể thêm tùy chọn "nhắc tôi nhắc Mẹ", chữ trên màn hình khóa vẫn chung chung.
3. **Số người nhà tối đa:** đề xuất 5, ngoài chủ máy.
4. **Thời điểm:** tính năng tắt mặc định và chỉ thêm vài cột vào lược đồ, rủi ro thấp. Đề xuất làm luôn trong MVP, đúng như plan ghi "một hộp nhiều người" ở giai đoạn 1.
5. **Plan:** sửa dòng "Gia đình" thành:
   - "Kho dùng chung trong nhà (1, tùy chọn)";
   - "Nhiều hồ sơ đầy đủ trên một máy (2, cùng hồ sơ trẻ em)";
   - bỏ "kho chung nhiều tài khoản".

   Anh/chị đồng ý bỏ phần nhiều tài khoản?
