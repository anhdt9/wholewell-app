# Đặc tả: Tổng các chất theo lịch uống

Trạng thái: Đã duyệt (chủ dự án duyệt 30/12/2026, theo ba đề xuất)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/tong-chat-theo-lich.md](../design/tong-chat-theo-lich.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 30/12/2026; mục 355 trong [docs/status.md](../status.md). Bổ sung cho [overlap-and-food-preview](overlap-and-food-preview.md) và [kho-dung-chung](kho-dung-chung.md).

## Mục tiêu

Mở thời gian biểu uống của mình hay của một người nhà là xem được **mỗi chất tổng cộng bao nhiêu một ngày theo lịch**, và lượng đó đến từ sản phẩm nào.

Hôm nay app đã tính số này để cảnh báo, nhưng chỉ hiện một phần:

| | Đang hiện | Chưa hiện |
|---|---|---|
| Thời gian biểu của chủ máy | Tổng của chất có trong từ 2 sản phẩm (màn "Chất có trong nhiều sản phẩm") | Chất chỉ có trong một sản phẩm |
| Thời gian biểu của người nhà | Chất vượt giới hạn an toàn | Mọi chất không vượt |

## Người dùng và tình huống

- Chủ máy vừa xếp xong lịch 7 sản phẩm, muốn biết cả ngày được bao nhiêu magie, kẽm, vitamin D trước khi bắt đầu uống.
- Chủ máy xếp lịch cho Mẹ: canxi 2 lần, vitamin D 1 lần, viên tổng hợp 1 lần. Mở "Tổng các chất theo lịch" của Mẹ, thấy vitamin D 45 µg/ngày: viên vitamin D 25 µg, viên tổng hợp 20 µg.
- Lịch của Bé Na có sắt thứ 2, 4, 6. Dòng sắt ghi số của ngày nhiều nhất và nói rõ như vậy.

## Ràng buộc

- **Chỉ liệt kê và cộng.** Không gợi ý liều, không khuyên thêm, bớt hay đổi sản phẩm.
- **Không có số liệu hay quy tắc mới.** Dùng giới hạn an toàn, phạm vi tính và cách cộng đang có, nên số ở màn này khớp cảnh báo khi lưu lịch và cảnh báo lịch của người nhà. Cảnh báo ở "Lần uống hôm nay" có thể khác, vì nó tính cả lần đã ghi trong ngày, kể cả ngoài lịch.
- **Không so với mức khuyến nghị**, cho cả chủ máy lẫn người nhà. Tổng theo lịch chưa gồm thức ăn, so vào dễ hiểu nhầm là thiếu chất. Người nhà vốn đã không có % mức khuyến nghị (đặc tả kho-dung-chung).
- Số này là **theo lịch**, không phải lượng đã uống. Màn nói rõ và ghi "Chưa tính thức ăn".
- Số liệu của người nhà không vào lượng nạp, cảnh báo, báo cáo hay widget của chủ máy.
- Không lưu thêm dữ liệu nào: tính lại mỗi khi mở từ lịch và thành phần sản phẩm.

## Nguồn

- Giới hạn an toàn và phạm vi tính: gói dữ liệu hiện có (NASEM; natri theo Dietary Guidelines). Không thêm số mới.

## Thiết kế kỹ thuật

### Hành vi

1. **Lối vào:** một dòng "Tổng các chất theo lịch" ở Thời gian biểu uống của chủ máy, và một dòng như vậy ở Thời gian biểu của từng người nhà. Không có lịch đang chạy thì ẩn dòng.
2. **Mỗi chất** có:
   - tên chất và tổng mỗi ngày, ví dụ "Magie 200 mg/ngày";
   - từng sản phẩm góp vào và lượng mỗi ngày của sản phẩm đó (uống 2 lần thì cộng cả 2);
   - giới hạn an toàn nếu có, kèm phạm vi ("chỉ tính bổ sung"); vượt thì có dấu báo và số % vượt, như màn chất trùng hiện nay.
3. **Lịch khác nhau theo thứ:** số là của ngày nhiều nhất trong 7 ngày tới, có ghi "(ngày nhiều nhất)". Danh sách sản phẩm là của đúng ngày đó, nên cộng lại khớp tổng.
4. **Thứ tự:** chất vượt giới hạn lên đầu, cùng nhóm với các chất khác (chủ dự án yêu cầu 01/01/2027); rồi các chất theo thứ tự ở Hôm nay; cuối cùng là chất không có mức khuyến nghị.
5. **Chất ghi theo tên trên nhãn** như creatine, EPA và DHA: chỉ có tổng và sản phẩm, không có giới hạn. Không gồm dòng calo, đường, chất béo và cholesterol.
6. **Thay màn "Chất có trong nhiều sản phẩm":** màn mới có đủ mọi thứ của màn đó, nên dòng cũ ở Thời gian biểu đổi thành dòng mới và bỏ màn cũ. Mục "Cũng có trong sản phẩm khác" ở Chi tiết sản phẩm giữ nguyên.

### Phạm vi tính

- Lịch đang chạy trong 7 ngày từ hôm nay. Không tính lịch tạm dừng, thời gian biểu đang tắt, sản phẩm đã lưu trữ.
- Lần uống đã ghi, kể cả ngoài lịch, không tính.
- Người nhà: lịch của người đó, giới hạn theo tuổi và giới của họ. Người "chưa so giới hạn" vẫn có tổng, không có giới hạn, kèm một câu nói rõ là chưa so.

### Mã

- `SupplementOverlapUseCase.byNutrient` đổi thành hàm trả **mọi** chất; phần chọn "từ 2 sản phẩm" bỏ cùng màn cũ. `forProduct` giữ nguyên.
- Hàm nhận hồ sơ kiểu `DriSubject` (tuổi, giới) thay cho `Profile`, để dùng chung cho người nhà.
- Chất ghi theo tên: dùng lại cách gộp của Hôm nay (`freeNameLines`: cùng tên thì cộng, đổi được giữa µg, mg, g), EPA và DHA cộng như `EpaDhaSum`.
- Hai ViewModel mỏng (chủ máy, người nhà), một thân màn dùng chung ở `ui/common`, vì tính năng này không import tính năng khác.
- Không đổi lược đồ CSDL, không đổi engine, không đổi gói dữ liệu.

### Lỗi và biên

- **Có chất nhưng không đổi được ra lượng** (hợp chất chưa rõ dạng): sản phẩm vẫn hiện trong chất đó với chữ "Chưa rõ lượng", tổng ghi "ít nhất". Phần tính vào giới hạn giữ cách thận trọng nhất như hiện nay.
- **Tổng và giới hạn khác đơn vị** (folate µg DFE, giới hạn µg axit folic; vitamin A và retinol): dòng chất ghi lượng của chất, dòng giới hạn ghi phần tính vào giới hạn, như màn chất trùng hiện nay.
- **Sản phẩm không có thành phần nào:** không góp dòng nào. Mọi sản phẩm trong lịch đều như vậy thì màn báo "Các sản phẩm trong lịch chưa có thành phần".
- **Hai dòng cùng tên nhưng đơn vị không đổi được** (mg và IU): để thành hai dòng, không bỏ dòng nào.
- **Qua 0 giờ khi màn đang mở:** tính lại từ ngày mới.
- **Người nhà vừa bị xóa:** màn tự đóng, như màn thời gian biểu của họ.
- **Đọc CSDL lỗi:** câu báo lỗi và nút Thử lại.

## Tiêu chí đạt

- [x] Lịch có 3 sản phẩm: chất chỉ có trong một sản phẩm vẫn hiện, với đúng tổng và tên sản phẩm.
- [x] Sản phẩm uống 2 giờ một ngày, mỗi giờ 1,5 khẩu phần: lượng bằng 3 khẩu phần.
- [x] Với mọi chất, lượng của các sản phẩm cộng lại bằng tổng.
- [x] Với cùng một lịch, các chất có dấu vượt và số vượt trùng khớp `worstUlFlags` (cảnh báo khi lưu lịch của chủ máy, cảnh báo lịch của người nhà).
- [x] Magie chỉ so phần bổ sung; folate so axit folic; vitamin A so retinol; đơn vị ghi đúng từng dòng.
- [x] Lịch thứ 2, 4, 6: số của ngày nhiều nhất, có ghi chú. Lịch bắt đầu sau 3 ngày nữa có tính; sau 10 ngày nữa thì không.
- [x] Lịch tạm dừng, thời gian biểu tắt, sản phẩm lưu trữ không góp vào.
- [x] Creatine 5 g ở hai sản phẩm: một dòng 10 g, không có giới hạn.
- [x] Hợp chất chưa rõ dạng: "Chưa rõ lượng", tổng ghi "ít nhất".
- [x] Lịch của Mẹ không đổi số của chủ máy, và ngược lại.
- [x] Người nhà chưa so giới hạn: có tổng, không có giới hạn, có câu nói rõ.
- [x] Không so với mức khuyến nghị (chỉ có tên nhóm "Không có mức khuyến nghị", như Hôm nay), không khuyên thêm, bớt (test kiểm chuỗi ARB mới).
- [x] Không còn đường vào màn "Chất có trong nhiều sản phẩm"; mục "Cũng có trong sản phẩm khác" vẫn chạy.
- [x] Màn qua kiểm trợ năng của `pumpApp`; test kiến trúc không thêm vi phạm.

## Ngoài phạm vi

- Tổng của lượng đã uống (đã có ở Hôm nay và Báo cáo).
- % mức khuyến nghị, ODA, gợi ý nên thêm chất nào.
- Cộng thức ăn vào tổng theo lịch.
- Xuất hay chia sẻ bảng này thành tệp.
- So tổng giữa những người trong nhà.

## Câu hỏi còn mở

Không còn. Chủ dự án duyệt 30/12/2026, chốt theo đề xuất:

1. **Thay màn "Chất có trong nhiều sản phẩm":** có, để không có hai màn gần giống nhau.
2. **Hiện chất không có chuẩn Mỹ** như creatine, EPA và DHA: có, chỉ ghi lượng.
3. **Hiện % mức khuyến nghị cho chủ máy:** không, vì tổng này chưa gồm thức ăn.
