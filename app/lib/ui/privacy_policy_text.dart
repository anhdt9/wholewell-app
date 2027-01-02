/// Toàn văn Chính sách quyền riêng tư nhúng tĩnh trong app (khớp 100% với docs/privacy-policy.md).
const String kPrivacyPolicyMarkdown = r'''# Chính sách quyền riêng tư — WholeWell

Cập nhật lần cuối: 22/12/2026  
Nhà phát triển: Đặng Thế Anh  
Email liên hệ: wholewell.apps@gmail.com

## 1. Giới thiệu và phạm vi tham chiếu

WholeWell là ứng dụng hỗ trợ người dùng trưởng thành (từ 18 tuổi trở lên trong phiên bản hiện tại) tham chiếu lượng năng lượng, vi chất dinh dưỡng và vận động cá nhân so với các bộ chuẩn dinh dưỡng và vận động công khai của Hoa Kỳ (NASEM, NIH ODS, FDA, HHS, USDA).

WholeWell **không** phải thiết bị y tế, **không** chẩn đoán, **không** kê đơn, **không** gợi ý liều dùng và **không** thay thế tư vấn của bác sĩ hoặc dược sĩ.

## 2. Dữ liệu bạn nhập và mục đích xử lý

Ứng dụng chỉ xử lý những dữ liệu do chính bạn tự nguyện nhập vào trên thiết bị để thực hiện tính toán tham chiếu ngay trên máy:

- **Điều kiện & hồ sơ cơ thể:** số tuổi (tự động cộng 1 mỗi 12 tháng trên máy), giới tính sinh học, chiều cao, cân nặng, mức vận động, khung giờ thức/ngủ/bữa ăn và câu trả lời Có/Không về việc đang dùng thuốc theo chỉ định hoặc có bệnh mạn tính (chế độ thận trọng — ứng dụng **không** hỏi và **không** lưu tên bệnh hay tên thuốc).
- **Nhật ký ăn uống, nước uống & vận động:** món ăn, khẩu phần, lượng nước uống, buổi tập và thời điểm ghi nhận.
- **Thực phẩm bổ sung & lịch uống:** tên sản phẩm, thành phần dinh dưỡng đã được bạn xác nhận, số lượng hộp/hạn dùng, lịch uống và trạng thái đã uống/bỏ qua.
- **Kho dùng chung với người nhà (tùy chọn, mặc định tắt):** khi bạn bật tại `Tôi → Kho dùng chung` và người nhà đồng ý (ứng dụng lưu thời điểm bạn xác nhận), bạn nhập cho mỗi người nhà tên gọi, màu, tuổi, giới tính sinh học và câu trả lời có/không về dùng thuốc theo chỉ định hoặc bệnh mạn tính, cùng lịch uống và lịch sử uống của họ. Tuổi và giới tính chỉ dùng để báo khi lịch của người nhà vượt giới hạn an toàn; người dưới 18 tuổi, mang thai hoặc cho con bú chỉ được lưu tên, màu và thời điểm đồng ý. Lần uống của người nhà không tính vào số liệu của bạn. Xóa người nhà thì thông tin, thời gian biểu và lịch sử uống của người đó bị xóa khỏi máy.
- **Bằng chứng đồng ý:** loại đồng ý (`health_data`, `notifications`, `drive`), phiên bản nội dung và thời điểm bạn xác nhận đồng ý.

WholeWell **không** đọc dữ liệu từ Health Connect, Apple HealthKit, thiết bị đeo, danh bạ hay vị trí của bạn. Micro chỉ dùng khi bạn bấm nút micro cạnh ô tìm ở Ghi món để nói tên món: giọng nói được nhận dạng bằng bộ nhận dạng chạy trên máy của Android (không dùng dịch vụ nhận dạng qua mạng), chữ nhận được chỉ điền vào ô tìm; ứng dụng không ghi, không lưu âm thanh. Máy chưa có gói tiếng Việt cho bộ nhận dạng trên máy thì không có nút micro. Camera chỉ dùng khi bạn chủ động chọn quét mã vạch hoặc chụp ảnh nhãn sản phẩm bổ sung; hình ảnh được nhận dạng trực tiếp trên máy bằng ML Kit. Ảnh nhãn chỉ nằm tạm trong thư mục bộ nhớ đệm riêng của ứng dụng (không mã hóa) trong lúc bạn thêm sản phẩm; ứng dụng xóa ảnh khi bạn bỏ ảnh, khi lưu xong hoặc rời màn thêm sản phẩm, và dọn ảnh còn sót mỗi lần mở ứng dụng. Ứng dụng không lưu ảnh nhãn vào cơ sở dữ liệu hay bản sao lưu. Ứng dụng không dùng AI tạo sinh, và ảnh, chữ trên nhãn không được gửi ra khỏi thiết bị. Thành phần chỉ được lưu sau khi bạn kiểm tra, xác nhận từng dòng; mọi con số và cảnh báo do ứng dụng tính theo bộ chuẩn.

## 3. Lưu trữ mã hóa trên thiết bị

- Toàn bộ dữ liệu của bạn được lưu cục bộ trên thiết bị trong cơ sở dữ liệu SQLite mã hóa bằng SQLite3MultipleCiphers (ChaCha20).
- Khóa mã hóa riêng của cơ sở dữ liệu được tạo ngẫu nhiên trên máy và bảo vệ bởi kho khóa của hệ điều hành (Android Keystore yêu cầu thiết bị đã mở khóa).
- Ứng dụng tắt cơ chế sao lưu tự động của hệ điều hành (`allowBackup="false"`, chặn chuyển dữ liệu ngoài ý muốn) để tránh rò rỉ dữ liệu chưa kiểm soát.
- **Thông báo nhắc giờ trên màn hình khóa:** Khi bạn bật nhắc giờ, thông báo nhắc uống bổ sung hiện tên sản phẩm và lượng bạn đã đặt (ví dụ `"Vitamin C 500 mg · 1 viên"`), có thể nhìn thấy trên màn hình khóa; ứng dụng không hiển thị tên chất hay hàm lượng. Thông báo `"Có sản phẩm sắp hết"` hiện tên sản phẩm và số còn lại dự kiến. Thông báo `"Có hộp tới tháng hết hạn"` hiện tên sản phẩm và tháng hết hạn của hộp. Bạn có thể ẩn nội dung thông báo trên màn hình khóa bằng cài đặt của điện thoại, hoặc tắt nhắc giờ trong `Tôi → Nhắc giờ`. Nếu bạn dùng thời gian biểu uống nước, thông báo nhắc uống nước hiện giờ uống và lượng nước bạn đặt (ví dụ `"Đến giờ uống nước · 10:00"`, `"200 ml"`), không có tên sản phẩm hay chất nào. Nếu bạn dùng lịch tập có nhắc, thông báo nhắc tập hiện giờ tập, số hoạt động và tổng số phút (ví dụ `"Đến giờ tập · 18:00"`, `"2 hoạt động · 60 phút"`), không có tên lịch hay tên hoạt động. Khi bạn bật đọc to lời nhắc (mặc định tắt), ứng dụng chuyển giờ, tên sản phẩm (hoặc tên ngắn bạn đặt để đọc) và lượng cho bộ đọc có sẵn trên máy; người xung quanh có thể nghe thấy. Ứng dụng chỉ dùng giọng đã tải về máy, không dùng giọng cần mạng.
- **Nhật ký lỗi trên máy:** Khi ứng dụng gặp lỗi lập trình, ứng dụng ghi vào một tệp nhỏ trong thư mục riêng của ứng dụng (tối đa khoảng 512 KB, tự xoay vòng) giờ xảy ra, loại lỗi và vị trí trong mã nguồn. Tệp không chứa dữ liệu sức khỏe, nhật ký, tên sản phẩm hay hồ sơ, không được mã hóa, không vào bản sao lưu và không được gửi đi đâu. Bạn có thể tự lưu tệp này ra ở Tôi → Quyền riêng tư → Xuất nhật ký lỗi để gửi khi cần hỗ trợ; tệp được lưu chỉ có thêm phiên bản ứng dụng và phiên bản Android. Xóa toàn bộ dữ liệu thì tệp nhật ký lỗi trên máy cũng bị xóa.
- **Dữ liệu nhắc giờ ngoài cơ sở dữ liệu mã hóa:** Để nhắc đúng giờ cả khi máy vừa khởi động lại và chưa mở khóa, ứng dụng lưu riêng các giờ nhắc, mã lịch, ngày hiệu lực và ngày trong tuần ở bộ nhớ cài đặt của ứng dụng trên máy (không mã hóa, không gửi đi đâu). Để không nhắc lại một lần đã nhắc khi đổi múi giờ hay chỉnh giờ máy, phần này có thêm giờ và ngày của các lần đã nhắc hôm qua và hôm nay. Với thời gian biểu uống nước, phần này có thêm giờ uống, lượng nước mỗi lần, và những giờ đã đánh dấu trong ngày. Với lịch tập có nhắc, phần này có thêm giờ tập, số hoạt động, tổng số phút và những lịch đã đánh dấu trong ngày. Với widget lần uống trên màn hình chính Android, ứng dụng còn lưu bản chụp gồm ngày, cờ có lịch, các giờ uống, mã lịch và các lịch đã đánh dấu trong ngày, ngay cả khi tắt nhắc giờ. Chỉ khi màn hình chính có widget, bản chụp mới có thêm tên sản phẩm, số lượng uống và thành phần chất đã xác nhận (nhân theo lần uống) để hiển thị trên widget; gỡ widget cuối cùng thì phần này bị xóa. Bản chụp không chứa mã sản phẩm và không được gửi ra mạng. Phần nhắc giờ có thêm tên sản phẩm (cho nhắc giờ, báo sắp hết và nhắc hạn dùng) và tháng hết hạn của hộp; thông báo nhắc giờ không có tên chất hay liều lượng. Rút đồng ý hoặc xóa toàn bộ dữ liệu cũng xóa mọi phần ngoài cơ sở dữ liệu mã hóa này.
- WholeWell **không** vận hành máy chủ lưu trữ dữ liệu sức khỏe của bạn. Nhà phát triển không thể xem hay truy cập nhật ký của bạn.

## 4. Quyền của bạn (xem, sửa, xuất, rút đồng ý và xóa)

Theo quy định về bảo vệ dữ liệu cá nhân (bao gồm dữ liệu sức khỏe là dữ liệu cá nhân nhạy cảm), bạn toàn quyền kiểm soát dữ liệu của mình ngay trong ứng dụng:

- **Xem & sửa:** Xem và cập nhật thông tin cá nhân tại `Tôi → Hồ sơ`, hoặc chỉnh sửa từng mục nhật ký ăn, uống, vận động.
- **Xuất dữ liệu đọc được:** Xuất toàn bộ nhật ký sang tệp `.json` tại `Tôi → Quyền riêng tư → Xuất dữ liệu` (ứng dụng luôn cảnh báo trước vì tệp JSON không được mã hóa). Trong lúc bạn chọn nơi lưu, nội dung tệp nằm tạm trong thư mục bộ nhớ đệm riêng của ứng dụng; ứng dụng xóa tệp tạm ngay sau khi lưu xong hoặc bạn hủy, dọn tệp còn sót mỗi lần mở ứng dụng và khi bạn xóa toàn bộ dữ liệu.
- **Xuất báo cáo:** Xuất số liệu của một khoảng ngày (tối đa 30 ngày) sang tệp `.csv` tại `Tôi → Quyền riêng tư → Xuất báo cáo`, để mở bằng bảng tính. Tệp không có tên bạn nhưng có số liệu sức khỏe và không được mã hóa; ứng dụng cảnh báo trước mỗi lần xuất và xử lý tệp tạm như khi xuất dữ liệu.
- **Rút đồng ý & Xóa toàn bộ:** Rút đồng ý xử lý dữ liệu hoặc xóa toàn bộ dữ liệu bất cứ lúc nào tại `Tôi → Quyền riêng tư`. Thao tác này xóa ngay khóa mã hóa và mọi tệp dữ liệu trên thiết bị.

## 5. Sao lưu tùy chọn (tệp mã hóa và Google Drive)

- **Sao lưu tệp mã hóa (`.wwbackup`):** Bạn có thể tự xuất tệp sao lưu được mã hóa bằng Argon2id + ChaCha20-Poly1305 thông qua khóa khôi phục 24 ký tự hoặc mật khẩu do chính bạn đặt. Ứng dụng không lưu khóa này.
- **Sao lưu Google Drive (`appDataFolder`, tùy chọn):** Chỉ kích hoạt sau khi bạn đọc giải thích và tự đánh dấu đồng ý riêng. WholeWell chỉ xin phạm vi quyền tối thiểu `https://www.googleapis.com/auth/drive.appdata` để lưu bản sao lưu đã mã hóa Argon2id vào thư mục ẩn riêng của ứng dụng trên Google Drive của bạn, giữ tối đa 3 bản gần nhất và không đọc các tệp khác trên Drive. Google và nhà phát triển không thể đọc nội dung bản sao lưu nếu không có mã khôi phục của bạn.
- Khi rút đồng ý hoặc xóa dữ liệu, bạn có thể chọn xóa cả bản sao lưu trên Google Drive; nếu lúc đó mất kết nối mạng, ứng dụng vẫn xóa ngay dữ liệu trên máy và chỉ lưu một dấu cờ kỹ thuật không chứa dữ liệu sức khỏe (kèm mã định danh tài khoản Google cần xóa, không có email) để thử xóa nốt bản trên Drive khi có mạng trở lại; ứng dụng chỉ xóa khi bạn đăng nhập đúng tài khoản đó, hoặc hỏi bạn xác nhận tài khoản trước khi xóa.

## 6. Không thu thập dữ liệu ngầm, không theo dõi, không quảng cáo

- Phiên bản hiện tại miễn phí hoàn toàn, **không** hiển thị quảng cáo và **không** nhúng SDK quảng cáo.
- Ứng dụng **không** nhúng SDK phân tích hành vi hay thu thập báo lỗi của bên thứ ba; thông số kỹ thuật tổng hợp (nếu có từ Google Play Console) không chứa bất kỳ dữ liệu sức khỏe hay nhật ký cá nhân nào.
- **Thư viện ML Kit của Google** (đọc mã vạch và chữ trên nhãn ngay trên máy; trình chụp nhãn chạy qua Google Play services): ảnh và chữ đọc được **không** được gửi tới Google. Theo Google, ML Kit gửi về Google số liệu kỹ thuật để chẩn đoán và thống kê sử dụng: thông tin thiết bị (hãng, đời máy, phiên bản hệ điều hành, bộ tăng tốc máy học), thông tin ứng dụng (tên gói, phiên bản), mã định danh cài đặt hoặc thiết bị, số đo hiệu năng (vd. độ trễ), cấu hình API (vd. định dạng và độ phân giải ảnh), kích thước dữ liệu vào và ra, phiên bản tính năng, loại sự kiện và mã lỗi. Các số liệu này không chứa dữ liệu sức khỏe hay nhật ký của bạn; ứng dụng không tắt được phần này. Nguồn: [ML Kit: Android data disclosure](https://developers.google.com/ml-kit/android-data-disclosure), [ML Kit terms](https://developers.google.com/ml-kit/terms) (Google cập nhật 14/05/2025, tra 02/12/2026).

## 7. Liên hệ

Nếu có câu hỏi hoặc yêu cầu liên quan đến quyền riêng tư và dữ liệu cá nhân trong ứng dụng WholeWell, vui lòng liên hệ:

- **Nhà phát triển:** Đặng Thế Anh
- **Email:** wholewell.apps@gmail.com
''';
