# Rà lại code và trải nghiệm các luồng WholeWell

Ngày 18/12/2026. Mốc rà là `e645d11` trên nhánh `fix/audit-ux-thao-tac-1812`, gồm PR #302 và các sửa đổi sau đó ở `f003d26`. Các ca dưới đây dùng dữ liệu giả. P1 là lỗi có thể bỏ sót cảnh báo trước quyết định của người dùng. P2 là lỗi làm sai dữ liệu, báo cáo hoặc cản một thao tác. P3 là phản hồi dễ gây hiểu nhầm và người dùng còn đường thao tác khác.

## Các phát hiện còn mở

### 1. P1 · Đặt lịch uống có thể lưu mà thiếu cảnh báo vượt giới hạn

**Đổi thời gian biểu.** Cho A đang chạy. Trong B đang tắt có một lịch 2 khẩu phần, mỗi khẩu phần chứa 15 mg kẽm. Từ Chi tiết sản phẩm, đặt thêm 1 khẩu phần cho B. Màn xem trước lấy lịch đang chạy của A. Khi lưu, repository bật lại các lịch của B rồi mới thêm lịch mới. Với hồ sơ thử, tổng của B là 45 mg so với giới hạn 40 mg trong gói dữ liệu, nhưng trước khi lưu danh sách cảnh báo rỗng. Ca này liên quan đến **lịch dự kiến**. [Cách dựng bản xem trước](../app/lib/ui/schedule/view_models/edit_schedule_view_model.dart#L301) · [Giao dịch bật bộ lịch khi lưu](../app/lib/data/repositories/schedule_repository.dart#L270)

**Dữ liệu còn đang đọc.** Nút Lưu cho phép bấm khi ngày và thứ hợp lệ, miễn lần đọc đầu chưa báo lỗi. Trong lúc chờ danh mục thành phần, danh mục mặc định rỗng. Việc bấm Lưu ở thời điểm đó cũng có thể bỏ qua bảng cảnh báo. [Điều kiện bật nút](../app/lib/ui/schedule/widgets/edit_schedule_screen.dart#L219) · [Kiểm tra trước khi ghi](../app/lib/ui/schedule/widgets/edit_schedule_screen.dart#L104)

**Nghiệm thu khi sửa.** Tính trên các lịch thực sự sẽ chạy sau giao dịch, gồm những lịch của B được bật lại. Chờ đủ hồ sơ, thành phần và lịch trước khi cho xác nhận. Thử cả chiều thêm vào B vượt giới hạn lẫn chiều chuyển khỏi A sang một bộ không vượt. Giữ quyền “Vẫn lưu” sau khi người dùng đã thấy cảnh báo. [Đặc tả nhắc giờ](specs/schedule-reminders.md#L59)

### 2. P2 · Xem lại lịch uống báo hoàn thành 100% khi còn một lần chưa đánh dấu

Đặt hai lịch độc lập cho cùng sản phẩm, cùng 08:00 trong cùng ngày, rồi chỉ đánh dấu một lịch. Màn Đặt lịch có báo việc lưu sẽ tạo hai lần uống. Màn Xem lại lại gộp chúng theo sản phẩm và giờ, rồi lấy trạng thái “đã uống” nếu có bất kỳ lần nào đã đánh dấu. Với một ngày thử, kết quả là **1/1, 100%, còn 0**. Lần thứ hai vẫn tồn tại trong danh sách Chưa đánh dấu, nhưng người dùng không thể mở lần đó qua ô ngày đã hiện hoàn thành. [Lời báo lúc tạo lịch](design/flow-ux-2026-12-17.md#L32) · [Nhóm lịch và đếm](../app/lib/domain/use_cases/dose_adherence_use_case.dart#L95) · [Thao tác của ô ngày](../app/lib/ui/schedule/widgets/dose_adherence_screen.dart#L177)

**Nghiệm thu khi sửa.** Ca trên hiện 1/2 và còn một lần để đánh dấu. Sửa giờ hoặc lượng của một lịch tạo các phiên bản nối tiếp vẫn chỉ tính một lần vào mỗi ngày có hiệu lực.

### 3. P2 · Mật khẩu gồm toàn dấu cách tạo được sao lưu nhưng bị chặn khi khôi phục

Chọn “Tự đặt mật khẩu”, nhập tám dấu cách vào cả hai ô. Màn tạo chấp nhận và chuyển nguyên chuỗi cho repository. Chọn lại tệp và nhập đúng chuỗi ấy, màn khôi phục báo “Nhập mã khôi phục hoặc mật khẩu.” trước khi đọc bản sao. Khôi phục từ Drive dùng cùng điều kiện. Mật khẩu có ký tự và có khoảng trắng ở hai đầu là trường hợp riêng đã được sửa trước đó. [Kiểm tra lúc tạo](../app/lib/ui/backup/widgets/backup_secret_dialog.dart#L99) · [Khôi phục tệp](../app/lib/ui/backup/widgets/restore_backup_screen.dart#L144) · [Khôi phục Drive](../app/lib/ui/backup/widgets/restore_drive_backup_screen.dart#L110) · [Quy tắc của bộ sao lưu](../packages/journal_db/lib/src/backup_codec.dart#L111)

**Nghiệm thu khi sửa.** Chặn mật khẩu mới chỉ có khoảng trắng và báo ngay ở ô nhập. Khi khôi phục bản đã tạo, chuyển nguyên văn mọi chuỗi có ít nhất một ký tự cho bộ giải mã.

### 4. P2 · Đổi đơn vị khi thêm sản phẩm từ thư viện giữ nguyên số viên thành số gam

Với nhãn giả ghi 2 viên mỗi khẩu phần, hộp 60 viên, biểu mẫu điền đúng 2 và 60. Đổi “Đơn vị đếm” sang g. Cả hai ô vẫn lần lượt là 2 và 60, biểu mẫu chấp nhận lưu. Kho nhận 60 g và sản phẩm nhận 2 g/khẩu phần dù nhãn chỉ cung cấp số viên. Lỗi nằm ở bước người dùng sửa gợi ý sau khi chọn sản phẩm. [Lấy số lượng từ nhãn](../app/lib/domain/dsld_ingredient_mapper.dart#L182) · [Đổi đơn vị trên biểu mẫu](../app/lib/ui/supplements/widgets/product_info_screen.dart#L204) · [Ghi hộp đầu](../app/lib/ui/supplements/view_models/product_info_view_model.dart#L170)

**Nghiệm thu khi sửa.** Khi chuyển giữa viên và đơn vị đo, bỏ các giá trị app tự điền theo đơn vị cũ hoặc yêu cầu nhập lại rõ ràng. Thử cả trường hợp giữ nguyên đơn vị, vẫn nhận đúng hộp 60 viên.

### 5. P2 · Mở biểu mẫu rồi lưu có thể tự đổi khẩu phần và tồn kho

Sản phẩm có 12,34 ml/khẩu phần. Chỉ mở **Sửa sản phẩm → Lưu**, repository đã nhận 12,3. Khi hai giá trị khác nhau, CSDL còn quy đổi số khẩu phần của lịch và lần uống đã lưu. Ở **Sửa hộp**, hộp còn 120,5 cũng được điền thành 121, nên chỉ sửa hạn dùng rồi lưu cũng đổi tồn kho. Cả hai biểu mẫu gọi hàm làm tròn dành cho số hiển thị. [Điền khẩu phần](../app/lib/ui/supplements/widgets/product_info_screen.dart#L52) · [Điền tồn kho](../app/lib/ui/supplements/widgets/product_boxes_screen.dart#L151) · [Hàm định dạng](../app/lib/domain/number_format.dart#L5) · [Quy đổi dữ liệu](../packages/journal_db/lib/src/drift_repository.dart#L1239)

**Nghiệm thu khi sửa.** Sửa tên hoặc hạn dùng giữ đúng số gốc, kể cả phần lẻ. Thử mở và lưu hai lần liên tiếp, kiểm cả số khẩu phần của lịch đã tạo.

### 6. P2 · Bản CSV dùng chung đơn vị cho tổng folate và phần dùng để xét giới hạn

Trong một dòng CSV thử, tổng folate là 680 µg DFE, phần tính giới hạn là 400 µg axit folic, giới hạn là 1.000 µg axit folic. Tệp chỉ có một cột đơn vị ghi `ug_DFE` cho cả dòng. Người đọc có thể gán đơn vị của tổng cho hai số cuối. Màn Chi tiết chất đã tách đúng đơn vị và dạng của giới hạn, có thể dùng lại cách trình bày đó khi xuất. [Dòng CSV theo ngày](../app/lib/domain/report_builder.dart#L208) · [Khóa riêng trong gói](../tools/build_pack.py#L232) · [Chi tiết chất](../app/lib/ui/nutrient/widgets/nutrient_detail_screen.dart#L130)

**Nghiệm thu khi sửa.** Đọc riêng tệp CSV vẫn xác định được đơn vị và dạng áp dụng cho từng cột. Kiểm cả folate/axit folic, vitamin A/retinol và một chất dùng cùng đơn vị cho cả hai số.

### 7. P2 · Thẻ uống quá giờ dùng lại nhóm cũ sau khi người dùng chọn giờ

Hai sản phẩm cùng 11:00 đã quá giờ. Mở “Đánh dấu cả 2”. Trong khi bảng chọn giờ đang mở, một lần được ghi ở nơi khác, chẳng hạn từ thông báo. Khi nhấn OK, thẻ vẫn gửi cả hai lịch ban đầu. Giao dịch gặp lần đã uống và quay lui. Lần còn lại chưa được ghi, người dùng nhận lỗi lưu chung. [Thẻ gửi nhóm sau khi chọn giờ](../app/lib/ui/today/widgets/next_dose_card.dart#L112) · [Điều kiện chỉ kiểm ngày và giờ](../app/lib/ui/today/view_models/today_view_model.dart#L659) · [Xử lý giao dịch trùng](../app/lib/data/repositories/supplement_dose_repository.dart#L192)

**Nghiệm thu khi sửa.** Kiểm lại các lần còn chờ ngay lúc xác nhận. Nếu nhóm đã đổi, hiện số lần còn lại để người dùng xác nhận. Lần đã ghi giữ một bản, tồn kho chỉ trừ một lần.

### 8. P2 · Lịch tập mất nút thêm khi chỉ còn buổi cũ chưa đánh dấu

Tạo một lịch chỉ áp dụng hôm qua, để buổi đó chưa đánh dấu, rồi mở **Lịch tập** hôm nay. Màn hiện buổi cũ nên không hiện nút của trạng thái trống. Nút thêm ở góc cũng bị ẩn vì danh sách lịch còn hiệu lực rỗng. Người dùng muốn lập lịch tiếp phải xử lý buổi cũ hoặc tìm lối vào khác. [Hai điều kiện hiển thị nút](../app/lib/ui/workout_plan/widgets/workout_plans_screen.dart#L160)

**Nghiệm thu khi sửa.** Có thể thêm lịch ngay từ trạng thái này. Sau khi lưu, buổi hôm qua vẫn ở danh sách chưa đánh dấu.

### 9. P2 · Lịch nước báo 0 ml trước khi đọc được lượng đã uống

Lịch, cài đặt và các lần ghi nước được đọc độc lập. Khi hai phần đầu xong, màn đã dựng dòng “Đã uống hôm nay”. Giữ truy vấn nước ở trạng thái đang đọc với bản ghi 300 ml, tổng trả về 0. Khi truy vấn hoàn tất, tổng mới thành 300. Nếu lần đọc nước đầu tiên lỗi, màn cũng không đưa truy vấn đó vào nút Thử lại. Nếu phần cài đặt lỗi, điều kiện tải có thể giữ màn ở vòng chờ. [Trạng thái tải và thử lại](../app/lib/ui/water/view_models/water_schedule_view_model.dart#L106) · [Tính tổng](../app/lib/ui/water/view_models/water_schedule_view_model.dart#L148) · [Nơi hiện số](../app/lib/ui/water/widgets/water_schedule_screen.dart#L400)

**Nghiệm thu khi sửa.** Chỉ hiện 0 sau khi đọc thành công và tổng bằng 0. Cho phép thử lại đúng phần lỗi, giữ lại thời gian biểu nếu phần này đã tải.

### 10. P3 · Lỗi tìm thư viện có cùng phản hồi với tìm thành công nhưng không khớp

Khi truy vấn tên hoặc mã vạch của thư viện nhãn ném lỗi, màn ghi “Không thấy kết quả phù hợp.” và mời chụp nhãn. Bên Ghi món, một nguồn đọc lỗi cũng được đổi thành danh sách rỗng. Nếu các nguồn còn lại không có kết quả, người dùng có thể phải nhập lại món vốn có sẵn. Trạng thái thư viện hỏng lúc cài đặt đã có thông báo riêng. [Tìm nhãn](../app/lib/ui/supplements/view_models/dsld_search_view_model.dart#L65) · [Thông báo tìm nhãn](../app/lib/ui/supplements/widgets/dsld_search_results.dart#L32) · [Tìm món](../app/lib/ui/food/view_models/add_food_view_model.dart#L419)

**Nghiệm thu khi sửa.** Giữ nguyên câu tìm, cho thử lại nguồn đọc lỗi và vẫn hiển thị các nguồn trả kết quả thành công. Chỉ báo không tìm thấy khi các nguồn liên quan đã trả lời.

## Trải nghiệm ở lần mở đầu

Trên máy ảo Android 11, hồ sơ mới vừa tới Hôm nay đã thấy “Đủ 0/12 · 11 dưới mức” ở nhóm vitamin, trước món ăn hoặc lần uống đầu tiên. Đây là góp ý về câu chữ. Có thể dùng “Chưa ghi món hoặc lần uống bổ sung” ngay tại nhóm khi ngày đang xem chưa có dữ liệu nạp. Sau lần ghi đầu mới chuyển sang số so sánh. [Tóm tắt nhóm](../app/lib/ui/today/widgets/nutrient_group_list.dart#L305)

## Phạm vi kiểm tra

| Luồng | Đường đi và bằng chứng |
|---|---|
| Bắt đầu, hồ sơ, Hôm nay | Trên máy ảo Android 11 bản dev ở mốc `542c430` đã đi từ đồng ý, nhập hồ sơ đến Hôm nay, ghi 50 ml nước, tìm “pho”, chọn Phở gà và lưu. Trên mốc mới đã đối chiếu test về điều kiện sử dụng, chế độ thận trọng, dữ liệu ngày và hiển thị. [Onboarding](../app/test/eligibility_caution_water_test.dart) |
| Ghi món, công thức, Nhật ký | Kiểm đường tìm, chọn khẩu phần, lưu món, đọc kết quả, sửa và xóa mục. Bộ test gồm công thức tự tạo, nhật ký và hoàn tác. [Công thức](../app/test/ui/food/home_recipe_test.dart) · [Nhật ký](../app/test/ui/diary/widgets/diary_screen_test.dart) |
| Bổ sung, đọc nhãn, kho | Rà ánh xạ nhãn và số lượng tịnh, thông tin sản phẩm, đặt lịch khi chưa có lịch, mở thẳng Thêm hộp, sửa tồn kho/hạn dùng. [Các thay đổi sau PR #302](../app/test/ux_thao_tac_test.dart) · [Tồn kho và hạn dùng](../app/test/stock_overview_expiry_test.dart) |
| Lịch uống, nhắc, đánh dấu bù | Rà lúc tạo, chuyển bộ lịch, xác nhận quá giờ, đánh dấu nhiều lần trong ngày, trả kho khi hoàn tác và xem lại tỷ lệ. Các ca mới có kiểm câu nút theo số lượng và thao tác qua cây trợ năng. [Thẻ Hôm nay](../app/test/next_dose_card_test.dart) · [Đánh dấu bù](../app/test/ux_thao_tac_test.dart#L53) |
| Nước, buổi tập, lịch tập | Kiểm trạng thái đang đọc, buổi chưa đánh dấu, tạo lịch mới, điền phút của hoạt động gần nhất, giữ số người dùng vừa nhập và Hoàn tác buổi từ Hôm nay. [Nước](../app/test/ui/water/water_schedule_screens_test.dart) · [Lịch tập](../app/test/workout_plan_test.dart) |
| Cảnh báo, chi tiết chất, báo cáo | Đối chiếu lịch dự kiến trước khi lưu, số và đơn vị từ engine tới màn Chi tiết chất và CSV. Các con số nêu trên là dữ kiện của ca kiểm trong repo. [Chi tiết chất](../app/test/ui/nutrient/nutrient_detail_test.dart) · [Xuất CSV](../app/test/ui/report_export/report_export_test.dart) |
| Sao lưu, khôi phục, quyền riêng tư | Theo dữ liệu nhập qua biểu mẫu tới repository, đối chiếu đường khôi phục từ tệp và Drive. Bộ test dùng bản giả cho tích hợp nền tảng. [Sao lưu và quyền riêng tư](../app/test/backup_privacy_test.dart) |

## Kết quả kiểm chứng trên `e645d11`

- `flutter analyze --no-pub` trong app sạch. `flutter test --no-pub` trên Windows có **1.539 ca qua, 9 ca bỏ qua**.
- Bảy package có **871 ca qua, 4 ca bỏ qua**. Engine 501, CSDL 280, thư viện món 10, thư viện nhãn 8, app_core 8, design_system 62 và platform_bridge 2. `python tools/verify_pack.py --self-test` qua.
- **14 ca kiểm riêng** dùng dữ liệu giả. Với CSDL trong bộ nhớ, đã lưu và đọc lại lịch B ở mục 1, tái hiện việc nhóm quá giờ thay đổi trong mục 7, và xác nhận “Đã uống cả 2 → Hoàn tác” trả lại đủ hai lần và số tồn khi nhóm không đổi. Các ca khác kiểm điều kiện biểu mẫu, kết quả CSV, số đếm hoặc ép thứ tự đọc. Ca tái hiện đạt khi quan sát được hành vi ghi trong báo cáo.
- Phần hộp còn 120,5 ở mục 5, lỗi đọc cài đặt ở mục 9 và nhánh tìm món ở mục 10 được đối chiếu trực tiếp trong code. Lượt này chưa thử qua tài khoản Google Drive thật, camera/OCR trên thiết bị thật, TalkBack hoặc chuông trên màn hình khóa. Kết quả thử S24 ở những đợt trước nằm trong [nhật ký dự án](status.md).

## Kết quả (18/12/2026, [status.md](status.md) mục 274)

Chủ dự án yêu cầu sửa hết. Phiên rà soát đã sửa dở 25 tệp mà chưa commit; phần đó được chuyển sang nhánh `fix/audit-code-luong-1812`, xem lại từng chỗ, giữ chỗ đúng và làm nốt chỗ thiếu. Mỗi mục có test; đã thử bỏ từng bản sửa và thấy test của mục đó hỏng (riêng mục 6, test chỉ kiểm hai cột mới có mặt và đúng).

| Mục | Đã làm |
|---|---|
| 1 | Bản xem trước khi đặt vào thời gian biểu đang tắt dùng các lịch bị tắt của nó, với ngày kết thúc ban đầu (`Schedule.suspendedTo`), thay cho lịch của thời gian biểu đang chạy; "Thời gian biểu mới" xét lịch trống. `canSave` chờ đọc xong mọi nguồn. Test trên CSDL thật: 15 mg ở A không cảnh báo, chọn B (đã có 2 × 15 mg) thì cảnh báo kẽm. |
| 2 | Lịch cùng sản phẩm, cùng giờ gộp một dòng khi nối tiếp nhau; chạy song song thì tách "làn" (`AdherenceRow.lane`), khóa của dòng có làn để không trùng. |
| 3 | Tạo: đủ 8 ký tự mà toàn khoảng trắng thì báo "Mật khẩu cần có chữ hoặc số, không chỉ có dấu cách." Khôi phục từ tệp và Drive: chỉ chặn ô trống, còn lại gửi nguyên văn. |
| 4 | Chỉ bỏ số app tự điền theo nhãn (khẩu phần, số còn lại) khi đổi sang đơn vị khác loại và người dùng chưa sửa số đó; đổi giữa viên nén, viên nang, viên nang mềm thì giữ. |
| 5 | Ô sửa khẩu phần và số còn lại dùng `editableNumber` (giữ đủ chữ số đã lưu) thay hàm hiển thị làm tròn. |
| 6 | CSV theo ngày có thêm "Chất tính giới hạn" và "Đơn vị giới hạn" (14 cột); có giới hạn là có hai cột này. |
| 7 | Lúc bấm OK, thẻ đọc lại các lần còn chờ của khung giờ (`TodayViewModel.pendingAt`) và chỉ ghi các lần đó; không còn lần nào thì làm mới thẻ. Khác nghiệm thu một chút: không hỏi lại số lần, vì người dùng đã chọn giờ cho cả khung và thông báo sau khi ghi nói rõ số lần đã ghi. |
| 8 | Nút thêm ở góc hiện khi màn có lịch, buổi chưa đánh dấu hay buổi hôm nay. |
| 9 | Màn chờ đọc xong cả lượng nước; lỗi ở bất kỳ nguồn nào hiện "Thử lại", và "Thử lại" đọc lại đúng nguồn lỗi. |
| 10 | Thư viện nhãn đọc lỗi: "Chưa đọc được thư viện nhãn. Thử lại để tìm." kèm "Thử lại" tìm đúng câu cũ. Ghi món: nguồn nào lỗi thì dải "Chưa đọc được một phần kết quả. Thử lại để tìm đủ." kèm "Thử lại", các nguồn đọc được vẫn hiện, không báo "không thấy". |
| Góp ý | Nhóm vi chất chưa chất nào có lượng nạp (kể cả EPA + DHA) ghi "Chưa có lượng nạp". |
| Thêm | Ghi buổi tập: nút Lưu chờ số phút lần trước đọc xong (từ phần sửa dở của phiên rà soát), để không lưu nhầm 30 phút. |
