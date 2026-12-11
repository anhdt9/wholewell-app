# Đặc tả: Xuất báo cáo theo khoảng ngày

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/report-export.md](../design/report-export.md) (chưa viết)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 7/7); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

App đã có "Xuất dữ liệu" ra tệp `.json` (toàn bộ nhật ký, cho máy đọc). Người dùng chưa có tệp **người đọc được** để tự xem trên máy tính hay tự mang theo khi đi khám. Đặc tả này thêm **"Xuất báo cáo"**: chọn khoảng ngày (tối đa 30 ngày), app tạo tệp **CSV** (mở được bằng Excel, Google Sheets) và, nếu chủ dự án chọn, tệp **PDF** gồm bảng tổng hợp; người dùng tự chọn nơi lưu.

## Người dùng và tình huống

- **Trước buổi khám:** người dùng xuất 30 ngày, mở PDF trên điện thoại hoặc in ra để tự đưa bác sĩ xem mình đã uống những gì.
- **Người thích tự phân tích:** xuất CSV 30 ngày, mở bằng bảng tính.

## Ràng buộc

- **Người dùng tự xuất, tự chọn nơi lưu** qua bộ chọn tệp của hệ thống (`BackupFileService.saveStream`, Android SAF). App không gửi tệp đi đâu, không tự tải lên Drive, không có nút gửi email.
- **Tệp không mã hóa.** Trước khi lưu, app luôn cảnh báo như "Xuất dữ liệu" hiện có: ai có tệp đều đọc được dữ liệu sức khỏe trong đó. Không có tùy chọn bỏ qua cảnh báo.
- **Không nhận xét, không chẩn đoán.** Báo cáo chỉ có số, chuẩn so sánh, cờ vượt giới hạn đã có trong app và câu mô tả cách tính. Không có câu kiểu "thiếu vitamin D", "nên bổ sung".
- **Không có số liệu hay chuẩn mới**; số trong báo cáo giống hệt số app đang hiện (cùng `dailyReport`, `averageReport`).
- **Chế độ thận trọng:** báo cáo có dòng nhắc chung như trong app; mục tiêu ghi "mức tham chiếu".
- **Tên tệp không chứa dữ liệu sức khỏe:** `wholewell-bao-cao-{từ ngày}-{tới ngày}.csv`.
- **Chính sách quyền riêng tư** trong app (`privacy_policy_text.dart`, mục 4) thêm dòng về xuất báo cáo; đổi phiên bản nội dung nếu quy trình đồng ý yêu cầu (kiểm ở bước code).
- **Thư viện PDF (nếu làm PDF):** gói Dart thuần, giấy phép cho phép dùng trong app có quảng cáo (ví dụ `pdf`, Apache 2.0), không gọi mạng; nhúng font tiếng Việt có giấy phép OFL. Cần chủ dự án duyệt thêm phụ thuộc (câu hỏi 1).

## Nguồn

- Không có số liệu mới. Tên chuẩn trong báo cáo viết bằng lời thường như trong app ("mức khuyến nghị", "giới hạn an toàn"), kèm một dòng nguồn chung: NASEM, Dietary Guidelines 2025–2030, Physical Activity Guidelines (theo gói dữ liệu, có ngày tra).

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ.
- **Interface:**
  - **`ReportBuilder`** (mới, `app/lib/domain/`, hàm thuần, không I/O): nhận hồ sơ, gói, dữ liệu nhật ký của khoảng ngày; trả các dòng báo cáo; `CsvWriter` ghi ra chuỗi (UTF-8 có BOM để Excel đọc đúng tiếng Việt; dấu phẩy thập phân hay dấu chấm theo câu hỏi 2).
  - **`ReportExportViewModel`**, màn `ReportExportScreen` ở `ui/me/` (Tôi → Quyền riêng tư, cạnh "Xuất dữ liệu", hoặc mục riêng theo thiết kế).
  - Ghi tệp bằng `BackupFileService.saveStream` có sẵn (ghi tệp tạm trong thư mục riêng của app, chép ra nơi người dùng chọn, xóa tệp tạm trong `finally`).
- **Nội dung CSV** (một tệp, nhiều phần, mỗi phần có dòng tiêu đề):
  1. **Thông tin:** khoảng ngày, ngày xuất, phiên bản gói dữ liệu, nhóm tham chiếu (tuổi, giới), chế độ thận trọng có hay không. Không có tên người dùng (app không lưu tên).
  2. **Vi chất theo ngày:** ngày, chất, tổng mọi nguồn, từ thực phẩm, từ bổ sung, mục tiêu, % mục tiêu, phần tính giới hạn, giới hạn, vượt (có/không).
  3. **Trung bình:** mỗi chất, trung bình các ngày có ghi, số ngày có ghi, số ngày vượt giới hạn.
  4. **Năng lượng và đạm, béo, bột đường theo ngày** (theo tùy chọn "Hiện số calo": tắt thì không xuất số calo, câu hỏi 3).
  5. **Lần uống bổ sung:** ngày giờ, sản phẩm, số khẩu phần, theo lịch hay ngoài lịch.
  6. **Món đã ghi:** ngày giờ, bữa, tên món, khẩu phần, ước tính hay không.
  7. **Nước:** ngày, tổng ml. **Buổi tập:** ngày, hoạt động, phút, mức gắng sức.
- **Nội dung PDF** (nếu làm): trang đầu là phần 1 và 3 (bảng trung bình, số ngày vượt), sau đó danh sách sản phẩm bổ sung đã uống kèm thành phần; không có biểu đồ trong lần này.
- **Luồng xử lý:**
  1. Người dùng chọn khoảng ngày (mặc định 7 ngày tới hôm nay, tối đa 30 ngày) và định dạng.
  2. Cảnh báo tệp không mã hóa; người dùng bấm "Tôi hiểu, xuất".
  3. Bộ chọn tệp của hệ thống; người dùng chọn nơi lưu.
  4. Báo "Đã lưu báo cáo" hoặc lỗi.
- **Lỗi và biên:**
  - **Người dùng hủy bộ chọn tệp:** không báo lỗi, xóa tệp tạm.
  - **Hết chỗ, lỗi ghi:** "Chưa lưu được báo cáo. Thử lại.", xóa tệp tạm.
  - **Khoảng không có ngày nào được ghi:** vẫn xuất phần thông tin và chuẩn, ghi "Không có ngày nào được ghi".
  - **Khoảng hơn 30 ngày:** bộ chọn ngày không cho chọn.
  - **Tên sản phẩm có dấu phẩy, xuống dòng, dấu ngoặc kép:** CSV đặt trong ngoặc kép đúng chuẩn RFC 4180.
  - **Ô bắt đầu bằng `=`, `+`, `-`, `@`** (tên sản phẩm người dùng nhập): thêm dấu `'` phía trước để bảng tính không chạy như công thức.

## Tiêu chí đạt

- [ ] Xuất 7 ngày có 3 ngày ghi: phần trung bình khớp `averageReport` (chia 3); số mỗi ngày khớp `dailyReport` của ngày đó.
- [ ] Cờ vượt trong báo cáo khớp cờ trong app cho cùng ngày.
- [ ] Không chọn được khoảng hơn 30 ngày.
- [ ] Luôn có cảnh báo tệp không mã hóa trước bộ chọn tệp.
- [ ] Hủy bộ chọn tệp: không có tệp tạm còn lại trong thư mục của app.
- [ ] CSV mở bằng Excel hiện đúng tiếng Việt (có BOM); tên có dấu phẩy và ngoặc kép không làm lệch cột (test đọc lại CSV).
- [ ] Tên sản phẩm "=1+1" được ghi thành "'=1+1".
- [ ] Tắt "Hiện số calo": tệp không có số calo.
- [ ] Chế độ thận trọng: tệp có dòng nhắc chung, mục tiêu ghi "mức tham chiếu".
- [ ] Không có chuỗi nhận xét hay khuyên trong báo cáo (test kiểm chuỗi).
- [ ] Tên tệp không chứa tên chất, tên sản phẩm.
- [ ] Chính sách quyền riêng tư trong app có dòng về xuất báo cáo.

## Ngoài phạm vi

- Gửi tệp qua email, ứng dụng nhắn tin, bảng chia sẻ của hệ thống (chỉ "lưu tệp").
- Biểu đồ trong PDF; mẫu báo cáo theo yêu cầu của cơ sở y tế.
- Khoảng hơn 30 ngày.
- Mã hóa tệp báo cáo bằng mật khẩu.

## Câu hỏi còn mở

1. **Định dạng:** đề xuất làm **CSV trước** (không thêm phụ thuộc), PDF ở PR sau nếu anh muốn; PDF cần thêm gói `pdf` (Apache 2.0) và font tiếng Việt OFL, APK lớn thêm khoảng 0,5–1 MB (đo khi làm).
2. **Dấu thập phân trong CSV:** đề xuất dấu chấm và dấu phẩy ngăn cột (chuẩn chung, Google Sheets đọc đúng); Excel cài tiếng Việt có thể đọc lệch, nên màn xuất ghi một dòng hướng dẫn. Phương án khác: dấu chấm phẩy ngăn cột và dấu phẩy thập phân (hợp Excel tiếng Việt, khó cho công cụ khác).
3. **Số calo khi tắt "Hiện số calo":** đề xuất không xuất, cho khớp tùy chọn người dùng đã chọn.
4. **Có cho lưu thẳng vào bảng chia sẻ của hệ thống không:** đề xuất không trong lần này (giảm nguy cơ gửi nhầm dữ liệu sức khỏe).
