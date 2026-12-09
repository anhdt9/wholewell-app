# Đặc tả: Màn Hôm nay gọn hơn

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/today-compact.md](../design/today-compact.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 09/12/2026; mục 162 trong [docs/status.md](../status.md).

## Mục tiêu

Màn Hôm nay quá dài. Ở máy 360 dp với dữ liệu mẫu (3 cảnh báo, 6 lần ghi), màn dài khoảng **6 lần chiều cao màn hình**; ngày không có cảnh báo khoảng 4–4,5 lần. Đây là ước tính từ ảnh chụp máy ảo, chưa đo chính xác.

Đặc tả này rút ngắn màn **mà không bỏ số liệu nào** và không đổi hình thức đã duyệt. Có bốn phần, mỗi phần làm riêng được:

| Phần | Việc | Bớt được (ước tính, theo chiều cao màn hình) |
|---|---|---|
| 1 | Khung "Cảnh báo hôm nay": mỗi chất hai dòng, chạm cả mục để xem chi tiết | ~0,2–0,3 khi có 3 cảnh báo |
| 2 | "Đã ghi hôm nay": 3 dòng thay vì 6 | ~0,35 |
| 3 | Thẻ Năng lượng: thu bảng đạm, béo, carb khi cả ba trong khoảng | ~0,2 |
| 4 | Tôi → Hiển thị: tắt được thẻ Nước và thẻ Năng lượng | tới ~1,2 nếu tắt cả hai |

Làm cả bốn phần mà không tắt thẻ nào thì màn mẫu còn khoảng 5 lần chiều cao màn hình. Người dùng tắt thẻ Năng lượng, thẻ Nước và "Bạn có biết" thì còn gần 4 lần.

## Người dùng và tình huống

- **Người chỉ theo dõi bổ sung.** Họ không ghi món nên thẻ Năng lượng luôn trống. Họ tắt thẻ ở Tôi → Hiển thị, và mục vi chất lên gần đầu màn.
- **Ngày ăn mặn, uống nhiều kẽm.** Khung cảnh báo có 3 mục. Mỗi mục hai dòng, đọc nhanh được chất nào vượt và vượt bao nhiêu. Muốn biết nguồn thì chạm mục để mở Chi tiết chất.
- **Ngày ăn cân đối.** Đạm, béo, carb đều trong khoảng. Thẻ Năng lượng chỉ cần một dòng "Cả ba trong khoảng khuyến nghị"; ai muốn xem khoảng thì chạm để mở bảng.
- **Ghi nhiều lần trong ngày.** "Đã ghi hôm nay" chỉ hiện 3 lần ghi mới nhất. Các lần khác xem ở Nhật ký ngày.

## Ràng buộc

- **Không có số liệu, chuẩn hay quy tắc mới.** Không đổi engine, gói dữ liệu hay lược đồ CSDL.
- **Cảnh báo vẫn nổi bật:**
  - Khung "Cảnh báo hôm nay" vẫn ở trên cùng, cùng màu và cùng nút ✕.
  - Dòng thận trọng không tắt được.
  - Khung cảnh báo và dòng thận trọng không nằm trong danh sách công tắc ở Hiển thị (theo [next-dose-card](next-dose-card.md)).
- **Giữ các quyết định hình thức đã duyệt:**
  - Hôm nay có ba phần; thẻ Năng lượng nằm dưới mục vi chất (chốt 08/12/2026).
  - Danh sách toàn chiều rộng, không bọc thẻ nhóm; độ đậm chữ chỉ 400 và 500 ([ui-dong-bo](ui-dong-bo.md)).
  - Bản nháp đại tu giao diện bị bỏ 09/12/2026 vì đổi những điều này. Đặc tả này không lặp lại các thay đổi đó.
- **Chữ 200% ở 360 dp không tràn;** trình đọc màn hình đọc đủ thông tin của mỗi mục.

## Nguồn

- Không có số hay quy tắc mới.
- Các quyết định cũ mà đặc tả này sửa:
  - [alerts-improve-1](alerts-improve-1.md), mục A: dòng nguồn trên thẻ vượt giới hạn ở Hôm nay. Xem phần 1 và câu hỏi 1.
  - [today-diary-merge](today-diary-merge.md): tối đa 6 lần ghi. Xem phần 2.
  - [nutrient-groups](nutrient-groups.md): bố cục mục trong khung cảnh báo (rà M3 08/12/2026, status mục 149). Xem phần 1.

## Thiết kế kỹ thuật

### Phần 1. Khung "Cảnh báo hôm nay" gọn

- **Mỗi chất vượt giới hạn là một mục hai dòng, chạm cả mục được** (cao tối thiểu 48 dp):
  - **Dòng 1:**
    - tên chất bên trái;
    - lượng tính giới hạn bên phải, chữ đỏ như hiện nay;
    - mũi tên › ở cuối.
  - **Dòng 2** (chữ nhỏ, màu chữ của khung): "Giới hạn {ul} {đơn vị} · vượt {pct}%".
    - Chất có phạm vi riêng nối thêm câu phạm vi đang có, vd. "· chỉ tính từ thuốc, thực phẩm bổ sung". Dòng này có thể xuống hai dòng.
  - **Chạm mục:** ghi đã đọc rồi mở Chi tiết chất, như nút "Xem chi tiết" hiện nay.
- **Bỏ khỏi mục:**
  - nút "Xem chi tiết";
  - dòng nguồn "Từ bổ sung … · từ món ăn …" (câu hỏi 1);
  - lượng vượt theo đơn vị ("vượt 1.024 mg"), vì đã thấy từ lượng và giới hạn.
- **Dòng nguồn vẫn có ở:**
  - bảng chuông (không đổi);
  - Chi tiết chất, phần "Thực phẩm … · Bổ sung …".
- **Mục đường bổ sung:**
  - Dòng 1: "Đường bổ sung" bên trái, "{g} g hôm nay" bên phải.
  - Dòng 2: "Vượt 10 g mỗi bữa: bữa sáng 17,3 g, bữa phụ 32 g", như hiện nay.
  - Dòng "Chưa tính đường bổ sung của {n} món…" giữ lại, vì nó nói giới hạn của số liệu.
  - Mục không chạm được, như hiện nay.
- **Không đổi:**
  - tiêu đề "Cảnh báo hôm nay ({n})" và nút ✕;
  - thứ tự mục;
  - câu khuyên một lần ở cuối khung (vẫn đổi theo nguồn);
  - màu;
  - khung chỉ hiện khi xem hôm nay.
- **Mã:**
  - Trong `warnings_box.dart`, `UlBanner` đổi thành mục gọn, ví dụ `UlWarningRow` dùng `InkWell` và `Semantics(button: true)`.
  - Nhãn đọc của mục: "{tên}, {lượng} {đơn vị}, giới hạn {ul} {đơn vị}, vượt {pct}%. Xem chi tiết".
  - Chuỗi mới `todayUlLimitShort`: "Giới hạn {ul} {unit} · vượt {pct}%".
  - Bỏ `todayUlLimitPart` và `todayUlExcessPart` nếu không còn nơi nào dùng.
  - `todayUlSeeDetail` vẫn dùng ở danh sách vi chất.
  - `ulSourceLine` vẫn dùng cho bảng chuông.

### Phần 2. "Đã ghi hôm nay" 3 dòng

- `diaryRecentLimit` đổi từ 6 thành 3.
- Nút cuối mục:
  - "Xem tất cả ({n})" khi ngày có hơn 3 lần ghi;
  - "Mở Nhật ký ngày" khi có từ 3 lần trở xuống.
- Không đổi:
  - kiểu dòng, thứ tự mới nhất ở trên;
  - chạm để sửa, vuốt để xóa, nút Hoàn tác;
  - tiêu đề theo ngày đang xem.
- Vuốt xóa một trong 3 dòng thì lần ghi thứ 4 lên thay, như hiện nay với 6 dòng.

### Phần 3. Thẻ Năng lượng: bảng đạm, béo, carb thu gọn khi cả ba trong khoảng

- **Khi nào thu gọn:** tỷ lệ được đánh giá (`macroRatioNotComputed` là null) và cả ba nhóm đều `RangeStatus.within`.
  - Thanh "Năng lượng đến từ" giữ nguyên.
  - Bảng (cột "Khuyến nghị" và ba dòng) thay bằng hai dòng:
    - **Chú thích:** ô màu và "Đạm 13%", "Béo 27%", "Carb 60%" trên một hàng, tự xuống dòng khi chữ lớn.
    - **Tóm tắt:** dấu ✓ "Cả ba trong khoảng khuyến nghị" và mũi tên mở ⌄.
  - **Chạm dòng tóm tắt:** mở bảng đầy đủ như hiện nay, mũi tên đổi thành ⌃; chạm lần nữa để thu lại.
  - Dòng chất xơ và câu "Chất xơ tính theo gam, so với mức ước tính." giữ nguyên dưới cùng; chạm chất xơ vẫn mở Chi tiết chất.
- **Có ít nhất một nhóm ngoài khoảng:** bảng đầy đủ như hiện nay, không có nút thu.
- **Chưa có món, hoặc chưa đánh giá được tỷ lệ:** như hiện nay.
- **Phần calo** (vòng calo, mục tiêu, tiêu hao khi tập) không đổi.
- **Nhớ trạng thái mở:** chỉ trong lần mở app, không lưu CSDL; đổi ngày vẫn giữ.
- **Mã:**
  - `_MacroShareSection` thành `StatefulWidget` có `_expanded`.
  - Thẻ Năng lượng trả lại widget cũ khi đầu vào không đổi (`_energyCard`), nên trạng thái mở không mất khi màn dựng lại.
  - Nhãn đọc của dòng tóm tắt: "Đạm 13%, béo 27%, carb 60%, cả ba trong khoảng khuyến nghị", vai trò nút, có trạng thái mở hoặc thu.
  - Chuỗi mới: `todayMacroAllWithin`.

### Phần 4. Tắt được thẻ Nước và thẻ Năng lượng

- **Tôi → Hiển thị, mục "Thẻ ở màn Hôm nay"** có thêm hai công tắc. Các công tắc xếp theo thứ tự thẻ trên Hôm nay (câu hỏi 4):
  1. Lần uống sắp tới (đã có)
  2. **Nước uống** (mới): "Lượng nước đã uống và nút thêm nhanh. Tắt thì vẫn ghi nước bằng nút Ghi."
  3. **Năng lượng** (mới): "Calo, đạm, béo, carb và chất xơ của ngày. Tắt thì app vẫn tính; cảnh báo vẫn hiện."
  4. Bạn có biết (đã có)
- Mặc định bật.
- Tắt thì thẻ không hiện ở Hôm nay, ở mọi ngày; bật lại thì thẻ hiện lại ngay.
- **Không bị ảnh hưởng khi tắt:**
  - khung cảnh báo, kể cả mục đường bổ sung và natri;
  - dòng thận trọng;
  - mục vi chất;
  - "Đã ghi hôm nay";
  - công tắc "Ẩn số calo" (vẫn riêng: ẩn con số calo ở mọi màn).
- **Mã:**
  - Hai khóa `ui_state` mới trong `UiStateKeys`: `todayWaterCard = 'today_water_card'` và `todayEnergyCard = 'today_energy_card'`.
    - `'0'` là tắt, không có khóa là bật, cùng cách với `upcomingDoseCard`.
    - Thêm hai khóa vào danh sách khóa của `loadSettings`.
  - `SettingsRepository` có thêm `setShowWaterCard(bool)` và `setShowEnergyCard(bool)`, có cả bản giả.
  - `MeViewModel` có hai `Command` mới.
  - `TodayViewModel` có `showWaterCard` và `showEnergyCard`, đọc từ cài đặt.
  - `today_screen.dart` dựng thẻ theo hai giá trị này.
  - Không đổi lược đồ CSDL. Sao lưu và khôi phục mang theo hai khóa theo đúng cách đang làm với các khóa `ui_state` khác.

### Lỗi và biên

- **Lưu công tắc lỗi:** báo "Chưa lưu được. Thử lại" như các công tắc khác ở Hiển thị; công tắc giữ trạng thái cũ.
- **Tắt thẻ Năng lượng:** Hôm nay không còn tổng calo và chất xơ của ngày. Chất xơ thuộc nhóm đa lượng nên không có trong mục vi chất; thẻ Năng lượng là lối vào duy nhất từ Hôm nay. Lời giải thích của công tắc không nói điều này (câu hỏi 6).
- **Tắt thẻ Nước:** nút "+ 50 ml" cũng mất. Ghi nước qua Ghi → Nước, xem lại ở Nhật ký ngày.
- **Một chất vượt cả trong ngày và theo trung bình 7 ngày:** vẫn một mục như hiện nay; chỉ đổi cách hiện.
- **Tên chất dài, chữ 200%:** dòng 1 xuống dòng ở tên; lượng đỏ không bị cắt.

## Tiêu chí đạt

**Phần 1:**
- [ ] Mỗi chất vượt có hai dòng: tên với lượng đỏ, rồi "Giới hạn {ul} {đơn vị} · vượt {pct}%".
- [ ] Không có nút "Xem chi tiết" và dòng nguồn trong khung.
- [ ] Chạm mục thì mở Chi tiết chất và ghi đã đọc.
- [ ] Magie có câu phạm vi.
- [ ] Bảng chuông vẫn có dòng nguồn.
- [ ] Câu khuyên cuối khung vẫn đổi theo nguồn: chỉ từ món ăn thì không có "Xem lại liều bổ sung".
- [ ] Mục đường bổ sung có hai dòng, cộng dòng "Chưa tính…" khi có món như vậy.
- [ ] Trình đọc màn hình đọc mỗi mục bằng một câu có vai trò nút.

**Phần 2:**
- [ ] Ngày có 5 lần ghi thì hiện 3 dòng mới nhất và "Xem tất cả (5)".
- [ ] Ngày có 3 lần ghi thì hiện 3 dòng và "Mở Nhật ký ngày".
- [ ] Vuốt xóa một dòng thì lần ghi thứ 4 lên thay.

**Phần 3:**
- [ ] Cả ba nhóm trong khoảng: có chú thích và dòng "Cả ba trong khoảng khuyến nghị", không có bảng.
- [ ] Chạm dòng đó thì hiện bảng đầy đủ; chạm lần nữa thì thu lại.
- [ ] Một nhóm ngoài khoảng thì bảng đầy đủ, không có nút thu.
- [ ] Dòng chất xơ có ở cả hai trạng thái và chạm mở Chi tiết chất.
- [ ] Ghi thêm nước không làm thu bảng đang mở.

**Phần 4:**
- [ ] Mặc định hai thẻ hiện.
- [ ] Tắt "Nước uống" thì thẻ Nước mất ở Hôm nay và ở ngày khác.
- [ ] Tắt "Năng lượng" thì thẻ Năng lượng mất, còn khung cảnh báo có mục đường bổ sung vẫn hiện.
- [ ] Bật lại thì thẻ hiện lại.
- [ ] Khởi động lại app vẫn giữ lựa chọn.
- [ ] Ghi lỗi thì có thông báo.

**Chung:**
- [ ] Chữ 200% ở 360 dp: không tràn ở khung cảnh báo, thẻ Năng lượng ở cả hai trạng thái, và màn Hiển thị.
- [ ] `pumpApp` kiểm trợ năng qua, không thêm ngoại lệ.
- [ ] Đo trên máy ảo 360 dp với dữ liệu mẫu (`app/test/seed/seed_today_showcase_test.dart`) chiều cao cuộn của Hôm nay trước và sau mỗi phần, ghi vào status.md.

## Ngoài phạm vi

- **Mục "Vitamin và khoáng chất"** (phần dài nhất, ~1,6 chiều cao màn hình): không đổi nhóm, bộ lọc hay cách hiện mặc định. Đây là nội dung chính, vừa duyệt 07/12/2026.
- Thẻ "Lưu ý lịch", thẻ lần uống kế tiếp, nhắc sao lưu, "Bạn có biết" (đã tắt được), dòng lưu ý cuối trang.
- Đổi hình thức (thẻ nhóm, màu, độ đậm chữ) hoặc đổi thứ tự ba phần.
- Thanh tóm tắt trên đầu, nút nhảy tới phần, tab con, gập mọi phần.
- Bảng chuông và Chi tiết chất: không đổi.

## Câu hỏi còn mở

1. **Bỏ dòng nguồn ở khung cảnh báo trên Hôm nay?** Dòng nguồn vẫn ở chuông và Chi tiết chất. Việc này sửa một phần mục A của alerts-improve-1. **Đề xuất: bỏ.** Nếu giữ, mỗi mục có ba dòng và chỉ bớt được hàng nút, khoảng 0,1 thay vì 0,2–0,3 chiều cao màn hình.
2. **Thẻ Năng lượng gọn có cho mở bảng không?** **Đề xuất: có**, để vẫn xem được khoảng khuyến nghị.
3. **"Đã ghi hôm nay" mấy dòng?** **Đề xuất: 3.**
4. **Xếp công tắc ở Hiển thị theo thứ tự thẻ trên Hôm nay?** Việc này dời "Bạn có biết" xuống cuối. **Đề xuất: có.**
5. **Chia PR thế nào?** **Đề xuất: hai PR.** Phần 1–3 chung một PR vì chỉ sửa widget ở Hôm nay; phần 4 một PR vì sửa cài đặt, repository và màn Hiển thị.
6. **Lời giải thích công tắc "Năng lượng" có nói "Hôm nay không còn tổng calo và chất xơ" không?** **Đề xuất: không**, vì câu đầu của lời giải thích đã kể calo và chất xơ là nội dung của thẻ.
