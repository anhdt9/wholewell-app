# Đặc tả: Ghi nước nhanh, cộng dồn 50 ml

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/water-quick-add.md](../design/water-quick-add.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 07/12/2026. Một trong ba phần của đợt gộp Hôm nay và Nhật ký (xem [today-diary-merge](today-diary-merge.md)); làm trước vì nhỏ và độc lập.

## Mục tiêu

Thực tế người dùng uống nước **lẻ tẻ**, không theo mức 100, 150, 200 ml. Hiện ghi nước phải mở cả màn "Ghi nước", chọn mức hay gõ số, bấm Lưu. Cho ghi **một chạm**: mặc định 50 ml, chạm nhiều lần thì cộng dồn, hoặc điền số khác; giờ ghi là **lúc chạm**.

## Người dùng và tình huống

- Uống từng ngụm suốt ngày: mở Hôm nay, chạm "+50 ml" mỗi lần. Uống nguyên ly thì "Khác…", gõ 250.
- Bấm nhầm thì "Hoàn tác" ngay trên thông báo nhỏ.
- Trên điện thoại, thẻ Nước ở màn Hôm nay (sau khi gộp tab, thẻ này nằm trong màn Hôm nay mới).

## Ràng buộc

- Dữ liệu ở máy, không số liệu hay chuẩn mới. Nước vẫn chỉ tham khảo (mức tham chiếu hiện có), không thanh đạt, không cảnh báo.
- Lượng hợp lệ như hiện nay: lớn hơn 0 và không quá 5.000 ml mỗi lần ghi.
- Chỉ ghi cho **hôm nay**. Ngày khác hôm nay vẫn ghi qua "Ghi nước" có chọn giờ (như hiện nay).

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Mức nhanh:** hằng `waterQuickMl = 50` trong `app/lib/domain/water_quick_add.dart` (một nơi duy nhất để đổi), cùng quy tắc gộp `waterMergeTarget` (hàm thuần).
- **Ghi:** mỗi lần chạm, `TodayViewModel.quickAddWater` gọi `JournalDayRepository.quickAddWater(ml, now)` (đọc và ghi trên CSDL, không dựa vào cache):
  1. Đọc lần ghi nước **mới nhất của hôm nay**. Nếu nó cách `now` **không quá 5 phút** (và không ở tương lai) thì **gộp**: cộng thêm `ml` và đặt giờ thành `now`.
  2. Không thì ghi một lần mới `(ml, now)`. Gộp xong mà vượt 5.000 ml thì cũng ghi lần mới.
  Gộp xong trả về một việc "hoàn tác" khôi phục đúng trạng thái trước (xóa lần mới ghi, hoặc trả lượng và giờ cũ).
- **Gộp theo giờ chạm:** giờ của dòng trong Nhật ký là lần chạm **gần nhất**; chạm cách nhau quá 5 phút thì thành dòng mới.
- **Số khác:** "Khác…" mở bảng nhỏ có ô số (ml) và nút "Thêm"; cùng đường `quickAdd`, cùng quy tắc gộp. Số không hợp lệ: nút tắt, dòng lỗi dưới ô.
- **Mặc định của màn "Ghi nước" đầy đủ:** đổi lượng điền sẵn thành 50 ml (thay "lần ghi gần nhất hay 200 ml"); các mức chọn nhanh trong màn đó thành 50, 100, 150, 200.
- **Cảnh báo giới hạn, kho, nhắc giờ:** không liên quan (nước không có UL).
- **Lỗi và biên:** ghi lỗi thì thông báo nhỏ "Chưa lưu được", số liệu giữ trạng thái cũ; chạm liên tiếp nhanh: mỗi lần chạm xếp hàng tuần tự (không ghi trùng); sang ngày mới giữa chừng thì lần chạm đầu của ngày mới luôn là dòng mới.

## Tiêu chí đạt

- [ ] Thẻ Nước (hôm nay) có "+50 ml" và "Khác…"; chạm "+50 ml" ba lần liên tiếp thành một dòng 150 ml trong Nhật ký, giờ là lần chạm cuối.
- [ ] Chạm sau hơn 5 phút thì thành dòng mới.
- [ ] "Hoàn tác" khôi phục đúng: lần mới bị xóa, hoặc lần gộp trả lại lượng và giờ cũ.
- [ ] "Khác…" ghi đúng số đã nhập; số 0, âm, trên 5.000, chữ: không ghi được.
- [ ] Ngày khác hôm nay không có nút ghi nhanh.
- [ ] Màn "Ghi nước" đầy đủ mặc định 50 ml, chọn nhanh 50, 100, 150, 200 (ô chỉ ghi số, đơn vị ở tiêu đề nhóm, bốn ô một hàng ở 320 dp).
- [ ] Chữ 200% ở 360 dp không tràn; vùng chạm 48 dp; nút có nhãn trợ năng "Thêm 50 mililit nước".
- [ ] Test ViewModel (gộp, hoàn tác, biên 5 phút), repository (Drift và bộ nhớ như nhau), màn.

## Ngoài phạm vi

- Mục tiêu nước hằng ngày, thanh tiến độ (nhắc uống nước: [thời gian biểu uống nước](water-schedule.md), 10/12/2026).
- Chọn mức nhanh khác 50 ml trong cài đặt.

## Câu hỏi còn mở

Không còn. Đã chốt (chủ dự án 07/12/2026): ghi ngay lúc chạm, gộp các lần chạm liên tiếp trong 5 phút thành một dòng.
