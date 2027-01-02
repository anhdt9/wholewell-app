# Đặc tả: Gọn màn Hôm nay: cảnh báo, năng lượng, tỷ lệ đạm béo carb, đường bổ sung

Trạng thái: Đã duyệt (chủ dự án duyệt 30/11/2026)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/today-warnings-and-energy.md](../design/today-warnings-and-energy.md)
Thứ tự MVP: status.md, mục 70. Góp ý và quyết định của chủ dự án ngày 30/11/2026, sau khi xem bản dev với 2 năm dữ liệu giả lập.

## Mục tiêu

Màn Hôm nay khó đọc khi dữ liệu nhiều, có sáu chỗ:
- thẻ vượt giới hạn an toàn liệt kê một chất tới 3 lần;
- thẻ Lưu ý lịch lặp cùng một câu nhiều lần;
- vòng năng lượng trông y như nhau dù nạp bằng hay gấp ba mục tiêu;
- ba thanh đạm, béo, bột đường khó hiểu;
- thẻ đường bổ sung chỉ nói về một bữa;
- dòng chú thích dưới "Vitamin và khoáng chất" thừa;
- thẻ Nước uống nằm sâu dưới màn và có nút "+{ml} ml" dễ chạm nhầm;
- đang xem ngày khác, muốn về hôm nay phải bấm › nhiều lần.

Sau thay đổi, người dùng đọc nhanh được:
- chất nào vượt giới hạn hôm nay;
- mỗi lưu ý lịch một lần;
- năng lượng đã quá mục tiêu hay chưa;
- năng lượng đến từ đâu.

## Người dùng và tình huống

- Người dùng có nhiều bổ sung theo lịch (vd. 10–12 lịch mỗi ngày), mở Hôm nay buổi tối. Trong ảnh chụp S24 ngày 30/11/2026, thẻ vượt giới hạn có 13 dòng và thẻ lưu ý có 8 dòng, trong đó 6 dòng giống hệt nhau.
- Người dùng ăn nhiều hơn mục tiêu calo nhưng vòng năng lượng chỉ đầy, không khác lúc vừa đủ.
- Chủ dự án thấy khó hiểu ở hai chỗ: ba thanh tỷ lệ, và dòng cảnh báo đường bổ sung chỉ nêu một bữa.

## Quyết định của chủ dự án (30/11/2026)

1. **Thẻ vượt giới hạn ở Hôm nay** chỉ hiện tổng của từng vi chất **trong ngày đang xem**. Vi chất nào vượt thì có một dòng. Thẻ không hiện cờ trung bình 7 ngày và cờ theo lịch.
2. **Tỷ lệ năng lượng:** một thanh chồng.
3. **Phần vượt mục tiêu năng lượng:** dùng màu cảnh báo, tức tông hổ phách `warning*` như thẻ vượt giới hạn, không dùng đỏ `error`.
4. **Tên nhóm carbohydrate:** "Carb", thay cho "bột đường".
5. **Đường bổ sung:** giữ giới hạn 10 g mỗi bữa theo nguồn, chỉ đổi cách hiện.
6. **Dòng chú thích dưới "Vitamin và khoáng chất":** bỏ. Giữ nhãn "(ước tính)" cạnh tên chất.
7. **Thẻ Nước uống:** bỏ nút thêm nhanh "+{ml} ml". Chuyển thẻ lên ngay dưới thẻ Lưu ý lịch, trên thẻ Lần uống tới.
8. **Về hôm nay:** đang xem ngày khác, chạm tiêu đề "Hôm nay" ở đầu màn thì về ngay ngày hôm nay.
9. **Danh sách vi chất:** bỏ đường kẻ ngang giữa các chất.

## Ràng buộc

- **Phạm vi:** áp dụng các quy tắc trong AGENTS.md; chỉ đổi cách hiện.
- **Không đổi:**
  - cách engine tính cờ, ngưỡng và phạm vi tính (mọi nguồn, chỉ bổ sung, dạng tổng hợp);
  - quy tắc lịch và giới hạn đường bổ sung;
  - `health_engine`, `tools/*.py`, fixtures.
- **Nguyên tắc thiết kế:**
  - không dùng màu đỏ cho việc ăn nhiều hay ít calo;
  - không chỉ dùng màu để truyền nghĩa;
  - không phán xét.
- **Màu hổ phách:** quyết định 3 mở rộng màu này ra ngoài cảnh báo giới hạn an toàn, cho phần vượt mục tiêu năng lượng. Sửa dòng tương ứng ở `docs/design/visual-refresh.md`.
- **Chữ:** chữ mới vào ARB; không viết tắt chuẩn trên giao diện.

## Nguồn

Không thêm số hay quy tắc mới:
- Cờ vượt giới hạn giữ nguồn hiện có (NASEM, qua gói dữ liệu).
- Đường bổ sung giữ 10 g mỗi bữa (Dietary Guidelines 2025–2030).
- Mục tiêu calo giữ EER (NASEM 2023). Khoảng tỷ lệ giữ AMDR (NASEM).

## Thiết kế kỹ thuật

### 1. Thẻ vượt giới hạn an toàn: tổng hôm nay, mỗi chất một dòng

- **Nguồn cờ:** thẻ ở Hôm nay chỉ dùng cờ `UlFlagKind.daily` của `DailyReport` của ngày đang xem. Engine vốn trả mỗi chất tối đa một cờ loại này.
- **Bỏ khỏi thẻ:**
  - cờ `sevenDayAverage`;
  - cờ `schedule` mà `TodayViewModel.ulFlags` đang gộp vào.

  Hai loại cờ này vẫn hiện ở chỗ cũ:
  - Chi tiết chất, tab 7 ngày;
  - Bảng cảnh báo sau khi ghi;
  - Bảng cảnh báo lịch khi lưu lịch;
  - nhãn "Lịch vượt giới hạn" ở tab Bổ sung.
- **Thứ tự:** sắp các chất theo % vượt giảm dần.
- **Mỗi dòng:** "{Chất}: {lượng} / {giới hạn} {đơn vị}, {phạm vi} · Vượt {x} ({p}%)". Không còn đoạn "(trung bình {n} ngày)".
- **Chạm một dòng:** mở Chi tiết chất của chất đó.
- **`tipRule`:** thẻ "Bạn có biết" ẩn khi có cờ vượt; điều kiện này tính theo danh sách cờ mới.
- **Lời nhắc theo lịch:** cờ theo lịch không còn ở Hôm nay. Thẻ "Lần uống tới" và tab Bổ sung vẫn có nhãn "Lịch vượt giới hạn" như hiện tại.

### 2. Thẻ Lưu ý lịch: mỗi lưu ý một lần, xem trước một mục

- **Gộp:**
  - `ScheduleSafetyUseCase` thêm hàm gộp `ScheduleNotice` theo `ruleId`, mỗi quy tắc một mục;
  - mỗi mục giữ câu lưu ý và giờ của các lịch liên quan (tăng dần, không lặp);
  - thứ tự mục theo thứ tự quy tắc trong gói dữ liệu.
- **"Đã hiểu"** nhớ theo loại lưu ý, không mở lại thẻ khi lịch đổi (đổi 02/01/2027, xem [alerts-improve-1](alerts-improve-1.md), mục D; trước đó dùng chữ ký cả bộ).
- **Xem trước:**
  - thẻ hiện mục đầu tiên;
  - từ 2 mục trở lên thì có nút "Xem thêm {n} lưu ý" / "Thu gọn";
  - trạng thái mở rộng chỉ giữ trong phiên.
- **"Đã hiểu":** giữ như cũ, thu gọn thẻ thành dòng "Lưu ý lịch ({n})", chạm để mở.

### 3. Vòng năng lượng khi vượt mục tiêu

- `EnergyArcGauge` nhận tỷ lệ chưa chặn.
  - **Tới 100%:** như hiện tại.
  - **Trên 100%:**
    - vòng chính đầy;
    - phần vượt vẽ chồng từ đầu cung bằng tông cảnh báo (`WholeWellColors.warningBorder`), dài theo phần vượt, tối đa thêm một vòng (từ 200% trở lên thì đầy);
    - dưới "/ {mục tiêu} kcal" thêm dòng "Hơn mục tiêu {x} kcal" màu `onWarningContainer`, để không chỉ dùng màu.
- **Ẩn số calo:** thẻ ẩn như cũ. **Không có mục tiêu calo:** không đổi.
- **Trình đọc màn hình:** thêm "hơn mục tiêu {x} kilocalo".

### 4. Tỷ lệ đạm, béo, carb: một thanh chồng

- **Thanh:** thay ba thanh khoảng (`TargetRangeBar`) ở Hôm nay bằng một thanh chồng "Năng lượng đến từ".
  - Ba đoạn đạm, béo, carb dài theo % năng lượng của mỗi nhóm, cộng lại 100%. Ngày có rượu, bia có thêm đoạn Cồn, bốn đoạn cộng lại 100% (27/12/2026, [ruou-bia-nang-luong](ruou-bia-nang-luong.md)).
  - Số lấy từ `DailyReport`, không tính lại.
  - Thanh vẽ theo số chưa làm tròn.
- **Dòng dưới thanh:** mỗi nhóm một dòng "{Nhóm} {x}% · khoảng {a}–{b}% · {trong khoảng | thấp hơn khoảng | cao hơn khoảng}".
  - Ngoài khoảng: thêm biểu tượng nhỏ, chữ trung tính.
  - Ba đoạn khác màu và khác mật độ, có chú thích.
- **Chưa có món:** giữ trạng thái trống hiện tại.
- **`TargetRangeBar`:** không còn chỗ dùng thì xóa khỏi `design_system`.
- **Đổi tên "bột đường" thành "Carb"** ở mọi chuỗi giao diện trong ARB: Hôm nay, Chi tiết, Hồ sơ, Nguồn số liệu và mọi chỗ khác. Tên mã (`carbohydrate`) giữ nguyên.

### 5. Đường bổ sung: giữ giới hạn theo bữa, đổi cách hiện

- **Dòng chính:** tổng đường bổ sung trong ngày, "{x} g hôm nay · ~{p}%", như số hiện tại.
- **Dòng cảnh báo:** khi có bữa vượt 10 g, một dòng gom mọi bữa vượt: "Vượt 10 g mỗi bữa: {bữa} {g} g, {bữa} {g} g". Dùng tên bữa và lượng của bữa; bữa xếp theo giờ.
- **Màu thẻ:** giữ quy tắc hiện tại (tông cảnh báo khi có bữa vượt).
- **Phản hồi sau khi ghi:** không đổi.

### 6. Bỏ dòng chú thích dưới tiêu đề vi chất

- Bỏ dòng "% so với mức khuyến nghị hằng ngày. "ước tính" là chất chưa có mức khuyến nghị chính thức." ở Hôm nay:
  - chuỗi `nutrientsSubtitle`;
  - bản cho chế độ thận trọng, `nutrientsSubtitleCaution`.

  Xóa hai chuỗi khỏi ARB nếu không còn chỗ dùng.
- Nhãn "(ước tính)" cạnh tên chất giữ nguyên. Câu giải thích vẫn ở Chi tiết chất (`nutrientEstimateNote`).

### 7. Thẻ Nước uống: bỏ nút thêm nhanh, chuyển lên trên

- **Bỏ nút "+{ml} ml":**
  - bỏ khỏi thẻ, cùng thông báo nhỏ "Đã ghi {ml} ml nước · Hoàn tác" của nút;
  - bỏ hàm thêm nhanh ở `TodayViewModel`, cùng chuỗi ARB không còn dùng;
  - `lastWaterMl` của journal giữ nguyên, vì màn Ghi nước còn dùng.
- **Ghi nước:**
  - chạm thẻ: mở màn Ghi nước như hiện tại;
  - hoặc dùng nút Ghi → Nước.
  - Cả hai cách trong 3 lần chạm (chạm thẻ → chọn lượng → Lưu).
- **Vị trí thẻ trong danh sách Hôm nay:**
  - sau thẻ vượt giới hạn, dòng thận trọng, thẻ xóa bản Drive đang chờ, thẻ Lưu ý lịch và thẻ tuổi tự cập nhật (nếu có);
  - trước thẻ Lần uống tới.

  Xem ngày cũ thì không có thẻ Lần uống tới; thẻ Nước vẫn ở vị trí đó.
- **Nội dung thẻ:** giữ biểu tượng, "Nước uống", "Đã uống {ml} ml" / "Chưa ghi nước hôm nay". Cả thẻ là vùng chạm, cao từ 48 dp, có mũi tên › ở cuối để báo chạm được.
- **Làm mới:** giữ cách làm mới riêng của thẻ (`waterChanges`, PR 7a).

### 8. Chạm tiêu đề "Hôm nay" để về hôm nay

> Bỏ từ 01/12/2026 (chủ dự án duyệt [today-alerts-bell](today-alerts-bell.md)): tab Hôm nay và Nhật ký không còn chữ tiêu đề; về hôm nay bằng nút » ở ngoài cùng bên phải (từ 05/12/2026; trước đó là nhấn giữ ›), chạm lại tab Hôm nay, hoặc rời tab rồi quay lại.

- **Đang xem ngày khác:**
  - tiêu đề "Hôm nay" ở thanh trên của tab Hôm nay thành nút, vùng chạm từ 48 dp;
  - chạm thì gọi `ViewedDayRepository.setDay(hôm nay)`, qua `TodayViewModel.resetToToday` (đã có);
  - bộ chọn ngày và dữ liệu đổi về hôm nay;
  - tab Nhật ký cũng về hôm nay, vì hai tab dùng chung ngày đang xem.
- **Đang xem hôm nay:** tiêu đề không phải nút, chạm không làm gì.
- **Trình đọc màn hình:** khi là nút, nhãn "Hôm nay, nút, về ngày hôm nay".
- **Không có hoạt ảnh riêng:** dùng cách đổi ngày hiện có.

### 9. Danh sách vi chất: bỏ đường kẻ ngang

- **Bỏ `Divider`** giữa các dòng trong thẻ danh sách vi chất ở Hôm nay (`today_screen.dart`, trong `SurfaceCard` của danh sách).
- **Khoảng cách:** giữ khoảng cách hiện có của mỗi dòng (`_NutrientRow`). Nếu sau khi bỏ đường kẻ mà các dòng sát nhau, thêm khoảng trống `AppSpacing.xs` giữa các dòng.
- **Vùng chạm:** mỗi dòng vẫn từ 48 dp, chạm mở Chi tiết chất.

### Lỗi và biên

- **Xem ngày cũ:** thẻ vượt giới hạn hiện cờ trong ngày của ngày đó.
- **Không có cờ trong ngày:** không hiện thẻ, kể cả khi trung bình 7 ngày hay lịch đang vượt.
- **Lưu ý lịch chỉ một mục:** không có nút mở rộng.
- **Mục tiêu calo bằng 0 hoặc không có:** không vẽ phần vượt.
- **Tổng ba nhóm làm tròn ra 99% hay 101%:** thanh vẽ theo số chưa làm tròn.
- **Đường bổ sung, chỉ một bữa vượt:** dòng vẫn theo mẫu gom.

## Tiêu chí đạt

- [ ] Thẻ vượt giới hạn chỉ có cờ trong ngày: mỗi chất một dòng, sắp theo % vượt giảm dần.
- [ ] Thẻ vượt giới hạn không hiện dòng 7 ngày hay theo lịch. Có cờ 7 ngày hay theo lịch mà không có cờ trong ngày thì không có thẻ (test VM và test màn).
- [ ] Nhãn "Lịch vượt giới hạn" ở tab Bổ sung và Bảng cảnh báo lịch không đổi (giữ test cũ).
- [ ] Lưu ý lịch: mỗi quy tắc một mục kèm giờ liên quan. Bộ dữ liệu như ảnh 30/11 (6 câu canxi–sắt, 2 câu sắt–kẽm) còn 2 mục (test use case).
- [ ] Lưu ý lịch hiện 1 mục và nút "Xem thêm {n} lưu ý"; mở ra đủ mục, "Thu gọn" về 1 mục; chỉ một mục thì không có nút (test màn).
- [x] "Đã hiểu" thì loại lưu ý đó chỉ còn trong chuông, kể cả khi lịch đổi (đổi 02/01/2027).
- [ ] Vòng năng lượng ở 150%: có vòng thứ hai 50% tông cảnh báo và dòng "Hơn mục tiêu {x} kcal". Ở 100% không có. Bật ẩn số calo thì không hiện (test widget, golden).
- [ ] Tỷ lệ: một thanh chồng ba đoạn đúng % (test widget, golden).
- [ ] Mỗi dòng tỷ lệ ghi khoảng và "trong khoảng / thấp hơn khoảng / cao hơn khoảng" đúng theo `DailyReport` (test).
- [ ] Trình đọc màn hình đọc đủ ba nhóm của thanh tỷ lệ (test trợ năng).
- [ ] Không còn chữ "bột đường" trong ARB; giao diện dùng "Carb" (test kiểm ARB).
- [ ] Đường bổ sung: hai bữa vượt thì có một dòng gom cả hai bữa. Không bữa nào vượt thì không có dòng (test màn).
- [ ] Hôm nay không còn dòng chú thích vi chất, ở cả chế độ thường và thận trọng. Chi tiết của chất ước tính vẫn có câu giải thích (test màn).
- [ ] Thẻ Nước không còn nút "+{ml} ml". Chạm thẻ mở Ghi nước. Thẻ nằm ngay trước thẻ Lần uống tới và sau thẻ Lưu ý lịch (test màn theo thứ tự). Ghi nước ở màn Ghi nước vẫn cập nhật thẻ (giữ test cũ).
- [ ] Đang xem ngày khác: chạm tiêu đề "Hôm nay" thì về hôm nay, bộ chọn ngày ghi "Hôm nay, {ngày}". Đang xem hôm nay: tiêu đề không phải nút (test màn, test trợ năng).
- [ ] Thẻ danh sách vi chất ở Hôm nay không còn đường kẻ giữa các dòng (test màn: không có `Divider` trong thẻ; golden).
- [ ] Kết quả engine không đổi: fixtures và test engine giữ nguyên.

## Ngoài phạm vi

- Đổi cách tính cờ hay thêm giới hạn đường bổ sung theo ngày.
- Bảng cảnh báo sau khi ghi, Bảng cảnh báo lịch, Chi tiết chất (trừ đổi tên "Carb").
- Chạm tiêu đề "Nhật ký" để về hôm nay: chưa làm, có thể thêm sau nếu chủ dự án muốn.
- Khẩu phần "1 1 (cup)" và florua/clorua "0%" (status.md, mục 69): làm ở đặc tả riêng.

## Câu hỏi còn mở

Không còn. Các câu trước đã có quyết định ở mục "Quyết định của chủ dự án".
