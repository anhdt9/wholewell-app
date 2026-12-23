# Đặc tả: Rời tab Hôm nay/Nhật ký rồi quay lại thì về hôm nay

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/tab-return-today.md](../design/tab-return-today.md)
Thứ tự MVP: mục 75 trong docs/status.md

## Mục tiêu

Người dùng xem một ngày cũ ở tab Hôm nay hoặc Nhật ký, chuyển sang tab Bổ sung hay Tôi, rồi quay lại. Lúc đó app hiện dữ liệu của hôm nay, không giữ ngày cũ nữa. Chủ dự án yêu cầu ngày 01/12/2026.

**Đổi ngày 05/12/2026** (chủ dự án: "sửa cả 3 trong PR này luôn đi"): ngày về hôm nay **ngay khi sang** tab Bổ sung hoặc Tôi, không đợi lúc quay lại. Trước đó màn mở từ hai tab này (vd. "Ghi lần uống" ở Chi tiết sản phẩm) vẫn ghi vào ngày cũ mà không hiện ngày.

**Thêm ngày 24/12/2026** (sửa lỗi, chủ dự án duyệt): vừa vào được app (xong khai báo ban đầu, khôi phục từ Chào mừng, mở khóa máy) thì luôn xem hôm nay. Trước đó app khởi động từ hôm trước mà vào sau 0 giờ thì mở ra ở "Hôm qua", ghi gì cũng vào ngày đó.

## Người dùng và tình huống

- Người dùng lùi về hôm qua để xem lại, rồi sang tab Bổ sung để uống viên. Khi quay về tab Hôm nay, họ mong thấy hôm nay. Nếu app vẫn giữ hôm qua, họ dễ ghi nhầm ngày hoặc đọc nhầm số.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay CSDL.
- Các hành vi hiện có giữ nguyên:
  - chuyển qua lại giữa Hôm nay và Nhật ký vẫn giữ ngày đang xem, vì hai tab dùng chung ngày;
  - chạm lại tab Hôm nay khi đang ở tab đó thì về hôm nay;
  - chạm tiêu đề "Hôm nay", hoặc nhấn giữ "Ngày sau", thì về hôm nay (nay là nút » "Về hôm nay", đổi 05/12/2026);
  - quay lại app sau hơn 5 phút ở nền thì về hôm nay.

## Nguồn

Không có số liệu hay quy tắc chuẩn; đây chỉ là thay đổi giao diện.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi.
- **Interface:** không có interface mới, không thêm chuỗi.
- **Luồng xử lý:** trong `home_screen.dart`, mọi lần đổi tab đi qua một hàm `_selectTab(i)`, gồm thanh tab dưới và yêu cầu mở tab Hôm nay từ thông báo (`showTodayTabRequests`).
  - Hàm gọi `todayViewModel.resetToToday()` khi tab đích hoặc tab hiện tại là Bổ sung hay Tôi (2, 3).
  - `resetToToday()` chỉ đổi ngày khi đang xem ngày khác hôm nay, nên gọi thừa cũng không sao.
- **Lỗi và biên:**
  - Màn con mở từ tab Bổ sung hay Tôi (vd. Sửa sản phẩm) nằm trên `HomeScreen`, không đổi tab, nên không bị ảnh hưởng.
  - Bảng Ghi mở từ nút nổi chỉ có ở tab 0 và 1, nên ngày ghi vẫn là ngày đang xem.
  - Màn "Ghi lần uống" mở khi đang xem ngày khác (từ nút nổi hoặc màn con của hai tab này) ghi rõ "Ghi cho {thứ ngày}" ở bước chọn sản phẩm và trong biểu mẫu; ghi cho hôm nay và khi sửa lần uống thì không hiện.

## Tiêu chí đạt

- [ ] Đang xem hôm kia ở tab Hôm nay, sang tab Bổ sung rồi về tab Hôm nay: thanh ngày hiện "Hôm nay, …" và nút nổi là "Ghi" (test màn).
- [ ] Như trên nhưng về tab Nhật ký: cũng là hôm nay (test màn).
- [ ] Đang xem hôm kia ở tab Hôm nay, sang tab Nhật ký: vẫn là hôm kia (test màn).
- [ ] Đang xem hôm kia, sang tab Tôi rồi có yêu cầu mở tab Hôm nay (từ thông báo): hiện hôm nay (test màn).
- [ ] Đang xem hôm kia, sang tab Bổ sung hoặc Tôi: ngày đã về hôm nay ngay (test màn).
- [x] App khởi động từ hôm trước, qua 0 giờ mới khai báo xong, khôi phục xong hoặc mở khóa máy: hiện hôm nay (`app_coordinator_test`, `backup_privacy_test`).
- [ ] Ghi lần uống mới cho ngày khác hôm nay: bước chọn sản phẩm và biểu mẫu hiện "Ghi cho {thứ ngày}"; ghi cho hôm nay và sửa lần uống thì không (test màn).

## Ngoài phạm vi

- Nhớ ngày đang xem khi tắt hẳn app (khi mở lại, app vẫn luôn về hôm nay như hiện nay).
- Đổi thời gian 5 phút ở nền.
