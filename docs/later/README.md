# Việc để sau

Chủ dự án ghi khi dùng thử bản dev ngày 30/11/2026. Mỗi việc khi làm cần đặc tả và thiết kế, trừ khi chỉ là sửa lỗi nhỏ không đổi giao diện.

Ảnh chụp nằm trong thư mục này. Tất cả là bản dev với dữ liệu giả lập; thanh trạng thái đã được cắt.

## 1. Sửa bố cục màn Ghi nước

![Màn Ghi nước](2026-11-30-water-log-layout.png)

Tệp: `app/lib/ui/log/widgets/water_log_screen.dart`.

- Nút Lưu nằm ngay dưới các ô, nửa dưới màn trống; cân nhắc ghim nút ở đáy (trên bàn phím khi đang nhập).
- Ba nút chọn nhanh 150/250/500 ml chưa giãn đều; lề chưa khớp với ô "Số khác".
- Dòng "Đang ghi cho {ngày}" và nhãn "Chọn nhanh" chưa rõ thứ bậc.
- Từ PR #98, ghi nước luôn đi qua màn này.

(Trước ghi ở issue #99, đã đóng.)

**Đã xong** ở [status.md](../status.md), mục 90 ([đặc tả](../specs/later-batch-1.md)). Nút Lưu ghim ở đáy, ba ô chọn nhanh rộng bằng nhau.

## 2. Đóng góp hôm nay ở Chi tiết chất (màn vi chất)

![Đóng góp hôm nay](2026-11-30-nutrient-contributions.png)

- Mỗi lần uống là một dòng riêng; ví dụ kẽm có 6 dòng giống hệt nhau. Hướng sửa:
  - gộp theo sản phẩm hoặc món, ví dụ "Sản phẩm X · 3 lần · 45 mg";
  - chạm để xem từng lần;
  - sắp theo lượng góp.
- Tên rỗng thì lấy tên sản phẩm theo `productId`, thay cho "Bổ sung".
- Bỏ đường kẻ giữa các dòng; giữ phân biệt tính và không tính vào giới hạn.

(Trước ghi ở issue #100, đã đóng.)

**Đã xong** ở [status.md](../status.md), mục 90 ([đặc tả](../specs/later-batch-1.md)). Gộp theo sản phẩm hoặc tên món, chạm để xem từng lần.

## 3. Khẩu phần món USDA hiện "1 1 cup", "1 100 g", "1 1 RACC"

![Khẩu phần USDA](2026-11-30-usda-portion-label.png)

Nguyên nhân: đơn vị lưu là nhãn khẩu phần đã có sẵn số (`FoodPortionViewModel.unitLabel`), nên số lượng bị lặp.

**Đã xong** ở [status.md](../status.md), mục 81: ghi "1 × 1 (cup)".

## 4. Florua, clorua hiện "0 / … · 0%"

![Florua 0%](2026-11-30-fluoride-chloride-zero.png)

Thư viện món không có số liệu hai chất này. Nên ghi "chưa có số liệu" thay cho 0%.

**Đã xong** ở [status.md](../status.md), mục 90 ([đặc tả](../specs/later-batch-1.md)). Áp cho mọi chất có số liệu ở dưới 5% số món: crom, florua, clorua, iốt, molypden, biotin (và bo, niken, vanadi, tổng nước, vốn không hiện ở danh sách).

## 5. Hiệu năng khi dữ liệu lớn

- Lần đầu chuyển tab có một khung tới 41 ms.
- Mỗi lần lùi ngày ở Hôm nay, Nhật ký có 1–2 khung 11–15 ms.

- Gõ tìm món có khung chậm (mục P2-5 của [rà soát 02/12/2026](../quality-review-2026-12-02.md)). Cần đo bằng bản profile trên máy; S24 chỉ cài bản prod nên phải đo trên máy khác.

Số đo: `docs/perf/2026-11-30-s24-big-data.json`. Từ PR #126 các tab giữ trạng thái khi đổi qua lại (dựng lần đầu khi mở), nên đo lại trước khi sửa.

## 6. Đường bổ sung từ thực phẩm bổ sung theo bữa

Đợt sửa lỗi 1 chỉ cộng đường từ thực phẩm bổ sung vào tổng trong ngày. Muốn tính cả vào giới hạn 10 g mỗi bữa thì cần quy tắc gán lần uống vào bữa theo giờ. Nguồn không nói rõ cách gán, nên chủ dự án quyết trước.

**Không làm** (chủ dự án quyết 03/12/2026).

Giới hạn đường bổ sung theo ngày: **không thêm** (chủ dự án quyết 03/12/2026). Lý do: Dietary Guidelines 2025–2030 chỉ có giới hạn 10 g mỗi bữa, không có mức theo ngày. Tổng đường bổ sung trong ngày (món ăn và bổ sung) đã hiện ở thẻ Đường bổ sung, không kèm cảnh báo.

## 7. Chuẩn bị phát hành (mục P3 của rà soát 02/12/2026)

Từ [rà soát chất lượng kỹ thuật](../quality-review-2026-12-02.md), mục P3. Chủ dự án chuyển vào danh sách này ngày 03/12/2026; quyết từng việc trước khi làm.

- **Máy Android 32-bit:** app chỉ đóng gói `arm64-v8a`, `minSdk = 28` (do khóa CSDL cần `setUnlockedDeviceRequired`), và tắt `lint.checkReleaseBuilds`. Cần chọn: giữ chỉ arm64, thêm `armeabi-v7a` (APK tách theo ABI) hay phát hành AAB.
- **Dung lượng APK:** bản prod arm64 đo ngày 30/11/2026 là 102,6 MB, bản dựng ngày 03/12/2026 là 98,1 MB; `release.yml` chặn ở 105 MB. Phần lớn là hai CSDL tài sản (thư viện DSLD khoảng 24 MB nén, thư viện món khoảng 17 MB) và thư viện native (ML Kit, `mobile_scanner`, `sqlite3mc`). Cần cách giảm trước khi thêm tài sản.
- **iOS:** chưa có `app/ios/` và `packages/platform_bridge/ios/` (Keychain, thư mục dữ liệu, nhắc giờ, lưu và chọn tệp).
- **ML Kit:** rà việc các gói `google_mlkit_*` gửi dữ liệu sử dụng, so với cam kết không thu thập dữ liệu trong chính sách quyền riêng tư. **Đã xong:** chính sách quyền riêng tư mục 6 khai số liệu kỹ thuật ML Kit gửi về Google (02/12/2026); bản prod không có SDK phân tích khác ([status.md](../status.md), mục 244).
- **Khóa ký và OAuth:** tạo khóa tải lên, GitHub secrets, Android OAuth client cho SHA-1 mới. Bản đang cài ký bằng khóa debug, nên phải tạo tệp sao lưu, gỡ, cài bản mới, khôi phục. Chủ dự án tự làm; các bước ở [status.md](../status.md), việc 27.
