# Rà soát logic và trải nghiệm WholeWell ngày 21/12/2026

Rà trên `56c4251`. Có 7 phát hiện đã tái hiện. Ba mục đầu có thể khiến người dùng bỏ lỡ cảnh báo, ghi nhầm ngày hoặc khôi phục nhầm tệp. Các đề xuất dưới đây chưa thay đổi hành vi của app.

| Ưu tiên | Luồng | Điều người dùng gặp |
|---|---|---|
| Cao | [1. Đặt lịch](#1-đặt-lịch) | Hai lịch bắt đầu cách nhau hơn một tuần có thể vượt giới hạn khi chạy cùng nhau mà lúc lưu không báo. |
| Cao | [2. Đổi ngày](#2-đổi-ngày) | Khi đọc hôm qua thất bại, nút ghi nhanh của hôm nay vẫn bấm được. |
| Cao | [3. Khôi phục](#3-khôi-phục) | Chọn tệp mới bị lỗi, app vẫn có thể khôi phục từ tệp cũ. |
| Vừa | [4. Kho dùng chung](#4-kho-dùng-chung) | Bật xong, người dùng không vào được màn thêm người nhà nếu kho trống. |
| Vừa | [5. Lặp theo thứ](#5-lặp-theo-thứ) | Lịch uống và lịch tập đều cho lưu dù không có lần nào. |
| Vừa | [6. Báo trùng lịch](#6-báo-trùng-lịch) | Hai lịch cùng giờ nhưng không trùng ngày vẫn bị báo uống hai lần. |
| Vừa | [7. Lịch sử người nhà](#7-lịch-sử-người-nhà) | Thông báo nói đã bỏ cả ngày trong khi các lần sau vẫn trừ kho. |

## 1. Đặt lịch

**Tái hiện bằng ViewModel và CSDL trong bộ nhớ.** Hồ sơ thử 30 tuổi. Hai sản phẩm giả A và B đều có 30 mg kẽm mỗi khẩu phần. Đặt A hằng ngày từ 30/12. Ngày 21/12, tạo B hằng ngày từ 21/12, mỗi lần một khẩu phần, không có ngày kết thúc. Màn Đặt lịch trả về 0 cảnh báo. Chỉ đổi ngày bắt đầu của B sang 30/12 thì có 1 cảnh báo. Cả hai phương án đều có A và B vào 30/12.

[Phần xem trước](../app/lib/ui/schedule/view_models/edit_schedule_view_model.dart#L301) chỉ xét 7 ngày từ ngày áp dụng của B. [Màn lưu](../app/lib/ui/schedule/widgets/edit_schedule_screen.dart#L112) dựa vào kết quả đó. Phát hiện này giới hạn ở cảnh báo **trước khi lưu** từ Chi tiết sản phẩm. Chưa có bằng chứng sai phép tính trên nhật ký đã ghi.

**Đề xuất và kiểm lại.** Xét từng mốc bắt đầu, kết thúc hoặc uống lại làm thay đổi tập lịch đang chạy. Trong mỗi khoảng ổn định, xét tối đa 7 ngày để phủ đủ các thứ. Chỉ xét ngày có lịch đang nhập. Dùng cùng cách xác định ngày hiệu lực khi xem trước và khi lưu. Đổi thứ tự đặt A, B phải cho cùng cảnh báo. B kết thúc ngày 29/12 thì không báo. Kiểm thêm màn [Thêm giờ](../app/lib/domain/timetable.dart#L440) với lịch bắt đầu xa và chỉ chạy theo thứ.

## 2. Đổi ngày

**Tái hiện bằng widget và CSDL trong bộ nhớ.** Mở Hôm nay thành công rồi giả lập lỗi đọc món khi chuyển về hôm qua. Ngày đang xem đã đổi, dữ liệu chưa tải được, nút “+50 ml” vẫn hiện. Bấm nút thì hôm nay thêm 50 ml, hôm qua vẫn trống và nút “Thử lại” biến mất.

[Màn Hôm nay](../app/lib/ui/today/widgets/today_screen.dart#L237) giữ nội dung trước đó nếu đã từng tải thành công. [Nút ghi nhanh](../app/lib/ui/today/widgets/today_screen.dart#L414) giữ điều kiện của ngày cũ, còn [lệnh ghi](../app/lib/ui/today/view_models/today_view_model.dart#L530) dùng giờ máy.

**Đề xuất và kiểm lại.** Chỉ giữ nội dung tương tác khi làm mới cùng ngày. Khi đổi ngày, khóa thao tác của dữ liệu cũ ngay và hiện lỗi kèm “Thử lại” trong thân màn nếu tải thất bại. Kiểm cả tải chậm, lỗi kéo dài và bấm lùi hai ngày liên tiếp. Không có lần ghi mới cho đến khi thao tác thuộc đúng ngày.

## 3. Khôi phục

**Tái hiện bằng widget và kho sao lưu giả.** Chọn được tệp A, chọn lại tệp B nhưng đọc lỗi. Màn vẫn hiện tên A cùng dòng báo lỗi. Nhập mật khẩu rồi bấm Khôi phục và xác nhận thay dữ liệu, app gửi nội dung A cho lệnh khôi phục. Ca thử dùng kho giả, không thay dữ liệu thật. Nguy cơ thay nhầm dữ liệu xuất hiện khi mật khẩu cũng mở được A.

[Bộ chọn tệp](../app/lib/ui/backup/widgets/restore_backup_screen.dart#L123) chỉ đặt lỗi khi đọc thất bại. [Lệnh khôi phục](../app/lib/ui/backup/widgets/restore_backup_screen.dart#L139) vẫn lấy tệp đã chọn trước đó. [Hộp xác nhận](../app/lib/l10n/app_vi.arb#L518) không nêu tên tệp.

**Đề xuất và kiểm lại.** Nếu đọc tệp mới thất bại, xóa lựa chọn cũ và yêu cầu chọn lại. Khi người dùng chủ động hủy chọn, có thể giữ A và hiện tên A. Ghi tên tệp trong bước xác nhận thay dữ liệu. Bổ sung vào [test hiện có](../app/test/ui/backup/widgets/backup_screens_test.dart#L139) điều kiện không gọi khôi phục sau lỗi đọc B.

## 4. Kho dùng chung

**Tái hiện qua hai tab thật trong widget test.** Với kho trống, vào Tôi, bật Kho dùng chung. App hiện “Thêm người nhà ở tab Bổ sung”. Sang Bổ sung chỉ thấy “Chưa có sản phẩm bổ sung nào.” và “Thêm sản phẩm”.

[Tab Bổ sung](../app/lib/ui/supplements/widgets/supplements_screen.dart#L88) trả về màn trống trước khi dựng [dòng Kho dùng chung](../app/lib/ui/supplements/widgets/supplements_screen.dart#L121). Nhánh đã lưu trữ hết sản phẩm cũng đi qua đây. [Test cũ](../app/test/ui/household/household_test.dart#L153) mở thẳng đường dẫn sau khi bật.

**Đề xuất và kiểm lại.** Giữ dòng Kho dùng chung khi đang bật, kể cả khi không có sản phẩm. Vẫn cho quản lý người nhà, chỉ mời thêm sản phẩm khi cần đặt lịch. Kiểm bằng thao tác chạm từ Tôi sang Bổ sung với kho mới, kho đã lưu trữ hết và kho có sản phẩm.

## 5. Lặp theo thứ

**Tái hiện bằng hai ViewModel và CSDL trong bộ nhớ.** Chọn từ thứ Hai 21/12/2026 đến hết thứ Ba 22/12/2026, chỉ lặp Chủ nhật. Cả [lịch uống](../app/lib/ui/schedule/view_models/edit_schedule_view_model.dart#L194) và [lịch tập](../app/lib/ui/workout_plan/view_models/workout_plan_form_view_model.dart#L104) đều lưu thành công. Lịch uống có 0 ngày xem trước và 0 lần trong cả hai ngày. Lịch tập lưu với duy nhất Chủ nhật được chọn.

**Đề xuất và kiểm lại.** Dùng ngày bắt đầu thực tế sau mọi điều chỉnh, tìm ngày đầu tiên khớp thứ đã chọn. Nếu đã quá ngày kết thúc, báo ngay dưới ô ngày “Không có Chủ nhật trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.” Đổi ngày kết thúc sang 27/12 thì lưu được đúng một lần. Kiểm cả sửa lịch đã đánh dấu hôm nay.

## 6. Báo trùng lịch

**Tái hiện bằng ViewModel.** Đã có lịch 08:00 hằng ngày từ 30/12. Thêm cùng sản phẩm lúc 08:00 từ 21/12 đến hết 24/12. [Kiểm tra trùng](../app/lib/ui/schedule/view_models/edit_schedule_view_model.dart#L119) trả về lịch ngày 30/12, khiến [màn nhập](../app/lib/ui/schedule/widgets/edit_schedule_screen.dart#L354) hiện “lưu thì uống hai lần”. Hàm có so thứ nhưng chưa kiểm tra hai khoảng ngày có giao nhau.

**Đề xuất và kiểm lại.** Dùng chung phép tìm ngày chạy ở mục 5 trong phần giao của hai khoảng, chỉ so các lịch cùng chạy trong thời gian biểu đã chọn. Hết ngày 29/12 thì không báo. Hết ngày 30/12 thì báo và chỉ rõ ngày trùng đầu tiên. Kiểm cả trường hợp hai khoảng giao nhau nhưng không có thứ chung trong phần giao.

## 7. Lịch sử người nhà

**Tái hiện bằng ViewModel và CSDL trong bộ nhớ.** Người nhà có lịch 08:00 và 20:00. Lúc 12:00 bấm “Không uống”. Lệnh đổi đúng một lần buổi sáng theo [thiết kế](design/kho-dung-chung.md#L155), nhưng [thông báo](../app/lib/l10n/app_vi.arb#L8560) ghi “Đã đánh dấu cả ngày không uống”. Chạy lại thao tác trừ kho sau 20:00 vẫn phát sinh một lần trừ.

**Đề xuất và kiểm lại.** Giữ [quy tắc chỉ xử lý lần đã tới giờ](../app/lib/ui/household/view_models/member_view_model.dart#L173). Khi còn lần sắp tới, báo “Đã bỏ 1 lần. Lịch 20:00 vẫn giữ nguyên.” Áp dụng tương tự với “Đã uống”. Chỉ dùng “cả ngày” nếu đã qua hết giờ. Kiểm Hoàn tác chỉ đảo các lần vừa sửa.

## Những cải tiến UX nên thử với người dùng

Các mục này là đề xuất, chưa đo bằng thử nghiệm người dùng.

- **Ghi lại bữa phụ.** [Quy tắc sao chép](specs/food-repeat-meal.md#L58) lấy mọi món bữa phụ của ngày nguồn. [Dòng chạm để ghi ngay](../app/lib/ui/food/widgets/add_food_screen.dart#L728) có thể cắt bớt tên món. Hiện số món ngay trong tiêu đề, chẳng hạn “Ghi cả 5 món phụ hôm qua”. Giữ thao tác một chạm và Hoàn tác.
- **Xác nhận nhãn.** [Bộ đếm](../app/lib/ui/supplements/view_models/confirm_ingredients_view_model.dart#L195) chỉ tính dòng đã nhận dạng. Nếu có dòng chưa nhận ra ở cuối danh sách, đặt thêm “Còn 2 dòng chưa nhận ra” cạnh [nút tiếp tục](../app/lib/ui/supplements/widgets/confirm_ingredients_screen.dart#L201), chạm để cuộn đến đó. Tránh làm người dùng hiểu “8/8” là đã đọc đủ cả nhãn.
- **Ghi bù.** Ngày cũ có nút [“Sửa”](../app/lib/ui/home/widgets/home_screen.dart#L345) nhưng mở [bốn lựa chọn thêm mục](../app/lib/ui/common/log_sheet.dart#L50). Thử nhãn “Ghi bù” cho thao tác này, giữ “Sửa” khi mở một mục đã có. Kiểm với người dùng muốn bổ sung món hôm qua và người muốn sửa lượng của món đã ghi.

## Phạm vi và kiểm chứng

Đọc kiến trúc, thiết kế, luồng điều hướng, mã xử lý và test liên quan đến mở app, hồ sơ, Hôm nay, nhật ký, món ăn, đọc nhãn, bổ sung, kho, lịch, nhắc giờ, nước, vận động, cảnh báo, báo cáo và sao lưu. Tập trung vào luồng nối nhiều màn, dữ liệu trống, lỗi đọc và thời điểm áp dụng thay đổi.

- Windows, Flutter 3.50.1. Chạy `flutter test --no-pub --reporter expanded --concurrency=4` trong `app/`. Có 1.615 ca đạt, 9 ca bỏ qua. Bao gồm kiểm tra bố cục sáng, tối ở bề ngang 360 dp với cỡ chữ 100%, 130% và 200%.
- Chạy thêm 5 ca chẩn đoán tạm bằng dữ liệu giả để xác nhận 7 hiện tượng trên. Các ca này xác nhận hành vi hiện tại, đã gỡ sau khi kiểm tra. Khi sửa cần viết test hồi quy theo kết quả mong đợi.
- Chưa thao tác trên điện thoại thật, chưa thử camera, chuông khi khóa máy, Drive thật hoặc đo thời gian thao tác với người dùng. Chưa kiểm lại nguồn số dinh dưỡng. Không thay đổi mã app, gói dữ liệu hay quy tắc tính.
