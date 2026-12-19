# Đặc tả: Kho chung giữa nhiều máy, nhiều tài khoản

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/kho-chung.md](../design/kho-chung.md) (làm sau khi đặc tả được duyệt)
Thứ tự: [plan](../plan.md) mục 2, dòng "Gia đình", giai đoạn 3. Chủ dự án yêu cầu làm ngày 20/12/2026. Làm sau [nhiều hồ sơ, một hộp nhiều người](nhieu-ho-so.md), vì dùng lại cách trừ hộp và cách tính ngày hết theo nhiều người.

## Mục tiêu

Hai người, mỗi người một điện thoại, dùng chung một tủ thuốc bổ. Ví dụ: vợ và chồng, hoặc con lo thuốc cho bố mẹ ở cùng nhà. Hộp nào được đưa vào kho chung thì hai máy thấy cùng số còn lại và cùng hạn dùng. Ai uống thì máy người đó trừ hộp, và máy kia cũng thấy hộp giảm. Lịch uống, nhật ký và hồ sơ sức khỏe của mỗi người vẫn chỉ ở máy người đó.

## Người dùng và tình huống

- Vợ mua 2 hộp omega-3 và nhập vào kho chung. Tối về, chồng mở app và thấy 2 hộp đó trong Kho.
- Sáng chồng uống 1 viên. Khi hai máy đồng bộ, máy vợ thấy hộp còn 59 viên. Ngày dự kiến hết tính theo tốc độ dùng của cả hai.
- Vợ sửa hạn dùng một hộp. Máy chồng nhận hạn mới ở lần đồng bộ sau.
- Con trai dọn ra ở riêng. Bố rời kho chung: máy bố giữ bản sao các hộp tại thời điểm rời và không nhận thay đổi nữa.

## Ràng buộc

- **Không có máy chủ, không iCloud** ([AGENTS.md](../../AGENTS.md)). Đám mây duy nhất được phép là Google Drive, hiện chỉ dùng cho sao lưu (`drive.appdata`), bật tùy chọn và mã hóa bằng khóa chỉ người dùng giữ.
- **Chỉ chia sẻ kho, không chia sẻ dữ liệu sức khỏe:**
  - Gửi đi: sản phẩm, thành phần, dạng chất, hộp, số còn lại, hạn dùng, và lượng trừ hộp.
  - Không gửi: tên người uống, giờ uống, lịch, nhật ký, hồ sơ.
  - Lượng trừ hộp vẫn cho người kia suy ra phần nào thói quen uống. Vì vậy cần một màn đồng ý riêng cho việc chia sẻ kho, nói rõ điều này.
- **Mã hóa đầu cuối:** dữ liệu rời máy luôn được mã hóa bằng khóa nhóm. Khóa nhóm chỉ trao trực tiếp giữa hai máy qua mã QR, không qua bên thứ ba.
- **Không cần tài khoản WholeWell.** Cũng không bắt đăng nhập Google, trừ khi chọn phương án B ở dưới.
- Không đổi số liệu hay cách tính của engine. Kho chung chỉ thay đổi nơi lấy số còn lại của hộp.
- **Bảo mật** (rà theo OWASP Mobile Top 10 trước khi gộp):
  - Không mở cổng mạng khi không đồng bộ.
  - Không nhận dữ liệu từ máy chưa ghép đôi.
  - Mọi gói tin có xác thực.

## Nguồn

Không có số liệu hay quy tắc dinh dưỡng mới. Ba điểm sau là **quy tắc của app**:
- Tối đa 4 máy trong một kho chung.
- Dữ liệu sửa cùng lúc ở hai máy thì lấy bản sửa sau cùng.
- Số còn lại là tổng mọi lần thêm và trừ.

Phần kỹ thuật tham khảo tài liệu chính thức: [Android NSD](https://developer.android.com/develop/connectivity/wifi/use-nsd), [Google Drive API, quyền `drive.file`](https://developers.google.com/workspace/drive/api/guides/api-specific-auth).

## Thiết kế kỹ thuật

### Chọn đường đồng bộ

| | A. Cùng Wi-Fi (đề xuất) | B. Thư mục Google Drive dùng chung | C. Gửi tệp tay |
|---|---|---|---|
| Cách chạy | Hai máy cùng mạng Wi-Fi, cùng mở app thì tự tìm nhau và trao thay đổi | Mỗi máy ghi thay đổi đã mã hóa lên một thư mục Drive chia sẻ giữa hai tài khoản và đọc của máy kia | Xuất tệp thay đổi đã mã hóa, gửi qua Zalo hay email, máy kia mở tệp để nhập |
| Dữ liệu rời máy | Không, chỉ qua mạng nội bộ | Bản mã hóa nằm trên Google | Bản mã hóa qua ứng dụng nhắn tin |
| Cần đăng nhập Google | Không | Cả hai người | Không |
| Đồng bộ khi ở xa | Không | Có | Có, nhưng phải làm tay |
| Rủi ro | Phải mở app cùng lúc. Android mới có thể đòi quyền mạng cục bộ. | Cần thêm quyền `drive.file`. Chưa chắc máy kia đọc được tệp do app trên tài khoản khác tạo mà không cần Google Picker, nên phải thử nghiệm trước khi chọn. Phải sửa bài khai trên Play. | Dễ quên. Nhập nhầm tệp cũ thì vô hại nhờ cách gộp, nhưng làm số chậm cập nhật. |

**Đề xuất A:** đúng tinh thần "dữ liệu ở máy", không thêm quyền Google, không đổi bài khai Drive. Phần ghi nhận thay đổi và gộp dưới đây không phụ thuộc đường đồng bộ, nên sau này có thể thêm B hoặc C mà không viết lại.

### Dữ liệu

- **Nhóm kho chung:** bảng `share_groups`, mỗi dòng gồm:
  - `id`, `group_uid` (16 byte ngẫu nhiên), `group_key` (32 byte), `name`, `joined_at`, `left_at`;
  - `group_key` cất trong CSDL mã hóa, đồng thời bọc bằng khóa trong kho khóa của hệ điều hành như khóa CSDL.
- **Thiết bị:** mỗi máy có `device_uid` ngẫu nhiên. Bảng `share_devices` lưu các máy trong nhóm (`device_uid`, tên máy do người dùng đặt, lần thấy cuối).
- **Mã toàn cục:**
  - Thêm `uid TEXT UNIQUE` vào `products`, `ingredients`, `boxes`. Mã số nguyên cục bộ giữ nguyên cho mọi bảng khác.
  - Thêm `share_group_id` (null nghĩa là riêng máy) vào `products`. Đưa một sản phẩm vào kho chung thì mọi hộp của nó vào theo.
- **Nhật ký thay đổi** `share_ops`, chỉ thêm, không sửa:
  - Cột: `op_uid`, `group_id`, `device_uid`, `hlc` (đồng hồ lai, để sắp thứ tự giữa các máy), `kind`, `payload` (JSON).
  - Các loại thay đổi:

    | Loại | Nội dung |
    |---|---|
    | `product_put` | Sản phẩm và thành phần, ghi đè theo `hlc` |
    | `product_archive` | Ẩn sản phẩm |
    | `box_add` | Thêm hộp, số ban đầu, hạn dùng |
    | `box_delta` | Mã hộp, lượng cộng hoặc trừ |
    | `box_expiry` | Mã hộp, hạn dùng mới |
    | `box_finish` | Hộp đã dùng hết |
    | `usage_rate` | Mã sản phẩm, đơn vị mỗi ngày theo lịch của máy này, không kèm giờ hay tên người |

- **Gộp:**
  - Số còn lại của hộp bằng số ban đầu cộng tổng mọi `box_delta`. Thứ tự đến không làm đổi kết quả, nên hai máy cùng trừ lúc mất kết nối vẫn khớp khi gặp lại.
  - Trường sửa đè (tên, thành phần, hạn dùng): bản có `hlc` lớn hơn thắng; bằng nhau thì so `device_uid`.
  - Ngày dự kiến hết lấy tổng `usage_rate` mới nhất của mỗi máy, cộng lịch của các hồ sơ trên máy mình.
- **Liên kết với nhật ký cục bộ:**
  - Lần uống cục bộ vẫn ghi `dose_box_deductions` như hiện nay, kèm sinh một `box_delta` âm.
  - Xóa lần uống thì sinh `box_delta` dương bù lại.
  - Sửa số còn lại bằng tay thì sinh một `box_delta` bằng chênh lệch.
- **Lược đồ:** thêm sau v17 của nhiều hồ sơ. Dữ liệu cũ không đổi cho tới khi người dùng đưa sản phẩm vào kho chung.

### Đồng bộ theo phương án A

1. **Ghép đôi**, một lần, hai máy ở cạnh nhau:
   1. Máy tạo nhóm hiện mã QR chứa `group_uid`, `group_key` và một mã dùng một lần.
   2. Máy kia quét bằng camera, dùng lại `BarcodeService` đang có.
   3. Hai máy xác nhận cùng một chuỗi 6 số trên màn để chống quét nhầm.
2. **Tìm nhau:**
   - Khi app ở tiền cảnh và có nhóm, app quảng bá dịch vụ `_wholewell._tcp` trên mạng nội bộ qua NSD. Tên dịch vụ là chuỗi băm của `group_uid`, không lộ tên người hay tên app.
   - App đóng hoặc vào nền thì ngừng quảng bá và đóng cổng.
3. **Trao đổi:**
   - Kết nối TCP, bắt tay bằng khóa nhóm, sau đó mọi gói mã hóa ChaCha20-Poly1305 (thư viện mã hóa sao lưu đang dùng).
   - Mỗi máy gửi bản tóm tắt "đã có tới `hlc` nào của từng máy". Máy kia gửi phần còn thiếu.
   - Gộp trong một giao dịch rồi báo thay đổi qua `JournalChange` như các lần ghi khác, nên Kho và Hôm nay tự làm mới.
4. **Kênh nền tảng:** thêm vào `platform_bridge` (Pigeon) gồm quảng bá, tìm dịch vụ NSD và mở socket. Phía Dart có service mới `ShareSyncService`, có bản giả `FakeShareSyncService` cho test.

### Rời nhóm, xóa

- **Rời nhóm:** máy giữ bản sao các hộp ở trạng thái mới nhất, chuyển chúng thành sản phẩm riêng, xóa `group_key`, ngừng quảng bá.
- **Xóa toàn bộ dữ liệu hoặc rút đồng ý chia sẻ:** rời nhóm và xóa `share_ops`.
  - Máy kia không xóa được dữ liệu đã nhận, và đặc tả không hứa điều đó. Màn đồng ý phải ghi rõ: "người cùng kho vẫn giữ bản kho đã nhận".
- **Mất máy:** các máy còn lại xóa máy đó khỏi nhóm và tạo khóa nhóm mới. Ghép lại các máy còn lại bằng mã QR mới.

### Lỗi và biên

- Hai máy cùng trừ hộp lúc không gặp nhau, tổng trừ vượt số còn lại: số còn lại hiện 0 và kho báo "số đã trừ nhiều hơn số trong hộp, kiểm lại". Không để số âm trên màn.
- Gói tin sai khóa, hỏng hoặc gửi lại: bỏ qua, không làm đổi dữ liệu. Mỗi `op_uid` chỉ gộp một lần.
- Hai máy chạy hai bản app khác lược đồ: máy cũ hơn báo "cập nhật app để đồng bộ kho" và không gộp loại thay đổi nó không biết.
- Mất Wi-Fi giữa chừng: thay đổi chưa trao giữ nguyên, lần sau gửi lại.
- Đồng hồ máy sai: đồng hồ lai vẫn giữ thứ tự nhân quả. Sửa đè có thể chọn nhầm bản trong trường hợp hiếm này, chấp nhận được.

## Tiêu chí đạt

- [ ] Gộp không phụ thuộc thứ tự: test tạo ngẫu nhiên các chuỗi thay đổi ở 3 máy, gộp theo mọi thứ tự, kết quả kho luôn giống nhau.
- [ ] Hai máy cùng trừ 1 viên lúc mất kết nối: sau khi gặp lại, cả hai máy thấy hộp giảm 2 viên.
- [ ] Xóa lần uống ở máy A: sau khi đồng bộ, máy B thấy hộp được cộng lại đúng lượng đó.
- [ ] Gói đồng bộ không chứa tên người, giờ uống, lịch hay nhật ký. Kiểm toán quyền riêng tư soát nội dung gói.
- [ ] Không nhận gói từ máy chưa ghép, sai khóa hoặc gửi lại. Có test với gói giả mạo.
- [ ] Không mở cổng mạng khi app ở nền hoặc chưa có nhóm.
- [ ] Ghép đôi bằng mã QR và chuỗi 6 số. Rời nhóm thì giữ bản sao hộp và xóa khóa nhóm.
- [ ] Ngày dự kiến hết tính cả tốc độ dùng của máy kia.
- [ ] Thử thật trên S24 và một máy ảo cùng mạng, dùng dữ liệu giả.
- [ ] Màn đồng ý chia sẻ kho và [chính sách quyền riêng tư](../privacy-policy.md) nói rõ: gửi gì, không gửi gì, người kia giữ bản đã nhận.

## Chia đợt

1. Mã toàn cục, nhật ký thay đổi, cách gộp, test gộp. Chưa có mạng.
2. Ghép đôi bằng mã QR, đồng bộ cùng Wi-Fi, màn Kho chung.
3. Rời nhóm, mất máy, chính sách quyền riêng tư, thử trên máy thật.

## Ngoài phạm vi

- Chia sẻ lịch, nhật ký hoặc hồ sơ giữa các máy.
- Đồng bộ khi ở xa: phương án B hoặc C, làm sau nếu cần, dùng chung cách gộp.
- Đồng bộ nền khi app đóng, vì cần dịch vụ chạy nền thường trực và Android hạn chế việc này.
- Phân quyền trong nhóm (người chỉ xem, người được sửa).
- iOS, desktop.

## Câu hỏi còn mở

1. **Thời điểm:** theo plan, kho chung thuộc giai đoạn 3, sau cổng 3. Đề xuất: duyệt đặc tả sau khi duyệt nhiều hồ sơ, code sau khi nhiều hồ sơ đã gộp. Anh/chị đồng ý thứ tự này?
2. **Đường đồng bộ:** đề xuất A, cùng Wi-Fi và phải mở app cùng lúc. Nếu anh/chị cần đồng bộ khi ở xa thì chọn B: tôi sẽ thử nghiệm quyền `drive.file` trước và báo kết quả, rồi mới cập nhật đặc tả. Chọn C là làm tay và dễ quên.
3. **Chia sẻ tốc độ dùng** (`usage_rate`): gửi cho máy kia lượng mỗi ngày của từng sản phẩm, không kèm giờ hay tên, để ngày dự kiến hết đúng cho cả nhà. Nếu không gửi, mỗi máy chỉ ước ngày hết theo lịch của mình. Đề xuất gửi, và màn đồng ý chia sẻ kho nói rõ điều này.
4. **Sản phẩm vào kho chung:** đề xuất người dùng chọn từng sản phẩm để đưa vào kho chung, sản phẩm khác vẫn riêng. Phương án khác: cả kho của máy thành kho chung.
