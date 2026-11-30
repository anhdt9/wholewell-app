# Đặc tả: Gọn cảnh báo ở Hôm nay, năng lượng khi vượt mục tiêu, tỷ lệ đạm béo bột đường

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/today-warnings-and-energy.md](../design/today-warnings-and-energy.md)
Thứ tự MVP: status.md, mục 69 (điều thấy khi dùng thử với 2 năm dữ liệu); yêu cầu của chủ dự án ngày 30/11/2026.

## Mục tiêu

Màn Hôm nay hiện ba thứ khó đọc khi dữ liệu nhiều:
- thẻ vượt giới hạn an toàn liệt kê một chất tới 3 lần;
- thẻ Lưu ý lịch lặp cùng một câu nhiều lần;
- vòng năng lượng trông y như nhau dù nạp bằng hay gấp ba mục tiêu;
- ba thanh đạm, béo, bột đường khó hiểu: không thấy thước 0–100%, không rõ "%" là phần năng lượng, ba màu riêng dễ bị hiểu là tốt/xấu.

Sau thay đổi, người dùng đọc được ngay mỗi chất một dòng, mỗi lưu ý một dòng, và thấy rõ khi năng lượng đã quá mục tiêu.

## Người dùng và tình huống

- Người dùng nhiều bổ sung theo lịch (vd. 10–12 lịch mỗi ngày) mở Hôm nay buổi tối, thấy thẻ vượt giới hạn và lưu ý lịch dài hơn một màn hình (ảnh chụp S24 ngày 30/11/2026: 13 dòng vượt giới hạn, 8 dòng lưu ý, trong đó 6 dòng giống hệt nhau).
- Người dùng ăn nhiều hơn mục tiêu calo nhưng vòng năng lượng chỉ đầy, không thấy khác lúc vừa đủ.
- Chủ dự án nhìn ba thanh đạm, béo, bột đường (ảnh 30/11) và thấy khó hiểu.

## Ràng buộc

- Quy tắc trong AGENTS.md. Chỉ đổi cách hiện; **không đổi** cách engine tính cờ vượt giới hạn, ngưỡng, phạm vi tính (mọi nguồn, chỉ bổ sung, dạng tổng hợp) hay quy tắc lịch. Không đổi `health_engine`, `tools/*.py`, fixtures.
- Nguyên tắc thiết kế (`docs/design/README.md`, `visual-refresh.md`): không màu đỏ cho ăn nhiều hay ít calo; màu hổ phách (`warning*`) chỉ dành cho cảnh báo giới hạn an toàn; không chỉ dùng màu để truyền nghĩa; không phán xét ("ăn quá nhiều", "tốt/xấu").
- Chữ mới vào ARB; không viết tắt chuẩn trên giao diện.

## Nguồn

Không thêm số hay quy tắc mới. Cờ vượt giới hạn giữ nguồn hiện có (NASEM, qua gói dữ liệu); quy tắc lịch giữ nguồn trong `build_pack.py`; mục tiêu calo giữ EER (NASEM 2023).

## Thiết kế kỹ thuật

### 1. Thẻ vượt giới hạn an toàn: mỗi chất một dòng

- **Dữ liệu vào:** như hiện tại, `TodayViewModel.ulFlags` = cờ của ngày (`daily`), cờ trung bình 7 ngày (`sevenDayAverage`) của `DailyReport`, cộng cờ theo lịch (`schedule`, chỉ khi xem hôm nay).
- **Gộp theo chất** (hàm thuần mới trong `app/lib/domain/`, vd. `ul_summary.dart`, có test):
  - nhóm cờ theo `nutrientId`;
  - mỗi chất giữ **một** cờ có lượng cao nhất (`amount`; cùng chất thì cùng giới hạn và cùng phạm vi, nên lượng cao nhất cũng là % vượt cao nhất);
  - bằng nhau thì ưu tiên `daily` → `schedule` → `sevenDayAverage`;
  - giữ kèm danh sách loại cờ còn lại của chất đó (để hiện "cũng vượt theo …" và để thẻ mở lại khi có loại cờ mới, như thiết kế cũ);
  - sắp các chất theo % vượt giảm dần.
- **Dòng hiện:** tên chất, lượng / giới hạn, cách tính của cờ được chọn ("hôm nay", "trung bình {n} ngày", "theo lịch mỗi ngày"), phạm vi tính, lượng vượt và %. Chi tiết đủ mọi loại cờ vẫn ở Chi tiết chất (không đổi).
- **Không đổi:** Bảng cảnh báo sau khi ghi, Bảng cảnh báo lịch, Chi tiết chất, nhãn "Lịch vượt giới hạn" ở tab Bổ sung.

### 2. Thẻ Lưu ý lịch: mỗi lưu ý một lần, xem trước một dòng

- **Gộp:** `ScheduleSafetyUseCase` thêm hàm gộp `ScheduleNotice` theo `ruleId` (mỗi quy tắc, tức mỗi cặp chất hay mỗi chất, một mục); mỗi mục giữ câu lưu ý và danh sách giờ lịch liên quan (sắp tăng dần, không lặp).
- **Chữ ký ẩn** (`signature`) giữ cách tính hiện tại trên danh sách chưa gộp, để "Đã hiểu" vẫn mở lại khi lịch đổi.
- **Xem trước và mở rộng:** thẻ hiện mục đầu tiên; có từ 2 mục trở lên thì thêm nút "Xem thêm {n} lưu ý" / "Thu gọn". Trạng thái mở rộng chỉ trong phiên (không lưu). "Đã hiểu" giữ như cũ: thu gọn thành một dòng "Lưu ý lịch ({n})", chạm để mở.
- Thứ tự mục: theo thứ tự quy tắc trong gói dữ liệu (như hiện tại).

### 3. Vòng năng lượng khi vượt mục tiêu

- `EnergyArcGauge` nhận tỷ lệ chưa chặn. Tới 100%: như hiện tại. Trên 100%:
  - vòng chính đầy, phần vượt vẽ thành vòng thứ hai chồng lên từ đầu cung, **màu trung tính khác** (đề xuất `colorScheme.tertiary` của bảng màu WholeWell, không phải đỏ, không phải hổ phách), dài theo phần vượt, tối đa thêm một vòng (≥ 200% thì đầy cả hai);
  - dưới số "/ {mục tiêu} kcal" thêm dòng chữ "Hơn mục tiêu {x} kcal" (không chỉ dùng màu).
- Ẩn số calo: thẻ năng lượng vẫn ẩn như cũ. Không có mục tiêu calo (vd. 18 tuổi): không đổi.
- Trình đọc màn hình: nhãn thêm "hơn mục tiêu {x} kilocalo".

### 4. Tỷ lệ đạm, béo, bột đường: một thanh chồng

- Thay ba thanh khoảng (`TargetRangeBar`) bằng **một thanh chồng** "Năng lượng đến từ": ba đoạn đạm, béo, bột đường, độ dài theo % năng lượng của mỗi nhóm (cộng lại 100%, số lấy từ `DailyReport` như hiện tại, không tính lại).
- Dưới thanh: mỗi nhóm một dòng "{Nhóm} {x}% · khoảng khuyến nghị {a}–{b}% · {trong khoảng | thấp hơn khoảng | cao hơn khoảng}". Ngoài khoảng thêm biểu tượng nhỏ (không chỉ dùng màu), màu chữ trung tính, không đỏ, không hổ phách.
- Ba đoạn phân biệt bằng màu của bảng màu hiện có kèm mật độ khác nhau và chú thích ngay dòng chữ (đúng quy tắc `LabeledProgress`: không chỉ dùng màu).
- Chưa có món nào: giữ trạng thái trống hiện tại (không vẽ thanh).
- Trình đọc màn hình: một nhãn cho cả thanh "Năng lượng đến từ: đạm 21%, béo 31%, bột đường 48%", và nhãn từng dòng.
- `TargetRangeBar` còn dùng ở chỗ khác thì giữ; không dùng nữa thì xóa khỏi `design_system`.

### 5. Bỏ dòng chú thích dưới tiêu đề vi chất

- Bỏ dòng "% so với mức khuyến nghị hằng ngày. "ước tính" là chất chưa có mức khuyến nghị chính thức." dưới tiêu đề "Vitamin và khoáng chất" ở Hôm nay (chuỗi `nutrientsSubtitle` và bản chế độ thận trọng `nutrientsSubtitleCaution`; xóa khỏi ARB nếu không còn chỗ dùng).
- Ý nghĩa "ước tính" vẫn có ở Chi tiết chất (`nutrientEstimateNote`); nhãn "(ước tính)" cạnh tên chất giữ nguyên.

### Lỗi và biên

- Chất có cờ của cả ngày và lịch với cùng lượng: chọn `daily` (thứ tự ưu tiên ở trên).
- Xem ngày cũ: không có cờ lịch; gộp trên cờ ngày và 7 ngày của ngày đó.
- Lưu ý lịch chỉ một mục: không có nút mở rộng.
- Mục tiêu calo bằng 0 hay không có: vòng không vẽ phần vượt.
- Tổng ba nhóm làm tròn ra 99% hay 101%: thanh vẽ theo số chưa làm tròn, chữ hiện số làm tròn như hiện tại.

## Tiêu chí đạt

- [ ] Hôm nay: mỗi chất vượt giới hạn hiện đúng một dòng, với lượng cao nhất trong các cờ của chất đó và đúng cách tính; các chất sắp theo % vượt giảm dần (test hàm gộp và test màn).
- [ ] Bằng lượng: ưu tiên hôm nay → theo lịch → trung bình 7 ngày (test).
- [ ] Thẻ mở lại sau "Đã hiểu" khi một chất có thêm loại cờ mới (giữ hành vi cũ; test).
- [ ] Lưu ý lịch: mỗi quy tắc một mục kèm giờ liên quan; bộ dữ liệu ảnh chụp 30/11 (6 câu canxi–sắt, 2 câu sắt–kẽm) còn 2 mục (test).
- [ ] Lưu ý lịch hiện 1 mục và nút "Xem thêm {n} lưu ý"; chạm mở đủ, "Thu gọn" về 1 mục; một mục thì không có nút (test màn).
- [ ] "Đã hiểu" thu gọn thành một dòng; lịch đổi thì mở lại (giữ test cũ).
- [ ] Vòng năng lượng: 150% vẽ vòng thứ hai 50% màu trung tính, có dòng "Hơn mục tiêu {x} kcal"; 100% không có; ẩn số calo không hiện (test widget, golden).
- [ ] Tỷ lệ: một thanh chồng ba đoạn đúng % (test widget, golden); dòng chữ ghi khoảng và "trong khoảng / thấp hơn khoảng / cao hơn khoảng" đúng với số của `DailyReport` (test); trình đọc màn hình đọc đủ ba nhóm (test trợ năng).
- [ ] Hôm nay không còn dòng chú thích dưới "Vitamin và khoáng chất", ở cả chế độ thường và thận trọng; Chi tiết chất của chất ước tính vẫn có câu giải thích (test màn).
- [ ] Không đổi kết quả engine: fixtures và test engine giữ nguyên.

## Ngoài phạm vi

- Đổi cách tính cờ (vd. lấy ngày cao nhất trong toàn bộ lịch sử): đổi nghĩa cảnh báo, xem câu hỏi 1.
- Bảng cảnh báo sau khi ghi, Bảng cảnh báo lịch, Chi tiết chất.
- Khẩu phần "1 1 (cup)", florua/clorua "0%" (mục 69): làm ở đặc tả riêng.

## Câu hỏi còn mở

1. **"Hàm lượng cao nhất trong lịch sử uống":** đặc tả này hiểu là lượng cao nhất trong các cờ đang có của chất (hôm nay, trung bình 7 ngày, theo lịch). Cách khác là ngày cao nhất trong toàn bộ nhật ký; không chọn vì khi đó cảnh báo không bao giờ tắt sau một ngày vượt, và giới hạn an toàn là lượng mỗi ngày. Chủ dự án xác nhận khi duyệt.
2. **Tỷ lệ đạm, béo, bột đường:** đề xuất thanh chồng; cách khác là giữ ba thanh nhưng thêm thước 0 / 50 / 100% và chữ "% năng lượng". Chủ dự án chọn khi duyệt.
3. **Màu phần vượt năng lượng:** đề xuất màu trung tính khác (tertiary) cộng dòng chữ, đúng nguyên tắc "không màu đỏ cho ăn nhiều". Nếu chủ dự án muốn màu cảnh báo (hổ phách hay đỏ) thì cần đổi nguyên tắc ở `visual-refresh.md` và `README.md` của thiết kế.
4. **Tên nhóm "bột đường":** chủ dự án muốn đổi thành "đường". Đề xuất "chất bột đường" (tên chuẩn, gồm cả tinh bột), vì "đường" sai nghĩa (carbohydrate gồm tinh bột, chất xơ) và dễ lẫn với thẻ "Đường bổ sung". Cách khác: "tinh bột và đường", "carb". Chờ chủ dự án chọn; đổi ở mọi chỗ trong ARB.
5. **Đường bổ sung theo ngày thay theo bữa:** chuẩn được dùng (Dietary Guidelines 2025–2030) chỉ có 10 g mỗi bữa; AGENTS.md ghi không có giới hạn theo ngày. Hướng đề xuất: giữ theo bữa, đổi cách hiện (tổng ngày nổi bật, gom các bữa vượt thành một dòng). Đổi sang giới hạn ngày cần chủ dự án đảo quyết định và chọn nguồn. Chờ chủ dự án chọn.
