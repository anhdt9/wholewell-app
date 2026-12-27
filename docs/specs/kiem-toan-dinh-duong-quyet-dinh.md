# Đặc tả: Các mục kiểm toán dinh dưỡng cần chủ dự án chọn

Trạng thái: Đã duyệt (chủ dự án, 27/12/2026: cả tám mục theo đề xuất)
Thiết kế UX: [docs/design/kiem-toan-dinh-duong-quyet-dinh.md](../design/kiem-toan-dinh-duong-quyet-dinh.md)
Nguồn gốc: [kiểm toán dinh dưỡng 24/12/2026](../audit-dinh-duong-2026-12-24.md), các mục D05 (phần còn lại), D13, D14, D15, Q1, Q2, Q3

## Mục tiêu

Các lỗi tính toán của kiểm toán đã sửa xong. Còn tám chỗ app nói chắc hơn số liệu cho phép, hoặc cần chọn cách xử lý. Mỗi mục dưới đây có đề xuất và câu chữ đúng như sẽ hiện.

## Đề xuất

### 1. Câu về phạm vi giới hạn của vitamin E và niacin (D05)

Cảnh báo ở Hôm nay ghi "chỉ tính dạng tổng hợp (bổ sung, thực phẩm tăng cường)". Câu này sai: vitamin E tự nhiên trong viên cũng tính.

**Đề xuất:** đổi thành "chỉ tính bổ sung và thực phẩm tăng cường", là câu màn Chất trùng đang dùng.

### 2. Vitamin E tự nhiên ghi 1.500 IU (D05)

App đổi 1.500 IU thành 1.005 mg nên báo vượt giới hạn 1.000 mg. NIH ODS viết rõ 1.500 IU dạng tự nhiên chính là 1.000 mg.

**Đề xuất:** khi so với giới hạn, đổi theo đúng cặp số đó (1.000 mg cho 1.500 IU), như app đã làm với dạng tổng hợp (1.000 mg cho 1.100 IU). Số so với mức khuyến nghị giữ nguyên.

### 3. Món chưa tách phần tăng cường (D13)

Giới hạn của folate chỉ tính axit folic, của niacin chỉ tính phần thêm vào. Số liệu USDA không tách phần này ở 169 món có folate và 7.006 món có niacin (trên 7.571 món). Trong khi đó bảng Cảnh báo ghi "Không có chất nào vượt giới hạn an toàn."

**Đề xuất:**

- Folate: ngày có món như vậy thì bảng Cảnh báo thêm dòng "Chưa tính được axit folic thêm vào {n} món." Câu "Không có chất nào…" đổi thành "Chưa thấy chất nào vượt giới hạn an toàn." trong ngày đó.
- Niacin: gần như ngày nào cũng có món như vậy, nên nhắc mỗi ngày là vô ích. Ghi một lần ở Chi tiết chất, cạnh phạm vi giới hạn: "Món trong thư viện không tách phần niacin thêm vào, nên không được tính vào giới hạn."
- Món nhập theo nhãn vẫn tính hết niacin và vitamin E vào giới hạn, vì đó là cách thận trọng. Thêm ghi chú ở màn nhập: "Tính cả lượng này vào giới hạn an toàn, vì nhãn không tách phần thêm vào."

Không đếm niacin tự nhiên của món thư viện vào giới hạn (chủ dự án đã chốt 17/12/2026).

### 4. Chất có số liệu món ăn không đầy đủ (D14)

- **Niacin:** món USDA chỉ có lượng niacin, chưa có phần cơ thể tự tạo từ tryptophan trong chất đạm. **Đề xuất:** ghi ở Chi tiết chất "Chưa gồm phần cơ thể tự tạo từ chất đạm, nên lượng thật có thể cao hơn." Không thêm hệ số đổi.
- **Omega-3 ALA và omega-6:** nhiều món chỉ có số gộp cả nhóm axit béo. **Đề xuất:** ghi "Một số món chỉ có số gộp của nhóm axit béo này, nên lượng thật có thể thấp hơn."
- **Iốt, biotin, molypden:** dưới 5% số món có số liệu. Tổng bằng 0 thì app đã ghi "Chưa có số liệu từ món ăn", nhưng chỉ cần một món có số là bị xếp vào "dưới mức". **Đề xuất:** không xếp các chất này vào "dưới mức"; đủ mức hoặc vượt giới hạn thì vẫn hiện.
- **Florua:** 100 món USDA có số nhưng app chưa lấy. **Đề xuất:** không lấy, vì quá ít món và nguồn chính là nước uống, thứ app không có số.

### 5. Số trên nhãn mâu thuẫn nhau (D15)

App nhận nhãn có 8 g carb, 2 g đường tổng, 12 g đường bổ sung mà không hỏi lại. 400 µg DFE folate kèm 400 µg axit folic bị tự nâng thành 680 µg DFE.

**Đề xuất:** khi bấm Lưu, app nhắc và cho lưu nếu người dùng vẫn muốn, như phép kiểm mg và µg hiện có:

| Trường hợp | Câu dưới ô |
|---|---|
| Đường bổ sung lớn hơn đường tổng | "Lớn hơn đường tổng. Kiểm tra lại nhãn." |
| Đường tổng (hoặc đường bổ sung khi trống đường tổng) lớn hơn carb | "Lớn hơn carb. Kiểm tra lại nhãn." |
| Axit folic đổi ra nhiều hơn tổng folate | "Nhiều hơn tổng folate. Kiểm tra lại nhãn." |

- Chỉ nhắc khi lệch quá 1 đơn vị in trên nhãn (1 g, hoặc 1 µg axit folic), vì nhãn làm tròn từng dòng.
- Vẫn lưu thì giữ đúng tổng folate người dùng nhập, không tự nâng; lượng axit folic vẫn tính đủ vào giới hạn.

### 6. Tuổi 18 và số trung bình (Q1)

- **Vanadi ở tuổi 18:** NASEM chưa đặt giới hạn cho nhóm 14–18, app lại lấy 1,8 mg của nhóm từ 19 tuổi. **Đề xuất:** để trống ở tuổi 18, theo quy tắc "nguồn không nói rõ thì không có quy tắc".
- **Canxi (18, 50 tuổi), phốt pho (70 tuổi):** app dùng giới hạn thấp hơn sớm một năm. **Đề xuất:** giữ, vì đã duyệt và thận trọng hơn.
- **Trung bình 7 ngày:** ngày chỉ ghi viên uống kéo số trung bình của món ăn xuống. **Đề xuất:** giữ cách chia, ghi thêm số ngày có món khi hai số khác nhau: "Trung bình 7 ngày có ghi, 1 ngày có món ăn".

### 7. Nội dung về dạng chất (Q2)

- **Hai câu về 5-MTHF và 400 µg axit folic:** chủ dự án đã chọn hiện cả hai (23/12/2026). **Đề xuất:** giữ, và ghi thành ngoại lệ trong AGENTS.md để không bị xem là trái quy định "không gợi ý liều, không gen".
- **FMN và FAD (vitamin B2):** NIH ODS gọi là "coenzym", không gọi là "dạng hoạt động". AGENTS.md chỉ cho gọi khi NIH ODS gọi vậy. **Đề xuất:** vẫn làm nổi bật, bỏ chữ "dạng hoạt động" của hai dạng này.
- **5-MTHF ghi theo µg:** app tính cả lượng này vào giới hạn của axit folic mà không nói vì sao; màn sửa thành phần còn hiện "Chưa rõ dạng" dù nhãn đã ghi dạng. **Đề xuất:** ghi ở cả hai chỗ "Nhãn không ghi µg DFE, nên tính như axit folic." Cách tính giữ nguyên.

### 8. Buổi tập (Q3)

- **Calo ngoài tuổi 19–59:** số MET của Compendium là cho người 19–59 tuổi. **Đề xuất:** người 18 tuổi và từ 60 tuổi thấy thêm dòng "Calo ước tính theo số liệu của người 19–59 tuổi." ở màn ghi buổi tập.
- **Hoạt động tự thêm có bật "Tập tăng cơ":** vẫn được cộng vào phút vận động, trong khi bài tạ có sẵn thì không. **Đề xuất:** khi bật "Tập tăng cơ" thì có thêm lựa chọn "Có cả vận động liên tục (như đi nhanh, đạp xe)", mặc định tắt. Tắt thì chỉ tính ngày tập tăng cơ. Hoạt động đã tạo trước đó giữ cách tính cũ cho tới khi người dùng sửa.

## Ràng buộc

- Không thêm chuẩn mới, không thêm hệ số đổi mới. Mục 2 dùng lại câu gốc NIH ODS đã có trong gói.
- Đổi gói dữ liệu hay engine thì tăng phiên bản gói.

## Nguồn

- Vitamin E: [NIH ODS](https://ods.od.nih.gov/factsheets/VitaminE-HealthProfessional/), "Doses of up to 1,000 mg/day (1,500 IU/day of the natural form or 1,100 IU/day of the synthetic form)".
- Niacin: [NIH ODS](https://ods.od.nih.gov/factsheets/Niacin-HealthProfessional/), "The FNB defines 1 NE as 1 mg niacin or 60 mg of the amino acid tryptophan".
- 5-MTHF: [NIH ODS](https://ods.od.nih.gov/factsheets/Folate-HealthProfessional/), "conversion factors between mcg and mcg DFE for 5-MTHF have not been formally established".
- Vitamin B2: [NIH ODS](https://ods.od.nih.gov/factsheets/Riboflavin-HealthProfessional/) chỉ gọi FMN và FAD là "two major coenzymes"; cả trang không gọi dạng nào của vitamin B2 là dạng hoạt động.
- Vanadi: [NASEM, phụ lục J](https://www.nationalacademies.org/read/25353/chapter/28), "this data could be used to set a UL for adults but not children and adolescents".
- MET: [2024 Adult Compendium](https://pacompendium.com/adult-compendium/), "2024 Adult Compendium for ages 19-59".
- Năm trang trên đối chiếu bằng Claude in Chrome ngày 27/12/2026.
- Số liệu món: USDA FoodData Central, đếm trên thư viện món `2026.12.27-1`.

## Thiết kế kỹ thuật

- **Engine và gói** (cả Dart và Python): mục 2 đổi `vitE_ul_natural_IU_to_mg`; mục 6 sửa `ulFor` để trống khi nhóm hiện tại không có giới hạn; mục 5 giữ tổng folate khi dựng món; mục 8 đọc cờ mới của hoạt động tự thêm.
- **CSDL:** mục 8 cần một cột mới cho hoạt động tự thêm, có di chuyển lược đồ và bản sao lưu cũ đọc được.
- **Giao diện:** các mục còn lại là câu chữ và điều kiện hiện; màn cụ thể ở bản thiết kế UX.

## Khác đề xuất khi làm (27/12/2026)

- **Mục 5, axit folic và tổng folate:** phép so lấy 1,65 µg DFE cho 1 µg axit folic, thay vì 1,7. FDA làm tròn hệ số còn một chữ số, và nhãn đúng quy định in "400 µg DFE (240 µg axit folic)", tức 1,67. Lấy 1,7 thì nhãn như vậy bị nhắc nhầm. Nhãn 400 µg DFE kèm 400 µg axit folic vẫn được nhắc.
- **Mục 5, tổng folate không tự nâng** kể cả khi chỉ lệch do làm tròn: nhãn trên lưu 400 µg DFE, trước đây thành 408.
- **Mục 3, chỉ đếm món có thể được thêm axit folic** (chủ dự án duyệt 27/12/2026, sau khi thử trên S24): USDA chỉ cho folate tổng ở 169 món, trong đó có cà chua sống, phô mai, trứng, hạt, nên ăn cà chua cũng bị nhắc. FDA chỉ cho thêm axit folic vào bột, bánh mì, mì, gạo, bột ngô tăng cường, ngũ cốc ăn sáng, tấm ngô, bột ngô masa, sữa công thức và thực phẩm đặc biệt ([21 CFR 172.345](https://www.ecfr.gov/current/title-21/section-172.345): "Folic acid may be added to foods subject to a standard of identity […] when the standard of identity specifically provides for the addition of folic acid"; các tiêu chuẩn 137.165, 137.260, 137.350, 136.115, 139.115; tra 27/12/2026 qua API công khai của eCFR). Nay còn 52 món: bột, bánh, mì, gạo, ngũ cốc và món tẩm bột; bột ghi "unenriched" không tính. Số liệu các món không đổi.
- **Mục 3, dòng niacin ở màn chọn khẩu phần** (chủ dự án duyệt 27/12/2026, sau khi thử trên S24): câu "Niacin tăng cường chưa tách riêng khỏi thực phẩm." hiện ở mọi món có niacin (7.006 trên 7.571), kể cả cà chua sống. Nay chỉ hiện ở món có thể được thêm niacin: 2.674 món.
  - FDA cho thêm niacin vào mọi loại thực phẩm ([21 CFR 184.1530](https://www.ecfr.gov/current/title-21/section-184.1530): "used in food with no limitation other than current good manufacturing practice"), nên không có danh sách loại món theo luật như axit folic. App suy từ số liệu USDA.
  - Giữ dòng này khi USDA ghi món có axit folic, vitamin B12 hoặc vitamin E thêm vào; tên ghi "enriched", "fortified"; hoặc món thuộc loại hay được thêm niacin (ngũ cốc ăn sáng, thanh ngũ cốc, bột đạm, nước tăng lực, đồ chay giả thịt…).
  - USDA ghi axit folic thêm vào bằng 0 thì món không dùng bột hay gạo tăng cường, vì các tiêu chuẩn 21 CFR 137.165, 137.260, 137.305, 137.350, 136.115, 139.115 đòi cả niacin lẫn axit folic. Thịt, cá, rau quả tươi: FDA coi việc tăng cường là không phù hợp ([21 CFR 104.20(a)](https://www.ecfr.gov/current/title-21/section-104.20)).
  - Món không có số axit folic thêm vào thì xét theo nhóm, thận trọng: ngũ cốc nguyên hạt vẫn có dòng này. Tra 27/12/2026 qua API công khai của eCFR. Số niacin và cách tính giới hạn không đổi.
- **Mục 5, "Kiểm tra lại":** đóng hộp nhắc thì bàn phím không mở lại, để không che câu đỏ dưới ô.
- **Mục 3, bảng Cảnh báo:** chuông vẫn chỉ hiện khi có chất vượt, lưu ý lịch hoặc bữa quá giới hạn đường bổ sung. Ngày chỉ có món chưa tách axit folic thì không có chuông, nên cũng không có câu nào khẳng định.

## Tiêu chí đạt

- [x] 1.500 IU vitamin E tự nhiên không báo vượt; 1.501 IU thì báo.
- [x] Không còn câu nào nói giới hạn vitamin E chỉ tính dạng tổng hợp.
- [x] Rau quả tươi, sữa, trứng, hạt không bị đếm là món chưa tách axit folic; bánh mì, bột tăng cường thì có.
- [x] Thịt, cá không tẩm bột, rau quả, đậu phộng không có dòng "Niacin tăng cường chưa tách riêng"; bánh mì trắng, bột tăng cường, ngũ cốc ăn sáng thì có.
- [x] Ngày có món chưa tách axit folic: bảng Cảnh báo có dòng đếm món, không khẳng định "không có chất nào vượt".
- [x] Iốt, biotin, molypden có số liệu một phần thì không vào bộ lọc "dưới mức"; đủ mức thì vẫn tính là đủ.
- [x] Ba trường hợp nhãn mâu thuẫn đều được nhắc; lệch do làm tròn thì không; lưu tiếp thì tổng folate đúng số đã nhập và axit folic vẫn vào giới hạn.
- [x] Vanadi ở tuổi 18 không có giới hạn; các chất khác không đổi.
- [x] FMN, FAD vẫn nổi bật nhưng không ghi "dạng hoạt động", kể cả trong nhãn trợ năng.
- [x] Hoạt động tự thêm chỉ tăng cơ không cộng phút vận động; hoạt động cũ giữ kết quả.

## Ngoài phạm vi

- Thêm ô tách phần tăng cường khi nhập nhãn: nhãn thường không ghi nên người dùng không có số để điền.
- Tính lại các lần ghi cũ.
- Đọc nhãn trên ảnh chụp thật (phần còn lại của D19): chờ ảnh của chủ dự án.

## Đã chốt (chủ dự án, 27/12/2026)

- Làm cả tám mục theo đề xuất.
