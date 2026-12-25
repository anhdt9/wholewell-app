# Đặc tả: Xuất báo cáo theo khoảng ngày

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/report-export.md](../design/report-export.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 11/12/2026 (mở rộng tính năng có sẵn, hướng 7/7); mục 207 trong [docs/status.md](../status.md).

## Mục tiêu

App đã có "Xuất dữ liệu" ra tệp `.json` (toàn bộ nhật ký, cho máy đọc). Người dùng chưa có tệp **người đọc được** để tự xem trên máy tính hay tự mang theo khi đi khám. Đặc tả này thêm **"Xuất báo cáo"**: chọn khoảng ngày (tối đa 30 ngày), app tạo tệp **CSV** (mở được bằng Excel, Google Sheets); người dùng tự chọn nơi lưu.

## Người dùng và tình huống

- **Trước buổi khám:** người dùng xuất 30 ngày, mở bằng bảng tính hoặc in ra để tự đưa bác sĩ xem mình đã uống những gì.
- **Người thích tự phân tích:** xuất CSV 30 ngày, mở bằng bảng tính.

## Ràng buộc

- **Người dùng tự xuất, tự chọn nơi lưu** qua bộ chọn tệp của hệ thống (`BackupFileService.saveStream`, Android SAF). App không gửi tệp đi đâu, không tự tải lên Drive, không có nút gửi email.
- **Tệp không mã hóa.** Trước khi lưu, app luôn cảnh báo như "Xuất dữ liệu" hiện có: ai có tệp đều đọc được dữ liệu sức khỏe trong đó. Không có tùy chọn bỏ qua cảnh báo.
- **Không nhận xét, không chẩn đoán.** Báo cáo chỉ có số, chuẩn so sánh, cờ vượt giới hạn đã có trong app và câu mô tả cách tính. Không có câu kiểu "thiếu vitamin D", "nên bổ sung".
- **Không có số liệu hay chuẩn mới**; số nào có trong báo cáo thì giống hệt số app đang hiện (cùng `dailyReport`, `averageReport`).
- **Chưa có số liệu thì để ô trống, không ghi 0** và không ghi "Không" ở cột vượt giới hạn (sửa 25/12/2026, kiểm toán dinh dưỡng D12; xem "Ô trống và số 0").
- **Chế độ thận trọng:** báo cáo có dòng nhắc chung như trong app; mục tiêu ghi "mức tham chiếu".
- **Tên tệp không chứa dữ liệu sức khỏe:** `wholewell-bao-cao-{từ ngày}-{tới ngày}.csv`.
- **Chính sách quyền riêng tư** trong app (`privacy_policy_text.dart`, mục 4) thêm dòng về xuất báo cáo; đổi phiên bản nội dung nếu quy trình đồng ý yêu cầu (kiểm ở bước code).
- **Không thêm phụ thuộc mới:** CSV viết bằng code của app.

## Nguồn

- Không có số liệu mới. Tên chuẩn trong báo cáo viết bằng lời thường như trong app ("mức khuyến nghị", "giới hạn an toàn"), kèm một dòng nguồn chung: NASEM, Dietary Guidelines 2025–2030, Physical Activity Guidelines (theo gói dữ liệu, có ngày tra).

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ.
- **Interface:**
  - **`ReportBuilder`** (mới, `app/lib/domain/`, hàm thuần, không I/O): nhận hồ sơ, gói, dữ liệu nhật ký của khoảng ngày; trả các dòng báo cáo; `CsvWriter` ghi ra chuỗi (UTF-8 có BOM để Excel đọc đúng tiếng Việt; dấu chấm thập phân, dấu phẩy ngăn cột).
  - **`ReportExportViewModel`**, màn `ReportExportScreen` ở `ui/me/` (Tôi → Quyền riêng tư, cạnh "Xuất dữ liệu", hoặc mục riêng theo thiết kế).
  - Ghi tệp bằng `BackupFileService.saveStream` có sẵn (ghi tệp tạm trong thư mục riêng của app, chép ra nơi người dùng chọn, xóa tệp tạm trong `finally`).
- **Nội dung CSV** (một tệp, nhiều phần, mỗi phần có dòng tiêu đề):
  1. **Thông tin:** khoảng ngày, ngày xuất, phiên bản gói dữ liệu, nhóm tham chiếu (tuổi, giới), chế độ thận trọng có hay không, dòng ghi chú nói ô trống nghĩa là gì. Không có tên người dùng (app không lưu tên).
  2. **Vi chất theo ngày:** ngày, chất, đơn vị, tổng mọi nguồn, từ thực phẩm, từ bổ sung, mục tiêu, % mục tiêu, ước tính, phần tính giới hạn, giới hạn, vượt (có, không, chưa rõ), chất tính giới hạn, đơn vị giới hạn. Đơn vị viết như trong app ("µg DFE"), không dùng mã của gói dữ liệu. Không có dòng "Tổng nước": mức này gồm cả nước trong thức ăn nên không so với nước đã uống ([đặc tả nước](water-reference.md)); ml đã uống ở phần 7.
  3. **Trung bình:** mỗi chất, đơn vị, trung bình các ngày có ghi (chia cho số ngày có ghi, như app), số ngày có ghi, số ngày vượt giới hạn, số ngày có số liệu của chất đó.
  4. **Năng lượng và đạm, béo, carb, chất xơ theo ngày**, kèm số món chưa rõ năng lượng và số món chưa rõ đạm, béo, carb như màn Hôm nay (theo tùy chọn "Hiện số calo": tắt thì không xuất số calo và số món chưa rõ năng lượng).
  5. **Lần uống bổ sung:** ngày giờ, sản phẩm, số khẩu phần, theo lịch hay ngoài lịch.
  6. **Món đã ghi:** ngày giờ, bữa, tên món, khẩu phần, ước tính hay không.
  7. **Nước:** ngày, tổng ml. **Buổi tập:** ngày, hoạt động, phút, mức gắng sức.
- **Ô trống và số 0** (phần 2–4):
  - Một chất **có số liệu** trong ngày khi ít nhất một món hoặc một lần uống ghi số của chất đó. Không mục nào ghi thì tổng, % mục tiêu, phần từ thực phẩm và phần tính giới hạn để trống.
  - **Từ bổ sung** ghi 0 khi các lần uống trong ngày không có chất này, vì lần uống đã ghi đủ thành phần. Chỉ để trống khi sản phẩm mới có lượng hợp chất để so giới hạn, chưa có lượng dinh dưỡng.
  - **Vượt giới hạn** ghi "Chưa rõ" khi có giới hạn mà không có số nào để so. Giới hạn chỉ tính từ bổ sung (magie) thì luôn so được.
  - **Đạm, béo, carb** của món đã đủ số mà không có dòng thì là 0. Năng lượng, đạm, béo, carb, chất xơ để trống khi không món hay lần uống nào trong ngày ghi số đó; hai cột đếm món để trống khi ngày đó không ghi món nào.
  - **Trung bình** để trống khi không ngày nào có số liệu của chất đó.
  - **Giới hạn đã biết:** thư viện món không lưu số 0 của vi chất, nên món mà USDA công bố đúng là 0 cũng để trống. Tổng đã có một phần thì vẫn ghi, dòng ghi chú ở đầu tệp nói rõ điều này.
- **Luồng xử lý:**
  1. Người dùng chọn khoảng ngày (mặc định 7 ngày tới hôm nay, tối đa 30 ngày).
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
- [ ] Ngày có một món chỉ ghi retinol và 1.500 ml nước: natri, năng lượng để trống, cột vượt của natri là "Chưa rõ", không có dòng "Tổng nước", phần Nước ghi 1.500 ml.
- [ ] Số 0 có thật (nguồn hay người dùng ghi 0 kcal, đạm của món đã đủ số) vẫn ghi 0.
- [ ] Ngày chỉ uống viên kẽm: phần từ món, năng lượng và số món chưa rõ để trống; kẽm vẫn có tổng.
- [ ] Không có mã đơn vị của gói dữ liệu (`ug_DFE`) trong tệp.
- [ ] Không chọn được khoảng hơn 30 ngày.
- [ ] Luôn có cảnh báo tệp không mã hóa trước bộ chọn tệp.
- [ ] Hủy bộ chọn tệp: không có tệp tạm còn lại trong thư mục của app.
- [ ] CSV mở bằng Excel hiện đúng tiếng Việt (có BOM); tên có dấu phẩy và ngoặc kép không làm lệch cột (test đọc lại CSV).
- [ ] Tên sản phẩm "=1+1" được ghi thành "'=1+1".
- [ ] Tắt "Hiện số calo": tệp không có số calo, không có cột số món chưa rõ năng lượng.
- [ ] Chế độ thận trọng: tệp có dòng nhắc chung, mục tiêu ghi "mức tham chiếu".
- [ ] Không có chuỗi nhận xét hay khuyên trong báo cáo (test kiểm chuỗi).
- [ ] Tên tệp không chứa tên chất, tên sản phẩm.
- [ ] Chính sách quyền riêng tư trong app có dòng về xuất báo cáo.

## Ngoài phạm vi

- Gửi tệp qua email, ứng dụng nhắn tin, bảng chia sẻ của hệ thống (chỉ "lưu tệp").
- Tệp PDF (chủ dự án chốt chỉ làm CSV); mẫu báo cáo theo yêu cầu của cơ sở y tế.
- Khoảng hơn 30 ngày.
- Mã hóa tệp báo cáo bằng mật khẩu.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 11/12/2026, chốt theo đề xuất:

1. **Định dạng:** chỉ CSV; không làm PDF (chủ dự án chốt "chỉ làm CSV").
2. **Dấu thập phân:** dấu chấm thập phân, dấu phẩy ngăn cột; màn xuất có một dòng hướng dẫn cho Excel tiếng Việt.
3. **Số calo khi tắt "Hiện số calo":** không xuất.
4. **Bảng chia sẻ của hệ thống:** không có trong lần này; chỉ lưu tệp.
