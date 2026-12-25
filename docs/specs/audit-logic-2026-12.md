# Đặc tả: Dòng chất trùng trong nhãn DSLD, giới hạn kích thước bản sao lưu (rà soát logic 03/12/2026: mục 3, 4)

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/audit-logic-2026-12.md](../design/audit-logic-2026-12.md)

## Mục tiêu

Sửa hai lỗi trong [báo cáo rà soát logic và chất lượng mã 03/12/2026](../audit-logic-quality-2026-12-03.md). Cả hai cần thêm chữ mới trên giao diện, nên tách khỏi các mục chỉ sửa mã (mục 1, 2, 5–10).

| Mục | Lỗi | Việc |
|---|---|---|
| 3 | Nhãn DSLD có hai dòng cùng chất, cùng dạng trong cùng một nhóm (vd. sản phẩm 2955: canxi 400 mg và 1.200 mg; vitamin D 133 IU và 400 IU). "Xác nhận tất cả" chọn cả hai, một khẩu phần bị ghi thành tổng hai dòng. | Đánh dấu các dòng này "cần kiểm"; "Xác nhận tất cả" bỏ qua chúng. Người dùng đối chiếu nhãn rồi xóa dòng sai, hoặc sửa và xác nhận từng dòng. |
| 4 | App tạo được bản sao lưu mà chính app không khôi phục được: bộ chọn tệp chỉ đọc tới 50 MiB, bộ giải mã từ chối SQLite quá 512 MiB sau giải nén; lúc tạo không kiểm cả hai. | Kiểm cả hai giới hạn lúc tạo, trước khi mở chỗ lưu hay tải lên Drive. Vượt thì không tạo và báo ngay. |

## Người dùng và tình huống

- **Mục 3:** người dùng quét mã vạch, app điền thành phần từ DSLD, người dùng bấm "Xác nhận tất cả" mà không đọc từng dòng. Canxi bị ghi 1.600 mg mỗi khẩu phần thay vì 400 hoặc 1.200 mg. Cảnh báo giới hạn an toàn có thể sai.
- **Mục 4:** người dùng ghi nhật ký rất nhiều năm. Bản sao lưu báo thành công, nhưng khi đổi máy thì không khôi phục được. Đây là lúc không còn cách sửa. Với nhật ký giả lập 2 năm, tệp sao lưu là 4,46 MB, nên trường hợp này hiếm, nhưng hậu quả là mất dữ liệu.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không có số hay quy tắc dinh dưỡng mới.
- **Mục 3:**
  - Không tự chọn lượng nào đúng: dữ liệu DSLD không đủ để biết.
  - Không gộp dòng khác dạng chất. Ví dụ vitamin A dạng retinol và beta-caroten là hai dòng hợp lệ, vẫn cộng như hiện nay.
  - Giữ cách xử lý nhiều nhóm đối tượng hiện có (`groupsDiffer`).
- **Mục 4:**
  - Giới hạn giữ nguyên: 50 MiB cho tệp `.wwbackup`, 512 MiB cho SQLite sau giải nén.
  - Một hằng số dùng chung cho lúc tạo và lúc khôi phục, để hai bên không lệch nhau.
  - Không đổi định dạng tệp sao lưu.

## Nguồn

Không có nguồn mới. 50 MiB và 512 MiB là giới hạn kỹ thuật của app (bộ nhớ khi đọc tệp), không phải chuẩn.

## Thiết kế kỹ thuật

### Mục 3: dòng chất trùng

- `DsldIngredientMapper` giữ nguyên danh sách dòng.
- `ConfirmIngredientsViewModel.reviewReason` thêm lý do `duplicateNutrient`.
  - Lý do này áp dụng khi danh sách hiện tại có từ hai dòng trở lên cùng `nutrientId` và cùng `form` (khác lượng hay cùng lượng đều tính), và dòng chưa được người dùng xác nhận riêng.
  - Thêm 24/12/2026 (kiểm toán dinh dưỡng D02): một dòng rõ dạng và một dòng chưa rõ dạng của cùng chất cũng tính là trùng. Vd. "Folate 667 mcg DFE" và "L-Methylfolate 400 mcg" là một lượng ghi hai lần. Hai dòng đã rõ hai dạng khác nhau vẫn hợp lệ.
  - Thêm 25/12/2026 (kiểm toán dinh dưỡng D04): beta-caroten ghi theo vitamin A (IU, µg RAE) và beta-caroten ghi theo khối lượng (mg, µg) cũng tính là trùng. Vd. "25.000 IU" và "15 mg" ở DSLD 217249 là một lượng ghi hai lần.
  - Dòng đã qua bảng Sửa và bấm "Xác nhận dòng này" thì có cờ `duplicateReviewed`, không còn lý do này.
  - Lý do được tính lại mỗi lần danh sách đổi. Xóa một dòng thì dòng còn lại hết lý do.
- Áp dụng cho mọi nguồn dòng chất (DSLD, đọc nhãn, nhập tay), vì nhập trùng cũng gây cộng nhầm.
- "Xác nhận tất cả" giữ quy tắc hiện có: không chọn dòng có lý do cần kiểm.
- Cách cộng lượng khi ghi (`IntakeLine`) giữ nguyên. Sau khi người dùng xác nhận cả hai dòng, app cộng như hiện nay.

### Mục 4: giới hạn kích thước bản sao lưu

- `journal_db` có hai hằng số `BackupCodec.maxBackupFileBytes` (50 MiB) và `BackupCodec.defaultMaxPlainBytes` (512 MiB, đã có).
- `BackupCodec.encryptSnapshot` ném `BackupTooLargeException` khi bản SQLite chưa nén vượt `maxPlainBytes`, hoặc khi tệp đã mã hóa vượt `maxBackupFileBytes`.
- `DbOpener.exportBackup` để lỗi này đi ra ngoài.
- `JournalBackupRepository.createFileBackup` và lệnh sao lưu Drive trả kết quả `tooLarge`: không mở chỗ lưu, không tải lên, không ghi mốc sao lưu.
- Kotlin `FileAccessHost.MAX_PICK_BYTES` lấy cùng số qua tham số của `pickFile(maxBytes)` trong Pigeon, để hai bên không lệch.
- Khôi phục từ Drive dùng cùng giới hạn.

## Tiêu chí đạt

- [ ] **Mục 3:**
  - Có fixture cùng cấu trúc sản phẩm 2955: một nhóm, hai dòng canxi 400 và 1.200 mg, hai dòng vitamin D 133 và 400 IU.
  - Sau khi bấm "Xác nhận tất cả", 4 dòng này chưa được chọn và hiện lý do mới. Các dòng khác được chọn.
  - Xóa dòng canxi 1.200 mg thì dòng 400 mg hết lý do và chọn được. Lưu rồi ghi 1 khẩu phần: lượng lưu là 400 mg, lượng xét giới hạn là 400 mg.
  - Sửa và xác nhận từng dòng thì lưu được cả hai. Lượng ghi là tổng, như hiện nay.
  - Vitamin A dạng retinol cùng beta-caroten không bị đánh dấu.
  - Một dòng rõ dạng và một dòng chưa rõ dạng của cùng chất: cả hai bị đánh dấu.
- [ ] **Mục 4:**
  - Test codec ở đúng ngưỡng và vượt 1 byte, cho cả hai giới hạn (dùng tham số nhỏ trong test).
  - Vượt giới hạn: không mở chỗ lưu, không tải lên Drive, không ghi mốc sao lưu, hiện thông báo mới.
  - Bản ở đúng ngưỡng: khôi phục được bằng đúng mật khẩu.
  - Kotlin và Dart dùng cùng một số giới hạn.

## Ngoài phạm vi

- Tự chọn lượng đúng cho dòng trùng, hay sửa dữ liệu DSLD gốc.
- Sao lưu nhiều tệp, hay nâng giới hạn 50 MiB (cần đọc tệp theo luồng khi giải mã, việc lớn hơn).
- Các mục 1, 2, 5–10 của báo cáo: sửa mã, không đổi giao diện, làm trong PR riêng.
