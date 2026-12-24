# Checklist kiểm thử máy thật & Thử nghiệm kín 12 người × 14 ngày (Cổng 2)

Cập nhật: 24/12/2026 · Tổng hợp từ `docs/plan.md` mục 6–7 và `docs/status.md` · Các bước làm tay: [kịch bản thử trên máy thật](device-test-script.md)

## 0. Chuẩn bị trên Play Console (trước khi mở thử nghiệm kín)

Tra trang trợ giúp Play Console ngày 21/12/2026. Quy định của Google đổi thường xuyên: mở lại trang nguồn khi điền.

### Tài khoản và quy trình
- [ ] **12 người × 14 ngày:** tài khoản nhà phát triển cá nhân tạo sau 13/11/2023 phải chạy thử nghiệm kín với ít nhất 12 người đã tham gia **liên tục** 14 ngày ngay trước khi xin quyền phát hành chính thức. Người rời giữa chừng không tính; rời rồi vào lại thì đếm lại từ đầu. Xét duyệt thường không quá 7 ngày. Nên tuyển dư (15–16 người). ([nguồn](https://support.google.com/googleplay/android-developer/answer/14151465))

### Bản phát hành
- [x] **Mức API đích:** app mới và bản cập nhật phải nhắm Android 16 (API 36) từ 31/08/2026. App đang nhắm 36 (mặc định của Flutter 3.50.1, `targetSdk = flutter.targetSdkVersion`). ([nguồn](https://support.google.com/googleplay/android-developer/answer/11926878))
- [ ] **Tệp AAB:** đẩy tag `v*` để `release.yml` dựng tệp AAB bản prod, ký bằng khóa tải lên. Bật Play App Signing, rồi thêm **SHA-1 của khóa ký ứng dụng do Play giữ** vào Android OAuth client trong dự án Google Cloud duy nhất; thiếu thì đăng nhập Google Drive lỗi ([ADR 0014](adr/0014-phat-hanh.md)).
- [ ] **Tệp symbol:** tải tệp symbol mà `release.yml` lưu lên Play Console để đọc được stack trace.
- [x] **Máy 32 bit:** đã chốt 15/12/2026 chỉ phát hành `arm64-v8a`, máy chỉ chạy 32 bit nằm ngoài phạm vi MVP ([ADR 0014](adr/0014-phat-hanh.md)); chủ dự án giữ quyết định này 21/12/2026. Play Console sẽ báo các máy đó "không tương thích".

### Nội dung ứng dụng (App content)
- [ ] **Chính sách quyền riêng tư cần địa chỉ web công khai.** Chủ dự án chọn GitHub Pages (21/12/2026): `https://anhdt9.github.io/wholewell-app/`. Workflow [pages.yml](../.github/workflows/pages.yml) dựng trang chỉ từ [privacy-policy.md](privacy-policy.md) mỗi khi tệp này đổi trên `main`, nên trang luôn khớp bản trong app. Đã mở kiểm 23/12/2026: nội dung khớp bản cập nhật 22/12/2026. Còn lại: điền địa chỉ vào Play Console. Tên miền riêng ([tools.md](tools.md)) chỉ cần khi có quảng cáo; khi đó đổi địa chỉ trong Play Console.
- [ ] **Health apps declaration (bắt buộc với mọi app, kể cả đang thử nghiệm kín):** chọn nhóm dinh dưỡng và vận động, không chọn thiết bị y tế. Mô tả trên cửa hàng phải có câu nói rõ app không phải thiết bị y tế và không chẩn đoán, điều trị, chữa hay phòng bệnh. ([nguồn](https://support.google.com/googleplay/android-developer/answer/14738291), [chính sách](https://support.google.com/googleplay/android-developer/answer/16679511))
- [ ] **Data safety:** điền theo [legal-checklist.md](legal-checklist.md) mục 4. Đối chiếu thêm các tính năng có sau ngày lập bảng đó (26/11), cả ba chỉ xử lý trên máy:
  - Kho dùng chung: dữ liệu người nhà;
  - micro: nhận dạng trên máy, không lưu âm thanh;
  - widget màn hình chính: bản chụp lưu trên máy.

  Chỉ ML Kit và sao lưu Google Drive (tùy chọn) có dữ liệu rời máy.
- [ ] **Quyền nhạy cảm:** app khai `SCHEDULE_EXACT_ALARM`, người dùng tự cấp ở "Báo thức và lời nhắc", để nhắc uống bổ sung, uống nước và buổi tập đúng giờ. App không dùng `USE_EXACT_ALARM`. Đọc lại [trang quyền nhạy cảm](https://support.google.com/googleplay/android-developer/answer/16558241) và trả lời biểu mẫu khai báo nếu Play Console hỏi. `CAMERA` và `RECORD_AUDIO` chỉ dùng khi người dùng bấm.
- [ ] **Các mục khác:**
  - bảng câu hỏi phân loại nội dung;
  - đối tượng mục tiêu: từ 18 tuổi;
  - quảng cáo: Không;
  - quyền truy cập ứng dụng: không cần đăng nhập.

### Trang cửa hàng
- [ ] **Tên và mô tả:** tên app, mô tả ngắn, mô tả đầy đủ bằng tiếng Việt, đúng vai công cụ tham chiếu. Không dùng "điều trị", "nên uống". Không dùng tên hay nội dung của NIH ODS để quảng bá.
- [ ] **Hình ảnh:** biểu tượng 512×512, ảnh đồ họa 1024×500, ít nhất 2 ảnh chụp màn hình điện thoại. Ảnh chụp dùng dữ liệu giả.
- [ ] **Thông tin khác:** danh mục, email liên hệ (`wholewell.apps@gmail.com`, như trong chính sách quyền riêng tư), thị trường Việt Nam.

### Kênh thử nghiệm kín
- [ ] Tạo kênh thử nghiệm kín và thêm danh sách email người thử (danh sách hoặc Google Group). Gửi đường dẫn tham gia, nhắc người thử giữ app đủ 14 ngày.

## 1. Bài kiểm thử thủ công trên máy thật Android (trước khi mở thử nghiệm kín)

Đánh dấu xong khi luồng chính đã đạt trên máy thật; phần "thử thêm" có thể làm trên máy ảo. Kết quả đã có ghi nghiêng ở từng mục.

### CSDL mã hóa & Khóa màn hình
- [ ] **BFU (Before First Unlock):** Khởi động lại máy, mở app **trước** khi mở khóa màn hình lần đầu hoặc ngay lúc khóa → không crash, chờ người dùng mở khóa rồi mở bình thường. *Máy ảo API 35, 36 (23/12/2026), Android 11 (24/12/2026): đạt; trước lần mở khóa đầu tiên Android không cho mở app, mở khóa xong dữ liệu còn nguyên. Còn máy thật.*
- [ ] **Đổi / xóa khóa màn hình:** Thử đổi PIN/mật khẩu màn hình, và thử trường hợp máy tắt khóa màn hình → quan sát `AndroidDbKeyStore` (`KeyLost` / `KeyUnavailable` vs giữ nguyên dữ liệu). *Máy ảo API 35, 36 (23/12/2026), Android 11 (24/12/2026): đổi mã PIN, xóa khóa màn hình, đặt mã PIN khi đã có dữ liệu đều giữ nguyên dữ liệu. Còn máy thật.*
- [ ] **Hiệu năng truy vấn:** Nạp dữ liệu giả lập 2 năm, đo thời gian truy vấn báo cáo 1 ngày < 50 ms. *Máy tính dev (19/12/2026, `packages/journal_db/test/two_year_query_test.dart`, chạy tay): một ngày trung vị 2,5–2,9 ms, lớn nhất 8,2–9,9 ms; 7 ngày trung vị 9,5–11,8 ms, lớn nhất 29,7–34,4 ms. Còn đo trên máy tầm trung.*

### Thực phẩm, Nhãn bổ sung (OCR & Mã vạch)
- [ ] **30 ảnh nhãn thật (Việt Nam + hàng nhập):** Chụp/chọn ảnh thật, kiểm tra tốc độ nhận diện ML Kit, kiểm tỷ lệ nhận đúng đơn vị (`IU`, `mg`, `µg`, `DFE`, `NE`, `RAE`) và hợp chất (`carbonate`, `citrate`, `fumarate`, `sulfate`, `gluconate`), bảo đảm **0 dòng chưa xác nhận** lọt vào DB.
- [ ] **50 mã vạch hàng mua tại Việt Nam:** Đo tỷ lệ khớp DSLD / FoodData Central và đường dự phòng chụp nhãn.

### Nhắc giờ & Thông báo Android (ít nhất 7 ngày trên vài hãng: Samsung, Xiaomi, Pixel)
- [x] **"Đã uống" khi app đã đóng hẳn (Android 12+):** bấm trên thông báo → màn hình đang khóa thì đòi mở khóa → thông báo `"Đang ghi lần uống…"` rồi đóng, app không hiện lên; mở app thấy lần uống ghi đúng giờ bấm và kho đã trừ. Thử thêm: sản phẩm chỉ còn hộp hết hạn (thông báo mời mở app, chạm thì hỏi trừ hộp), lần ghi vượt giới hạn (`"Có thông tin mới cần xem"`), bấm lúc app đang ở nền. Android 9 tới 11: bấm thì mở app và bảng "Đến giờ uống". *S24 (05/12, 21/12/2026): đạt, gồm máy đang khóa và lần ghi vượt giới hạn. Máy ảo API 36 (23/12/2026): hộp hết hạn và app ở nền đạt. Máy ảo Android 11 (24/12/2026): đạt; máy khóa thì phải nhập mã PIN rồi bảng mới mở.*
- [ ] **Reboot & Đổi múi giờ:** Khởi động lại máy (`BOOT_COMPLETED`), đổi múi giờ/giờ hệ thống (`TIME_SET` / `TIMEZONE_CHANGED`) → kiểm tra `ReminderReceiver` lập lại đầy đủ lịch nhắc. *S24 (21/12/2026): đổi múi giờ đạt sau khi sửa hai lỗi. Máy ảo API 35 (20/12/2026), API 36 (23/12/2026): khởi động lại, chưa mở app, chuông được đặt lại đủ; đổi múi giờ đạt. Máy ảo API 36, Android 11 (24/12/2026): giờ uống rơi vào lúc máy đã bật lại mà chưa mở khóa thì mở khóa xong được nhắc bù. Còn khởi động lại máy thật.*
- [ ] **Đúng giờ khi app đã đóng (Android 14+):** Chưa cấp "Báo thức và lời nhắc" → màn Nhắc giờ hiện thẻ cảnh báo và nút `"Cho phép nhắc đúng giờ"`; cấp rồi, vuốt app khỏi danh sách gần đây, để màn hình tắt ≥1 giờ → thông báo tới đúng giờ. *S24 (05/12/2026): thẻ, cấp và thu quyền đạt. Máy ảo API 36 (23/12/2026): cũng đạt; app đã đóng, máy ngủ sâu (Doze) thì chuông vẫn tới đúng phút. Máy ảo API 36 (24/12/2026): app đã đóng, màn hình tắt 1 giờ 22 phút, máy ngủ sâu thì chuông tới đúng giờ. Còn để màn hình tắt ≥1 giờ trên máy thật.*
- [ ] **Tiết kiệm pin hãng (Samsung/Xiaomi):** Kiểm tra hành vi khi bị hạn chế nền (báo gần đúng thay exact alarm nếu chưa cấp quyền) và thông báo màn hình khóa **không** hiện tên chất hay liều lượng (tên sản phẩm có hiện, theo quyết định của chủ dự án 11/12/2026, đã nói trong lời đồng ý và chính sách quyền riêng tư). *Máy ảo Android 11 (24/12/2026): màn hình khóa chỉ hiện giờ và tên sản phẩm. Còn thử tiết kiệm pin trên máy thật nhiều ngày.*

### Sao lưu tệp & Google Drive thật
- [ ] **Xuất & khôi phục `.wwbackup` qua Android SAF:** Xuất sang thư mục Downloads / Google Drive app, xóa dữ liệu, khôi phục lại từ `Chào mừng`, kiểm tra sai mật khẩu giữ nguyên dữ liệu cũ. *Máy ảo API 36 (24/12/2026), tệp ở Downloads: đạt; sai mã thì báo lỗi và không đổi gì, cả khi máy trống lẫn khi đang có dữ liệu; đúng mã thì hồ sơ, sản phẩm, kho, lần uống và chuông về đủ. Máy ảo Android 11 (24/12/2026), dữ liệu có ở cả 29 bảng (gồm món ăn, nước, buổi tập, kho dùng chung): tạo tệp, xóa toàn bộ, khôi phục trên cùng máy thì bản xuất JSON trước và sau giống hệt nhau; tệp tạo ở máy khác cũng khôi phục được; chuông về đủ. Còn máy thật và tệp ở app Google Drive.*
- [ ] **Google Drive (`appDataFolder`) với OAuth thật:** Gắn SHA-1 debug/release lên Google Cloud Project duy nhất → đăng nhập → tải lên 4 lần (kiểm tra còn đúng 3 bản) → khôi phục sang máy thứ 2 → thử rút đồng ý lúc bật chế độ máy bay rồi bật lại mạng để xác minh xóa sạch bản Drive qua `FileDrivePendingDeleteStore`.

## 2. Theo dõi thử nghiệm kín (Google Play Closed Testing: tối thiểu 12 người × 14 ngày)

- **Tiêu chí tuyển người thử:** Trưởng thành (≥ 18 tuổi), có cả người ăn thông thường, người uống 1–3 loại bổ sung, và người chú ý ẩn số calo / chế độ thận trọng.
- **Không cần hướng dẫn trực tiếp:** Quan sát xem người thử có tự nhập được bữa ăn, quét/chụp nhãn bổ sung, đặt lịch uống và tự xuất bản sao lưu `.wwbackup` mà không cần chỉ tay hay không.
- **Tiêu chí qua để mở phát hành từng phần:**
  - **0 sự cố ANR / crash không xử lý** liên quan mã hóa DB, Argon2id, OCR hoặc thông báo trên Play Console.
  - **0 phản hồi sai đơn vị / sót cảnh báo UL** sau đối chiếu log mô tả từ người thử.
  - **100% người thử hiểu nút sửa/xuất/xóa** trong `Tôi → Quyền riêng tư`.
