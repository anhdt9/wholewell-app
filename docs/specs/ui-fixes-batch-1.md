# Đặc tả: Đợt sửa lỗi giao diện 1

Trạng thái: Đã duyệt (chủ dự án duyệt 30/11/2026; mục 5, 6 duyệt sau cùng ngày); mục 7 duyệt sau cùng ngày; mục 8 duyệt 01/12/2026  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/ui-fixes-batch-1.md](../design/ui-fixes-batch-1.md)
Thứ tự MVP: status.md, mục 71. Chủ dự án liệt kê lỗi khi dùng bản dev ngày 30/11/2026; mỗi lỗi một mục, thêm dần tới khi duyệt.

## Mục tiêu

Sửa triệt để các lỗi và chỗ khó dùng chủ dự án gặp khi dùng bản dev với 2 năm dữ liệu giả lập, trước khi làm tính năng mới.

## Người dùng và tình huống

- Người dùng có nhiều lịch uống bổ sung mỗi ngày mở các màn liên quan tới lịch và nhật ký.

## Ràng buộc

- Quy tắc trong AGENTS.md. Không đổi engine, quy tắc lịch, gói dữ liệu, fixtures. Mục 4 thêm cách nhập dữ liệu (đường bổ sung trong sản phẩm bổ sung) nhưng không thêm số hay quy tắc.
- Sửa widget dùng chung trong `design_system` thì chạy test và golden của package đó.
- Chữ mới vào ARB; chuỗi không còn dùng thì xóa.

## Nguồn

Không thêm số hay quy tắc.

## Thiết kế kỹ thuật

### 1. Lần uống hôm nay: bỏ lưu ý lịch

- **Hiện tại:** màn Lần uống hôm nay hiện lưu ý lịch dưới từng giờ (`TodayDosesViewModel.noticesByTime`, `SafetyNote` trong `today_doses_screen.dart`). Cùng một câu lặp ở nhiều giờ (ảnh chụp 30/11: 3 câu canxi–sắt và 1 câu sắt–kẽm chỉ trong giờ 07:15).
- **Sau:**
  - bỏ mọi lưu ý lịch khỏi màn này;
  - xóa `noticesByTime` và tham số `notices` của khối giờ.
- **Lưu ý lịch vẫn có ở:**
  - thẻ Lưu ý lịch ở Hôm nay (đã gộp, mỗi quy tắc một mục; PR #98);
  - Đặt lịch uống;
  - Chi tiết sản phẩm.
- Màn chỉ còn giờ, sản phẩm, trạng thái và nút đánh dấu.

### 2. Thanh thực phẩm/bổ sung của vi chất: bỏ khe hở, vạch mốc dài hơn thanh

- **Hiện tại** (`TwoSegmentProgressBar` trong `packages/design_system`, dùng ở danh sách vi chất của Hôm nay và ở Chi tiết chất):
  - giữa đoạn thực phẩm và đoạn bổ sung có khe hở 2 px;
  - khi tổng vượt mức khuyến nghị, vạch mốc 100% rộng 2 px, cao bằng thanh.

  Hai thứ trông giống nhau, nên người dùng tưởng thanh có nhiều đoạn (ảnh chụp 30/11: Vitamin C, Vitamin D, Vitamin K).
- **Sau:**
  - **Bỏ khe hở:** đoạn bổ sung nối liền đoạn thực phẩm, chỉ đổi màu.
  - **Vạch mốc dài hơn thanh,** nhô lên và xuống mỗi bên 3 px.
    - Widget cao thêm 6 px; thanh nằm giữa.
    - Vạch vẽ ngoài vùng cắt bo góc của thanh.
    - Màu vạch: `onSurface`, tương phản với nền thẻ và cả hai màu đoạn. Khi vượt giới hạn an toàn thì dùng màu `warningBorder` như hiện tại.
  - Thước đo, viền vượt giới hạn và nhãn trình đọc màn hình giữ nguyên.
- **Golden:** `design_system` và app có ảnh golden của thanh thì sinh lại bằng workflow CI chạy tay (`update_goldens`).

### 3. Thẻ Đường bổ sung: bỏ phần trăm năng lượng

- **Hiện tại:** "{x} g hôm nay · ~{p}%" (chuỗi `todaySugarTotal`, `today_screen.dart`).
  - "~0%" dễ đọc thành "-0%".
  - Không ghi đây là phần trăm của gì.
  - Chuẩn được dùng (Dietary Guidelines 2025–2030) chỉ có giới hạn 10 g mỗi bữa, không có mức theo % năng lượng; AGENTS.md cũng ghi không dùng giới hạn này. Vì vậy con số % không so được với mốc nào.
- **Sau:** chỉ hiện "{x} g hôm nay".
  - Chuỗi `todaySugarTotal` bỏ tham số `pct`.
  - `SugarCheck.percentEnergy` của engine giữ nguyên; giao diện không dùng nữa.
- **Giữ nguyên:** dòng gom bữa vượt 10 g, dòng "Chưa tính đường bổ sung của {n} món", màu thẻ.
- Thay chữ "{x} g hôm nay · ~{p}%" của thiết kế today-warnings-and-energy (PR #98), mục Đường bổ sung.

### 4. Đường bổ sung tính từ mọi nguồn, kể cả thực phẩm bổ sung

- **Hiện tại:**
  - engine (`sugarCheck`) cộng `addedSugar` của mọi mục trong ngày;
  - chỉ món ăn mang được dòng này: thư viện món, món nhập theo nhãn, món tự nhập;
  - thành phần sản phẩm bổ sung chỉ chọn được các chất trong gói dữ liệu, mà gói không có "đường bổ sung". Vì vậy đường trong kẹo dẻo, siro, bột vitamin không được cộng.
- **Sau:** thẻ Đường bổ sung ở Hôm nay là tổng đường bổ sung của mọi nguồn trong ngày (món ăn và thực phẩm bổ sung).
- **Dữ liệu:**
  - thành phần sản phẩm bổ sung cho phép mã chất `addedSugar`, đơn vị `g`, lượng trên một khẩu phần. Dòng đường của thư viện món đã dùng đúng mã này;
  - không thêm chất vào gói dữ liệu, không có mức khuyến nghị hay giới hạn riêng;
  - không đổi lược đồ CSDL: `IngredientDraft.nutrientId` và `labelUnit` đã là chuỗi.
- **Nhập:**
  - **Sửa thành phần** (`edit_ingredient_sheet.dart`): danh sách chọn chất thêm "Đường bổ sung", đơn vị cố định g, không có dạng.
  - **Đọc nhãn** (`supplement_label_parser.dart`) và **thư viện DSLD** (`dsld_ingredient_mapper.dart`, dùng cùng mẫu): nhận dòng "Added Sugars", "đường bổ sung" thành `addedSugar` (g).
    - Không nhận "Sugars", "Total Sugars": đó là tổng đường, không phải đường bổ sung.
    - Người dùng vẫn xác nhận từng dòng như hiện tại.
- **Tính:**
  - `doseLinesFromIngredients` tạo dòng `addedSugar` (nguồn bổ sung, lượng = nhãn × số khẩu phần), không qua bộ đổi đơn vị vi chất;
  - kiểm giới hạn an toàn, quy tắc lịch và danh sách vi chất bỏ qua dòng này (không có trong gói dữ liệu).
- **Giới hạn 10 g mỗi bữa:** vẫn chỉ xét món ăn theo bữa như engine hiện tại. Lần uống bổ sung không thuộc bữa nào nên chỉ cộng vào tổng trong ngày.
- **Hiển thị:**
  - Chi tiết sản phẩm và Sửa thành phần hiện dòng "Đường bổ sung · {x} g";
  - Nhật ký và Chi tiết chất không đổi.

### 5. Thanh vi chất vượt giới hạn an toàn: viền và chữ đỏ, vạch mốc luôn trắng

Chủ dự án yêu cầu ngày 30/11/2026, áp dụng cho danh sách vi chất ở Hôm nay và thanh ở Chi tiết chất.

- **Viền thanh và chữ số bên phải** (vd. "146/11 mg · 1326%") khi chất vượt giới hạn an toàn trong ngày:
  - đổi từ hổ phách (`warningBorder`, `onWarningContainer`) sang đỏ rực, vai trò màu mới `DsColors.danger` (sáng #C62828, tối #FF5449). Chủ dự án muốn đỏ như nền thẻ cảnh báo; đỏ đậm #93000A trên nền tối chỉ tương phản khoảng 2:1, nên chọn đỏ rực cùng tông đạt AA. `colorScheme.error` ở chế độ tối là hồng nhạt nên không dùng;
  - chữ vẫn đậm như hiện tại.
- **Vạch mốc mức khuyến nghị:** luôn màu trắng, kể cả khi vượt giới hạn.
  - Ở chế độ sáng, phần vạch nhô ra nằm trên nền thẻ trắng nên khó thấy. Vì vậy vạch có viền mảnh 1 px màu `onSurface` ở chế độ sáng; chế độ tối không cần.
- **Không đổi:**
  - thẻ "Vượt giới hạn an toàn" ở đầu Hôm nay;
  - nhãn "Vượt giới hạn an toàn" ở Chi tiết chất;
  - các bảng cảnh báo.

  Các phần này vẫn dùng tông hổ phách. Chủ dự án muốn đồng bộ sang đỏ thì làm ở việc sau.
- **Nguyên tắc thiết kế:** sửa `docs/design/visual-refresh.md`, ghi đỏ `error` được dùng cho viền và chữ của thanh vi chất vượt giới hạn an toàn. Vẫn không dùng đỏ cho calo hay mức thấp.

### 6. Thẻ "Vượt giới hạn an toàn" ở Hôm nay: một chất, chất vừa vượt gần nhất, màu đỏ

Chủ dự án yêu cầu ngày 30/11/2026, để thẻ không lặp với danh sách vi chất (mục 5 đã tô đỏ các chất vượt).

- **Một dòng duy nhất:** chất vượt giới hạn trong ngày đang xem mà **thời điểm bắt đầu vượt muộn nhất**, tức chất "vừa bị đánh dấu" gần nhất.
- **Thời điểm bắt đầu vượt** (hàm thuần mới trong `app/lib/domain/`, có test):
  - sắp các mục trong ngày theo giờ ghi;
  - gọi `checkUlDay` của engine trên từng phần đầu danh sách (mục 1, mục 1–2, …);
  - thời điểm của một chất là giờ của mục làm chất đó xuất hiện cờ lần đầu.

  Dùng đúng hàm của engine nên không tính lại giới hạn ở app.
- **Bằng giờ:** chọn chất có % vượt cao hơn.
- **Thứ tự đổi khi sửa nhật ký:** tính lại mỗi khi nhật ký trong ngày đổi.
- **Dòng hiện:**
  - "{Chất}: {lượng} / {giới hạn} {đơn vị} · Vượt {x} ({p}%)", chạm để mở Chi tiết chất;
  - mặc định coi là tính mọi nguồn, nên **không ghi "tính mọi nguồn"**;
  - chất có giới hạn **không** tính mọi nguồn vẫn ghi phạm vi: magie "chỉ tính từ thuốc, thực phẩm bổ sung"; niacin, vitamin E, axit folic "chỉ tính dạng tổng hợp". Lý do: nguyên tắc thiết kế yêu cầu cảnh báo nói rõ tính từ nguồn nào, và lượng hiện ra (vd. magie 457 mg) khác tổng ở danh sách (1790 mg).
- **Bố cục thẻ** (thiết kế lại, chủ dự án duyệt 30/11/2026; wireframe ở thiết kế, mục 6):
  - nền và viền như các thẻ khác, có vạch đỏ dọc 4 px ở cạnh trái;
  - tiêu đề "⚠ Vượt giới hạn an toàn" màu đỏ;
  - dòng chính gồm tên chất và lượng (lượng màu đỏ, đậm);
  - dòng phụ "Giới hạn {ul} · vượt {x} ({p}%)", chỉ cụm "vượt" màu đỏ;
  - dòng phạm vi (chỉ khi khác "mọi nguồn");
  - lời khuyên màu xám;
  - nút "Xem chi tiết ›" mở Chi tiết chất.
- **Các chất vượt khác:** vẫn tô đỏ trong danh sách vi chất (mục 5); thẻ không liệt kê lại.

### 7. Xem ngày khác hôm nay: chữ ngày mờ hơn, không có thẻ vượt giới hạn

Chủ dự án yêu cầu ngày 30/11/2026.

- **Thanh chọn ngày** (`_DaySwitcherPill`, `home_screen.dart`; dùng cho tab Hôm nay và Nhật ký):
  - khi ngày đang xem khác hôm nay, chữ ngày (vd. "28/11/2026", "Hôm qua, 29/11") dùng màu `onSurfaceVariant`, nét thường, thay cho màu chữ thường; hôm nay thì chữ đậm (700) (bổ sung 01/12/2026);
  - mũi tên ‹ › giữ như cũ;
  - nhãn trình đọc màn hình không đổi.
- **Thẻ "Vượt giới hạn an toàn"** ở Hôm nay chỉ hiện khi đang xem hôm nay; ngày khác thì không có thẻ.
  - Danh sách vi chất của ngày đó vẫn tô đỏ chất vượt (mục 5).
  - Thẻ "Bạn có biết" giữ điều kiện cũ (chỉ hôm nay, không có cờ vượt).

### 8. Lọc "Vượt giới hạn an toàn" ở danh sách vi chất

Chủ dự án yêu cầu ngày 30/11/2026.

- **Nút lọc:** thêm nút thứ tư "Vượt giới hạn an toàn", sau "Dưới mức khuyến nghị", trong hàng lọc của "Vitamin và khoáng chất" ở Hôm nay.
- **Lọc gì:** các chất có cờ vượt giới hạn **trong ngày đang xem**, tức cùng tập chất đang tô đỏ ở mục 5. Dùng `TodayViewModel.ulFlags`; không tính cờ 7 ngày hay theo lịch.
- **Không có chất nào vượt:** hiện chữ trống sẵn có ("Không có vi chất nào thuộc mục lọc này.").
- **Chế độ thận trọng:** cùng chữ "Vượt giới hạn an toàn" (không có bản thận trọng riêng).
- **Lựa chọn lọc:** giữ trong màn như các nút lọc khác (không lưu).

### Sửa thêm trong đợt (chủ dự án báo 30/11/2026, lỗi nhỏ)

- **Xem ngày khác hôm nay, thẻ vẫn ghi "hôm nay":** đổi thành chữ không có "hôm nay".
  - Thẻ Đường bổ sung: "{x} g".
  - Thẻ Nước: "Chưa ghi nước".
  - Tỷ lệ năng lượng: "Chưa ghi bữa ăn nào."
- **Mũi tên xem chi tiết:** nút "Xem chi tiết ›" của thẻ vượt giới hạn bỏ lề phải và dùng mũi tên cỡ 24, để mép phải thẳng hàng với mũi tên của các thẻ khác.

### Lỗi và biên

- Lịch có lưu ý: màn Lần uống hôm nay vẫn không có lưu ý, các màn khác không đổi.
- Thanh chỉ có một nguồn, hoặc tổng chưa tới mức khuyến nghị: không có vạch; chiều cao widget vẫn cộng 6 px để các dòng đều nhau.

## Tiêu chí đạt

- [ ] Màn Lần uống hôm nay không có `SafetyNote` hay câu lưu ý lịch, kể cả khi lịch có lưu ý canxi–sắt, sắt–kẽm (test màn).
- [ ] Thanh thực phẩm/bổ sung: đoạn bổ sung bắt đầu đúng chỗ đoạn thực phẩm kết thúc, không có khe hở. Vạch mốc cao hơn thanh 3 px mỗi bên. Không vượt mức khuyến nghị thì không có vạch (test widget của `design_system`, golden).
- [ ] Thẻ Đường bổ sung chỉ hiện "{x} g hôm nay", không có phần trăm (test màn: không còn "%" trong thẻ).
- [ ] Sản phẩm bổ sung có thành phần "Đường bổ sung 3 g": uống 2 khẩu phần thì tổng đường bổ sung hôm nay tăng 6 g. Dòng gom bữa vượt 10 g không tính lần uống này (test use case/màn).
- [ ] Chọn "Đường bổ sung" ở Sửa thành phần lưu `addedSugar`, đơn vị g (test màn).
- [ ] Đọc nhãn và DSLD nhận "Added Sugars 3 g" thành `addedSugar` 3 g. Không nhận "Total Sugars", "Sugars" (test parser/mapper).
- [ ] Kiểm giới hạn an toàn, quy tắc lịch, danh sách vi chất không lỗi khi sản phẩm có dòng `addedSugar` (test).
- [ ] Thanh vi chất vượt giới hạn: viền và chữ số màu `DsColors.danger`; vạch mốc màu trắng (chế độ sáng có viền mảnh). Không vượt giới hạn: viền và chữ như cũ, vạch trắng (test widget `design_system`, golden; test màn Hôm nay kiểm màu chữ).
- [ ] Thẻ vượt giới hạn: có nhiều chất vượt thì chỉ một dòng, của chất bắt đầu vượt muộn nhất. Bằng giờ thì chọn % vượt cao hơn (test hàm thuần với mục có giờ khác nhau; test màn).
- [ ] Dòng thẻ không có "tính mọi nguồn" khi giới hạn tính mọi nguồn; magie vẫn có "chỉ tính từ thuốc, thực phẩm bổ sung" (test màn).
- [ ] Thẻ có nền và viền như thẻ khác. Lượng và cụm vượt màu `DsColors.danger`; lời khuyên màu xám. "Xem chi tiết" mở Chi tiết chất (test màn).
- [ ] Xem ngày khác hôm nay: chữ ngày trên thanh màu `onSurfaceVariant`, không có thẻ vượt giới hạn, dù ngày đó có chất vượt; danh sách vi chất vẫn tô đỏ. Về hôm nay thì chữ ngày màu thường, thẻ hiện lại (test màn).
- [ ] Lọc "Vượt giới hạn an toàn": chỉ còn các chất có cờ vượt trong ngày đang xem. Không có chất nào thì hiện chữ trống (test màn).
- [ ] Thẻ Lưu ý lịch ở Hôm nay và lưu ý ở Đặt lịch uống không đổi (giữ test cũ).

## Ngoài phạm vi

- Lưu ý ở Đặt lịch uống và Chi tiết sản phẩm.

## Câu hỏi còn mở

Không có.
