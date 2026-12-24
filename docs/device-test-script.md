# Kịch bản thử trên máy thật (Cổng 2)

Cập nhật 24/12/2026. Đây là các bước làm tay cho những mục còn mở trong [checklist thử nghiệm kín](closed-beta-checklist.md), mục 1. Máy chính là Galaxy S24 Ultra, cài bản prod `vn.wholewell.app` với dữ liệu thử.

Mỗi bài ghi: ngày, phiên bản app (Cài đặt Android → Ứng dụng → WholeWell, số phiên bản ở cuối trang), đạt hay không, và điều thấy khác với "Kết quả đúng". Gửi kết quả cho agent để cập nhật checklist và `status.md`. Có lỗi thì xuất nhật ký lỗi (Tôi → Quyền riêng tư → Xuất nhật ký lỗi) gửi kèm.

## 0. Chuẩn bị (làm một lần, trước mọi bài)

1. **Sao lưu tệp trước.** Vào Tôi → Sao lưu và khôi phục → Tạo tệp sao lưu, lưu vào Downloads, chép mã khôi phục ra giấy. Bài 4 và bài 5 có thể làm mất dữ liệu trên máy, tệp này dùng để lấy lại.
2. Tôi → Nhắc giờ → bật, chọn Cho phép khi Android hỏi. Nếu có thẻ "Cho phép nhắc đúng giờ" thì bấm và cấp quyền.
3. Có sẵn một sản phẩm còn hộp chưa hết hạn ở tab Bổ sung. Đặt một lịch uống vào **1 phút sau giờ hiện tại** (sản phẩm → Đặt lịch uống). Mỗi bài cần chuông thì đặt lại lịch như vậy.

## 1. "Đã uống" khi app đã đóng hẳn

1. Đặt lịch 1 phút tới. Vuốt app khỏi danh sách ứng dụng gần đây. Khóa màn hình.
2. Khi thông báo tới, bấm "Đã uống" ngay trên màn hình khóa.

Kết quả đúng: Android đòi mở khóa; sau khi mở khóa có thông báo "Đang ghi lần uống…" rồi tự đóng, app không bật lên. Mở app: lần uống ghi đúng giờ bấm, số còn lại trong hộp giảm đúng một khẩu phần. Thông báo trên màn hình khóa không hiện tên chất hay liều lượng.

Thử thêm khi có thời gian:
- Bấm "Đã uống" lúc app đang ở nền (không vuốt đi).
- Sản phẩm chỉ còn hộp hết hạn: thông báo mời mở app, chạm vào thì app hỏi có trừ hộp hết hạn không.
- Lần uống làm vượt giới hạn an toàn: có thông báo "Có thông tin mới cần xem".

## 2. Khởi động lại máy

1. Đặt lịch vào **5 phút sau**. Khởi động lại máy. **Chưa mở khóa.**
2. Ngay ở màn hình khóa, chờ chuông tới (nếu Android cho hiện thông báo trước lần mở khóa đầu).
3. Vẫn chưa mở khóa: mở app từ thông báo hoặc phím tắt nếu máy cho.
4. Mở khóa máy, mở app.

Kết quả đúng: không có hộp thoại "đã dừng". Trước khi mở khóa, app không đọc dữ liệu (có thể chỉ hiện màn chờ hoặc không mở). Sau khi mở khóa, app vào thẳng Hôm nay, dữ liệu còn nguyên, **không** hiện "Không mở được dữ liệu đã lưu trên máy." Giờ uống tới trong lúc chưa mở khóa thì màn hình khóa chưa có thông báo; mở khóa xong, chưa cần mở app, thông báo tới bù. Ghi lại mất bao lâu (máy ảo: 36 giây tới 1 phút). App chỉ nhắc bù các giờ lỡ không quá 2 giờ và chưa đánh dấu.

## 3. Đổi múi giờ

1. Đặt lịch vào 3 phút sau. Cài đặt → Quản lý chung → Ngày và giờ: tắt tự động, đổi múi giờ sang Bangkok (cùng giờ) rồi sang Tokyo (+2 giờ).
2. Đổi lại về tự động.

Kết quả đúng: lịch nhắc vẫn theo giờ trên đồng hồ của máy sau khi đổi, không mất lịch, không kêu hai lần. Ghi lại giờ chuông thực tế ở từng múi. Mở app sau mỗi lần đổi (không tắt hẳn app): giờ của các lần đã ghi ở Hôm nay theo múi mới (vd. 20:50 giờ Việt Nam thành 19:20 ở Kolkata).

## 4. Đổi và xóa khóa màn hình (làm sau bài 1–3)

Bài này có thể làm app không đọc được dữ liệu. Phải có tệp sao lưu ở bước 0.

1. Đổi mã PIN màn hình sang mã khác. Mở app.
2. Chuyển khóa màn hình sang "Không" (hoặc Vuốt). Mở app.
3. Đặt lại mã PIN như cũ. Mở app.

Kết quả đúng ở mỗi bước: hoặc app mở bình thường, dữ liệu còn nguyên; hoặc app hiện "Không mở được dữ liệu đã lưu trên máy." kèm nút khôi phục và "Bắt đầu lại", **không** tự tạo dữ liệu mới. Ghi lại bước nào ra kết quả nào. Nếu ra "Không mở được", khôi phục từ tệp ở bước 0 rồi làm tiếp.

## 5. Sao lưu tệp và khôi phục

1. Tôi → Sao lưu và khôi phục → Tạo tệp sao lưu, lưu vào Google Drive (app Drive) thay vì Downloads.
2. Tôi → Quyền riêng tư → Xóa toàn bộ dữ liệu → xác nhận.
3. Ở màn Chào mừng chọn Khôi phục dữ liệu → từ tệp, chọn tệp trên Drive, nhập **sai** mã một lần, sau đó nhập đúng.

Kết quả đúng: nhập sai mã thì báo sai mã hoặc tệp hỏng, không mất gì. Nhập đúng thì dữ liệu về như trước khi xóa: món ăn, lần uống, lịch, hộp, nhắc giờ.

## 6. Google Drive với đăng nhập thật

Cần làm trước (chủ dự án, trên Google Cloud Console, **một dự án duy nhất** cho mọi client): tạo OAuth client Android cho `vn.wholewell.app` với SHA-1 của khóa đang ký bản cài trên máy. Bản build tại máy hiện ký bằng khóa debug; agent in SHA-1 khi cần (`keytool -list -v -keystore ~/.android/debug.keystore`). Khi có khóa tải lên thì thêm cả SHA-1 của khóa đó và của khóa ký ứng dụng trên Play.

1. Tôi → Sao lưu và khôi phục → Kết nối Drive → đăng nhập → Sao lưu lên Drive. Làm 4 lần, cách nhau vài phút.
2. Khôi phục từ Drive: danh sách còn đúng 3 bản mới nhất.
3. Nếu có máy thứ hai: cài app, ở Chào mừng chọn Khôi phục dữ liệu → từ Drive bằng cùng tài khoản.
4. Bật chế độ máy bay. Tôi → Quyền riêng tư → Rút đồng ý. Tắt chế độ máy bay, mở app, làm theo lời nhắc "Đăng nhập để xóa".

Kết quả đúng: bước 4 xong thì thư mục ẩn của app trên Drive không còn bản nào (agent kiểm được qua tài khoản nếu được cấp quyền), quyền đăng nhập Google của app bị thu hồi.

## 7. Ảnh nhãn và mã vạch thật

- **30 ảnh nhãn**: chụp mặt bảng thành phần của sản phẩm bổ sung (hàng Việt và hàng nhập, có cả nhãn ghi IU, mg, µg, DFE, NE, RAE và các dạng carbonate, citrate, fumarate, sulfate, gluconate). Tải ảnh gốc lên Drive `wholewell-nhan`. Agent chạy bộ đọc nhãn trên ảnh và báo tỷ lệ đọc đúng.
- Trên máy, thử thêm 5 sản phẩm bằng Thêm sản phẩm → chụp nhãn: ghi thời gian từ lúc chụp tới lúc thấy danh sách dòng, và dòng nào đọc sai. Không lưu dòng nào chưa xác nhận.
- **50 mã vạch**: Thêm sản phẩm → Quét mã vạch với 50 sản phẩm mua tại Việt Nam. Ghi mã vạch và kết quả: tìm thấy, không thấy (chuyển sang chụp nhãn), hay thấy sai sản phẩm.

## 8. Nhập bằng giọng nói

Ghi món → bấm micro → nói 10 tên món (vd. "phở bò", "cơm tấm", "sữa chua"). Ghi lại chữ app nghe được và món đầu tiên trong kết quả. Thử một lần ở chỗ ồn.

## 9. Máy Android tầm trung 60 Hz và Android 9–11

Cần máy khác S24. Nối máy qua adb vào máy tính dev rồi báo agent: agent chạy `tools/perf/run_perf.py` với bản dev (không đụng bản prod) và thử bấm widget 4×1 mở app trên Android 9–11.

## 10. Màn hình tắt hơn 1 giờ

1. Đặt lịch vào khoảng 1 giờ 15 phút sau. Vuốt app khỏi danh sách ứng dụng gần đây.
2. Rút sạc, tắt màn hình, để máy nằm yên, không chạm tới lúc có chuông.

Kết quả đúng: thông báo tới đúng giờ đã đặt (trễ không quá 1 phút). Ghi lại giờ thông báo thực tế và chế độ tiết kiệm pin đang bật hay tắt.

## Bảng ghi kết quả

Bản dev trên máy ảo dùng dữ liệu giả; bài nào ghi "còn máy thật" thì vẫn phải làm trên S24.

| Bài | Ngày | Phiên bản | Đạt? | Ghi chú |
|---|---|---|---|---|
| 1. Đã uống khi app đóng | 21/12/2026 | 0.1.0 (prod, sau #334) | Đạt | S24, agent làm qua adb, máy đang mở khóa: chuông đúng 21:11, không tên chất hay liều; "Đã uống" ghi khi app đã đóng hẳn, app không bật lên, gắn đúng lần theo lịch, kho trừ 1 viên; vượt giới hạn có "Có thông tin mới cần xem". Bấm khi máy khóa: đã đạt trên S24 05/12/2026 cùng chủ dự án (status mục 104). |
| 1. Thử thêm | 23–24/12/2026 | 0.1.0 (dev, sau #352) | Đạt trên máy ảo | API 36: bấm khi app ở nền thì ghi, app không bật lên; chỉ còn hộp hết hạn thì thông báo "Chưa ghi vì có hộp đã hết hạn. Chạm để chọn cách ghi.", chạm thì app hỏi "Trừ vào hộp đã hết hạn?". Android 11: bấm thì app mở bảng "Đến giờ uống"; máy khóa thì phải nhập mã PIN trước, chưa mở khóa thì chưa ghi. |
| 2. Khởi động lại | 23–24/12/2026 | 0.1.0 (dev, sau #352 và #355) | Máy ảo đạt, còn máy thật | API 35, 36, Android 11: chưa mở khóa thì Android không cho mở app, app không chạy, không crash; mở khóa xong dữ liệu còn nguyên. API 36, Android 11: chưa mở app mà chuông đã được đặt lại đủ; giờ uống rơi vào lúc máy còn khóa thì mở khóa xong được nhắc bù, sau 1 phút (API 36) và 36 giây (Android 11), do Android báo lần lượt cho từng app là máy đã bật xong. |
| 3. Đổi múi giờ | 21/12/2026 | 0.1.0 (prod, sau #334) | Đạt sau khi sửa | Bangkok: chuông giữ nguyên. Tokyo: chuông xếp lại theo giờ đồng hồ, lịch thử 23:19 kêu đúng một lần, lần đã qua không kêu bù. Về Việt Nam: lần 23:19 đã kêu ở Tokyo được đặt chuông lại, kêu lần hai; đã sửa (mục 303). Thử lại bản sửa: Kathmandu → Kolkata (lùi 15 phút), chuông 20:24 tới lần hai nhưng không hiện thông báo lần hai, đặt tiếp cho ngày mai: đạt. App đang chạy giữ giờ theo múi cũ tới khi tắt hẳn app: đã sửa (mục 304), thử Việt Nam → Kolkata → Việt Nam, giờ "Đã ghi hôm nay" đổi đúng hai chiều không cần tắt app. |
| 4. Khóa màn hình | 23–24/12/2026 | 0.1.0 (dev, sau #352 và #355) | Máy ảo đạt, còn máy thật | API 35, 36 (`tools/device_lock_flows.sh`): đổi mã PIN, xóa khóa màn hình, đặt mã PIN khi đã có dữ liệu; lần nào app cũng mở được, dữ liệu còn nguyên. Android 11: đổi mã PIN, xóa khóa màn hình, khởi động lại khi không khóa, đặt lại mã PIN; bản xuất JSON trước và sau giống nhau ở mọi bảng, trừ các thay đổi tự nhập trong lúc thử. |
| 5. Tệp sao lưu | 24/12/2026 | 0.1.0 (dev, sau #352) | Máy ảo đạt, còn máy thật | API 36, tệp ở Downloads. Sai mã: "Mã khôi phục hoặc mật khẩu không đúng, hoặc tệp đã bị hỏng.", không đổi gì, cả khi máy trống lẫn khi đang có dữ liệu. Đúng mã: khoảng 4 giây, hồ sơ, 3 sản phẩm, kho, 2 lần uống, chuông về đủ. Android 11 (sau #355), tệp ở Downloads, dữ liệu có ở cả 29 bảng, 108 dòng (gồm món ăn, nước, buổi tập, kho dùng chung): sai mã thì báo lỗi, không đổi gì, cả khi đang có dữ liệu lẫn khi máy trống; xóa toàn bộ thì hết chuông và thông báo; đúng mã thì bản xuất JSON trước khi xóa và sau khi khôi phục giống hệt nhau, 8 chuông về đủ. Tệp tạo ở máy khác (106 dòng) cũng khôi phục được. Lỗi thấy thêm: app mở ra ở "Hôm qua" vì đã qua 0 giờ trong lúc ở màn khôi phục; đã sửa (status mục 323). |
| 6. Google Drive | | | | |
| 7. Nhãn và mã vạch | | | | |
| 8. Giọng nói | | | | |
| 9. Máy 60 Hz, Android 9–11 | | | | |
| 10. Màn hình tắt hơn 1 giờ | 24/12/2026 | 0.1.0 (dev, sau #355) | Máy ảo đạt, còn máy thật | API 36: app đã đóng, không cắm sạc, màn hình tắt từ 07:42:55, máy ngủ sâu (Doze, ép bằng lệnh vì máy ảo không có cảm biến chuyển động) từ 07:49; chuông 09:05 tới lúc 09:05:00, màn hình vẫn tắt. |
