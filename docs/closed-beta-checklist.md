# Checklist kiểm thử máy thật & Thử nghiệm kín 12 người × 14 ngày (Cổng 2)

Cập nhật: 19/12/2026 · Tổng hợp từ `docs/plan.md` mục 6–7 và `docs/status.md` · Các bước làm tay: [kịch bản thử trên máy thật](device-test-script.md)

## 1. Bài kiểm thử thủ công trên máy thật Android (trước khi mở thử nghiệm kín)

### CSDL mã hóa & Khóa màn hình
- [ ] **BFU (Before First Unlock):** Khởi động lại máy, mở app **trước** khi mở khóa màn hình lần đầu hoặc ngay lúc khóa → không crash, chờ người dùng mở khóa rồi mở bình thường.
- [ ] **Đổi / xóa khóa màn hình:** Thử đổi PIN/mật khẩu màn hình, và thử trường hợp máy tắt khóa màn hình → quan sát `AndroidDbKeyStore` (`KeyLost` / `KeyUnavailable` vs giữ nguyên dữ liệu).
- [ ] **Hiệu năng truy vấn:** Nạp dữ liệu giả lập 2 năm, đo thời gian truy vấn báo cáo 1 ngày < 50 ms. *Máy tính dev (19/12/2026, `packages/journal_db/test/two_year_query_test.dart`, chạy tay): một ngày trung vị 2,5–2,9 ms, lớn nhất 8,2–9,9 ms; 7 ngày trung vị 9,5–11,8 ms, lớn nhất 29,7–34,4 ms. Còn đo trên máy tầm trung.*

### Thực phẩm, Nhãn bổ sung (OCR & Mã vạch)
- [ ] **30 ảnh nhãn thật (Việt Nam + hàng nhập):** Chụp/chọn ảnh thật, kiểm tra tốc độ nhận diện ML Kit, kiểm tỷ lệ nhận đúng đơn vị (`IU`, `mg`, `µg`, `DFE`, `NE`, `RAE`) và hợp chất (`carbonate`, `citrate`, `fumarate`, `sulfate`, `gluconate`), bảo đảm **0 dòng chưa xác nhận** lọt vào DB.
- [ ] **50 mã vạch hàng mua tại Việt Nam:** Đo tỷ lệ khớp DSLD / FoodData Central và đường dự phòng chụp nhãn.

### Nhắc giờ & Thông báo Android (ít nhất 7 ngày trên vài hãng: Samsung, Xiaomi, Pixel)
- [ ] **"Đã uống" khi app đã đóng hẳn (Android 12+):** bấm trên thông báo → màn hình đang khóa thì đòi mở khóa → thông báo `"Đang ghi lần uống…"` rồi đóng, app không hiện lên; mở app thấy lần uống ghi đúng giờ bấm và kho đã trừ. Thử thêm: sản phẩm chỉ còn hộp hết hạn (thông báo mời mở app, chạm thì hỏi trừ hộp), lần ghi vượt giới hạn (`"Có thông tin mới cần xem"`), bấm lúc app đang ở nền. Android 9 tới 11: bấm thì mở app và bảng "Đến giờ uống".
- [ ] **Reboot & Đổi múi giờ:** Khởi động lại máy (`BOOT_COMPLETED`), đổi múi giờ/giờ hệ thống (`TIME_SET` / `TIMEZONE_CHANGED`) → kiểm tra `ReminderReceiver` lập lại đầy đủ lịch nhắc.
- [ ] **Đúng giờ khi app đã đóng (Android 14+):** Chưa cấp "Báo thức và lời nhắc" → màn Nhắc giờ hiện thẻ cảnh báo và nút `"Cho phép nhắc đúng giờ"`; cấp rồi, vuốt app khỏi danh sách gần đây, để màn hình tắt ≥1 giờ → thông báo tới đúng giờ.
- [ ] **Tiết kiệm pin hãng (Samsung/Xiaomi):** Kiểm tra hành vi khi bị hạn chế nền (báo gần đúng thay exact alarm nếu chưa cấp quyền) và thông báo màn hình khóa **không** hiện tên chất hay liều lượng (tên sản phẩm có hiện, theo quyết định của chủ dự án 11/12/2026, đã nói trong lời đồng ý và chính sách quyền riêng tư).

### Sao lưu tệp & Google Drive thật
- [ ] **Xuất & khôi phục `.wwbackup` qua Android SAF:** Xuất sang thư mục Downloads / Google Drive app, xóa dữ liệu, khôi phục lại từ `Chào mừng`, kiểm tra sai mật khẩu giữ nguyên dữ liệu cũ.
- [ ] **Google Drive (`appDataFolder`) với OAuth thật:** Gắn SHA-1 debug/release lên Google Cloud Project duy nhất → đăng nhập → tải lên 4 lần (kiểm tra còn đúng 3 bản) → khôi phục sang máy thứ 2 → thử rút đồng ý lúc bật chế độ máy bay rồi bật lại mạng để xác minh xóa sạch bản Drive qua `FileDrivePendingDeleteStore`.

## 2. Theo dõi thử nghiệm kín (Google Play Closed Testing: tối thiểu 12 người × 14 ngày)

- **Tiêu chí tuyển người thử:** Trưởng thành (≥ 18 tuổi), có cả người ăn thông thường, người uống 1–3 loại bổ sung, và người chú ý ẩn số calo / chế độ thận trọng.
- **Không cần hướng dẫn trực tiếp:** Quan sát xem người thử có tự nhập được bữa ăn, quét/chụp nhãn bổ sung, đặt lịch uống và tự xuất bản sao lưu `.wwbackup` mà không cần chỉ tay hay không.
- **Tiêu chí qua để mở phát hành từng phần:**
  - **0 sự cố ANR / crash không xử lý** liên quan mã hóa DB, Argon2id, OCR hoặc thông báo trên Play Console.
  - **0 phản hồi sai đơn vị / sót cảnh báo UL** sau đối chiếu log mô tả từ người thử.
  - **100% người thử hiểu nút sửa/xuất/xóa** trong `Tôi → Quyền riêng tư`.
