# Đặc tả: Lịch kế hoạch (uống bổ sung, buổi tập, món ăn)

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/planner.md](../design/planner.md) (mỗi đợt một phần, duyệt riêng)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu và duyệt 05/12/2026; mục 116 trong [docs/status.md](../status.md)

> **Đổi 16/12/2026 (chủ dự án quyết):** lịch kế hoạch chỉ gồm lịch uống bổ sung và lịch tập; **bỏ lịch món ăn (đợt 5)**, không làm. Phần đợt 5 bên dưới giữ để tra lịch sử.

> **Đổi 11/12/2026 (chủ dự án quyết):** bỏ công tắc "Hiện tên sản phẩm trên thông báo". Thông báo nhắc uống bổ sung luôn kèm tên sản phẩm (không tên chất, không liều lượng), thông báo "Có sản phẩm sắp hết" luôn nêu tên và số còn lại. Giá trị cũ của công tắc (`reminder_show_details`) vẫn lưu trong CSDL và bản sao lưu nhưng app không đọc nữa. Phần dưới giữ để tra lịch sử.

## Mục tiêu

Đặt lịch uống bổ sung được **hai chiều**: từ sản phẩm (như hiện nay), và lập thời gian biểu hằng ngày "giờ nào uống sản phẩm nào". Sản phẩm bổ sung, buổi tập và món ăn đều đặt lịch được **định kỳ hoặc không định kỳ**. Đến lúc đó một chạm là thành nhật ký; thực tế khác dự kiến thì mọi số, kể cả kho, theo thực tế. Nước giữ nguyên như hiện nay.

## Đã chốt (chủ dự án, 05/12/2026)

1. Hai chiều đặt lịch uống: đang có là từ sản phẩm rồi điền giờ; thêm chiều lập lịch hằng ngày gồm các giờ, mỗi giờ uống những sản phẩm nào.
2. Sản phẩm bổ sung, buổi tập, món ăn: đặt lịch định kỳ hoặc không định kỳ.
3. Nước: khó biết trước uống lúc nào, bao nhiêu, nên giữ nguyên, không đặt lịch. (Thay 10/12/2026 bởi [thời gian biểu uống nước](water-schedule.md): chủ dự án yêu cầu đặt giờ và nhắc uống nước, tách riêng khỏi lịch này.)
4. Uống đột xuất một sản phẩm trong kho: số lượng và ngày hết phải cập nhật ngay.
5. Thực tế khác dự kiến: buổi tập, bữa ăn sửa được cả sau khi đã qua; kho và mọi tổng đồng bộ theo thực tế.
6. Kiểu định kỳ: hằng ngày và theo thứ, có ngày kết thúc; chưa làm "cách ngày".
7. Lượng uống (khi ghi và khi đặt lịch) nhập theo đơn vị đếm của sản phẩm (viên, gói, g…), kèm số khẩu phần quy đổi.
8. "Đã uống", "Đã tập", "Đã ăn": một chạm ghi đúng dự kiến, có sửa và hoàn tác.
9. Một mục lịch tập hay lịch ăn gồm được nhiều hoạt động hay nhiều món.
10. Quên đánh dấu: app không tự trừ kho, không có tùy chọn tự đánh dấu; chỉ báo số lần chưa đánh dấu.
11. Nhắc giờ: uống như hiện nay, tập bật tắt từng lịch, món ăn không nhắc.
12. Thêm theo tình huống thực tế: tạm dừng lịch, "Nhắc sau 30 phút", báo sắp hết, lịch không giờ cố định, bữa dự kiến không bắt buộc kcal.
13. Thứ tự: đợt 0 trước.
14. **Bỏ (chủ dự án, 06/12/2026):** "Dời" một lần và lịch "Một lần" ở ngày khác (chọn ngày sắp tới) không làm nữa, ở mọi đợt. Còn lại: "Một lần" chỉ là lịch hôm nay (đặt nhắc từ màn ghi), đợt 2 đã có.

## Hiện có

- **Đặt lịch uống:** chỉ từ Chi tiết sản phẩm, mỗi lần một sản phẩm một giờ, nhập số khẩu phần, **chỉ lặp hằng ngày**; có nhắc giờ.
- **"Lần uống hôm nay":** đã xếp theo giờ, nhưng không thêm hay sửa lịch ở đó. "Uống sớm" ở đó đã hỏi "lần theo lịch" hay "lần uống thêm".
- **Ghi lần uống ngoài lịch:** chỉ được giờ đã qua. Chọn sản phẩm trong kho thì trừ kho ngay.
- **Ghi gần giờ lịch:** lần uống cách một lần theo lịch chưa đánh dấu của cùng sản phẩm không quá 2 giờ được tính luôn là lần đó, không hỏi, kể cả khi lượng khác.
- **Ngày hết:** app có tính số ngày còn lại nhưng chỉ dùng cho thanh kho và nhãn "Sắp hết"; không hiện số ngày hay ngày hết.
- **Lần theo lịch của ngày đã qua:** không có chỗ đánh dấu bù.
- **Buổi tập, món ăn:** chỉ ghi sau khi đã làm; không đặt trước được. Nhật ký sửa, xóa được món, buổi tập, lần uống.

## Người dùng và tình huống

- Kho đã đủ sản phẩm, muốn dựng thời gian biểu cả ngày một lượt (vd. 08:00 sản phẩm A 1 viên và B 2 viên, 23:00 C 1 gói) và sửa ngay trên đó.
- Còn 40 viên, lịch 4 viên mỗi ngày, hôm nào ăn ít thì uống thêm 1 viên.
- Có sản phẩm ngày nào cũng uống nhưng giờ thất thường; có sản phẩm chỉ uống vài ngày trong tuần, hoặc nghỉ một thời gian khi đi xa, ốm, hết hàng.
- Đi phòng gym vài buổi mỗi tuần; thỉnh thoảng có buổi một lần; có tuần phải dời buổi.
- Ngày thường ăn sáng gần như một nhóm món; biết trước tối thứ bảy đi ăn ngoài, có khi chưa biết bao nhiêu kcal.

## Ràng buộc

- AGENTS.md áp dụng: dữ liệu chỉ ở máy; không đồng bộ lịch ngoài; **không gợi ý liều, giáo án hay thực đơn**; không có mục tiêu giảm cân; không quảng cáo; app không đoán số.
- Lịch tập và lịch món ăn là phần **mở rộng phạm vi sản phẩm**, đã ghi vào mục "Sản phẩm" của AGENTS.md.
- **Lịch không phải nhật ký:** chưa đánh dấu thì không tính vào lượng nạp, giới hạn an toàn trong ngày, calo, kho hay gợi ý mức vận động. Chỗ nào hiện số của lịch đều ghi rõ là dự kiến.
- Giữ quy tắc không ghi nhật ký ở giờ chưa tới.

## Nguồn

Không có số liệu hay quy tắc dinh dưỡng mới. Dùng thứ đã có trong gói: mức giới hạn an toàn và 5 quy tắc lịch từ NIH ODS ([đặc tả lịch uống](schedule-reminders.md)); MET ([2024 Adult Compendium](https://pacompendium.com/)); khuyến nghị vận động tuần ([Physical Activity Guidelines for Americans, bản 2](https://odphp.health.gov/sites/default/files/2019-09/Physical_Activity_Guidelines_2nd_edition.pdf)). Các mốc 2 giờ, 7 ngày, 30 phút là quy tắc của app.

## Thiết kế kỹ thuật

### Chia đợt

| Đợt | Nội dung | Đổi cấu trúc dữ liệu |
|---|---|---|
| 0 | Kho đúng theo thực tế: ngày hết, uống thêm, nhập theo viên, đánh dấu bù | Không |
| 1 | Thời gian biểu uống hằng ngày (giờ → sản phẩm), tạm dừng | Không |
| 2 | Uống một lần trong hôm nay, "Nhắc sau 30 phút", báo sắp hết | Không |
| 3 | Lịch uống theo thứ, ngày kết thúc, không giờ cố định | Có (nâng từ bản 5) |
| 4 | Lịch tập | Có |
| 5 | ~~Lịch món ăn~~ (bỏ 16/12/2026) | — |

Mỗi đợt có thiết kế UX được duyệt, một PR riêng.

### Kiểu lịch (chung cho ba loại)

| Kiểu | Người dùng chọn |
|---|---|
| Một lần (không định kỳ) | giờ, chỉ hôm nay (đặt nhắc từ màn ghi) |
| Hằng ngày (định kỳ) | giờ; ngày bắt đầu, ngày kết thúc (không bắt buộc) |
| Theo thứ (định kỳ) | các thứ và giờ; ngày bắt đầu, ngày kết thúc (không bắt buộc) |

Mỗi lần đến hạn đánh dấu riêng: đã làm thì ghi vào nhật ký, bỏ qua thì không.

### Dự kiến và thực tế

- Dự kiến chỉ để nhắc và xem trước; **mọi số liệu lấy từ thực tế đã ghi**.
- Qua giờ mà chưa đánh dấu: không tự ghi, không coi là đã làm; hôm sau vẫn đánh dấu hoặc bỏ qua được.
- Đánh dấu đã làm: một chạm ghi đúng dự kiến, có "Hoàn tác". Thực tế khác thì sửa (hoạt động, số phút; món, lượng, thêm món khác, kcal; ngày giờ, không quá hiện tại).
- Đã ghi rồi vẫn sửa, xóa như mục nhật ký thường; calo, giới hạn an toàn, gợi ý mức vận động, tổng tuần và kho tính lại ngay. Xóa hết các mục đã ghi của lần đó thì nó trở lại chưa đánh dấu. "Bỏ qua" đổi lại được.
- Ghi tay (không qua lịch) khi ngày đó còn mục dự kiến cùng loại (cùng hoạt động, hoặc cùng bữa): cho chọn "Thay cho dự kiến" hoặc "Ghi thêm".
- Sửa lịch lặp chỉ đổi các lần sau; thực tế đã ghi giữ nguyên.

### Đợt 0. Kho đúng theo thực tế

- **Ngày hết:** dòng sản phẩm trong kho và Chi tiết sản phẩm hiện "Đủ uống đến hết {ngày}". Số lẻ còn lại của ngày kế không hiện (chủ dự án bỏ 20/12/2026). Tính từng ngày theo lịch: hôm nay chỉ tính các lần chưa đánh dấu, từ mai tính trọn lịch; hộp đã quá hạn vào ngày đó không tính. Sản phẩm không có lịch thì không hiện ngày.
- **Số còn là thực tế, ngày hết là dự kiến:** số còn chỉ đổi theo lần uống đã ghi và việc sửa, thêm, bỏ hộp. Ngày hết luôn tính lại từ số còn và lịch sắp tới, cập nhật ngay sau mọi lần ghi, sửa, xóa, bỏ qua, sửa hộp hay sửa lịch.
- **Uống thêm gần giờ lịch:** ở "Ghi lần uống" (cả khi sửa), nếu giờ chọn cách một lần theo lịch chưa đánh dấu của sản phẩm không quá 2 giờ thì cho chọn "Lần {giờ} theo lịch" hoặc "Lần uống thêm". Chọn sẵn "theo lịch" khi lượng bằng lượng của lịch, ngược lại "uống thêm". "Uống thêm" thì lịch vẫn chờ và vẫn nhắc. Ghi nhanh áp dụng cùng quy tắc chọn sẵn và báo đã tính theo cách nào. Thay quy tắc tự khớp trong [đặc tả lịch uống](schedule-reminders.md) (cập nhật cùng PR). Nút "Đã uống" trên thông báo và ở "Lần uống hôm nay" không đổi.
- **Lịch không giờ cố định** (bổ sung 17/12/2026): khớp với lần uống ở mọi giờ trong **cùng ngày**, kể cả khi lịch không nhắc; `time_of_day` chỉ là giờ nhắc. Sản phẩm còn lịch có giờ chưa đánh dấu trong ±2 giờ thì ưu tiên lịch đó. Quy tắc chọn sẵn theo lượng giữ như trên.
- **Nhập theo đơn vị đếm:** ô lượng ở "Ghi lần uống" và "Đặt lịch" / "Sửa lịch" nhập viên, gói, g… của sản phẩm, hiện số khẩu phần quy đổi. Dữ liệu vẫn lưu theo khẩu phần; trừ kho đúng số đã nhập, không lệch do chia.
- **Đánh dấu bù:** lần theo lịch của 7 ngày trước chưa đánh dấu được liệt kê (tab Bổ sung và Chi tiết sản phẩm); mỗi lần chọn "Đã uống" (ghi đúng ngày giờ lịch, trừ kho, sửa được) hoặc "Bỏ qua". App không tự trừ kho cho lần chưa đánh dấu.
- Kỹ thuật: dự kiến ngày hết là hàm thuần trong `journal_db` (thay cách tính số ngày trong `summarizeProduct`), có test. **Không đổi lược đồ.**

### Đợt 1. Thời gian biểu uống hằng ngày

- Một màn lịch nhóm theo giờ; mỗi giờ liệt kê sản phẩm và lượng.
- **Thêm giờ:** chọn giờ, chọn **nhiều sản phẩm trong kho**, mỗi sản phẩm một lượng, lưu một lần.
- Ở một giờ: thêm hoặc bỏ sản phẩm, sửa lượng, đổi giờ cả nhóm, bỏ cả giờ. Một sản phẩm có thể nằm ở nhiều giờ.
- Hai chiều dùng chung dữ liệu: đặt từ Chi tiết sản phẩm thì hiện trong thời gian biểu và ngược lại.
- **Tạm dừng** một sản phẩm hoặc cả lịch uống tới ngày chọn, rồi tự chạy lại (kết thúc lịch cũ, tạo lịch bắt đầu từ ngày đó). Từ 07/12/2026 có thể tạm dừng **chưa biết ngày uống lại** (không tự chạy lại, bấm "Uống lại" hay đặt ngày sau), xem [pause-no-date](pause-no-date.md).
- Trước khi lưu: cảnh báo giới hạn an toàn theo tổng lịch ngày và 5 quy tắc lịch, như hiện nay; vẫn cho lưu.
- Repository lịch thêm thao tác lưu cả nhóm giờ trong một giao dịch (được hết hoặc không lưu gì). **Không đổi lược đồ.**

### Đợt 2. Uống một lần trong hôm nay và nhắc

- Ở "Ghi lần uống", chọn giờ chưa tới trong hôm nay thì thay lỗi bằng lời báo sẽ đặt nhắc một lần, nút lưu thành "Đặt nhắc". Lịch một lần là lịch chỉ hiệu lực đúng một ngày: **không đổi lược đồ**. Ngày hết không coi nó là uống hằng ngày. Chưa bật nhắc giờ thì mời bật; không bật vẫn lưu.
- Thông báo nhắc uống thêm nút **"Nhắc sau 30 phút"** cạnh "Đã uống".
- Thông báo **sắp hết** khi một sản phẩm có lịch còn đủ từ 7 ngày trở xuống: nội dung chung, không nêu tên, bật tắt được.

### Đợt 3. Lịch uống theo thứ, ngày kết thúc, không giờ cố định

- Đặt lịch từ Chi tiết sản phẩm có thêm "Lặp lại" (mỗi ngày hoặc theo thứ), ngày kết thúc (không bắt buộc). Màn "Thêm giờ" nhiều sản phẩm ban đầu chỉ tạo lịch hằng ngày; từ 07/12/2026 có thêm "Theo thứ" ([đặc tả](slot-weekly.md)). Lịch không giờ hay có ngày kết thúc hiện ở Thời gian biểu, chạm một dòng để sửa ở màn của sản phẩm.
- **Không giờ cố định:** sản phẩm nằm trong danh sách của ngày, đánh dấu lúc nào cũng được, ghi giờ thực; tùy chọn nhắc một giờ nếu chưa đánh dấu.
- Cảnh báo trước khi lưu xét đúng ngày có lịch. Ngày hết, nhắc giờ và "Lần uống hôm nay" theo đúng các ngày có lịch.
- `schedules`: thêm các thứ trong tuần (dữ liệu cũ là mọi ngày) và lịch không giờ.

### Đợt 4. Lịch tập

- Đặt: một hoặc nhiều hoạt động (màn tìm hiện có), số phút mỗi hoạt động, giờ, hằng ngày hoặc theo thứ, bật hay tắt nhắc. Ở màn ghi buổi tập, chọn giờ chưa tới thì đặt lịch một lần (hôm nay).
- "Đã tập" khi đã tới giờ buổi tập (ghi đúng giờ lịch), hoặc "Tập sớm?" khi chưa tới giờ buổi tập hôm nay (ghi giờ hiện tại); sửa, "Bỏ qua".
- Nhắc: thông báo "Đến giờ tập · {giờ}", mặc định không hiện tên hoạt động; chạm mở app.
- Tổng lịch tuần: phút vận động vừa quy đổi và số ngày tăng cơ đặt cạnh khuyến nghị (150–300 phút, ít nhất 2 ngày), dùng hàm `activitySummary` có sẵn. Chỉ để biết.

### Đợt 5. Lịch món ăn (bỏ, chủ dự án quyết 16/12/2026)

- Đặt: một hoặc nhiều món (thư viện hoặc món đã lưu), hoặc gõ tên và kcal người dùng tự ước (**không bắt buộc**; app không đoán số); lượng ăn, bữa, giờ (không bắt buộc), hằng ngày hoặc theo thứ. Ở màn ghi món, chọn giờ chưa tới thì đặt lịch một lần (hôm nay).
- Màn lịch ghi kcal dự kiến của ngày; đúng ngày đó Hôm nay có dòng "Dự kiến thêm {kcal} kcal", **không cộng vào phần đã nạp**.
- "Đã ăn" ghi đúng dự kiến; mục chưa có kcal và không có món thì mở màn ghi để điền thực tế. "Bỏ qua". Món chỉ có kcal thì ngày đó không đánh giá tỷ lệ đạm, béo, carb (quy tắc đang có).
- Ẩn số calo: không hiện kcal dự kiến.
- Không khuyên ăn bớt hay ăn bù.

### Dữ liệu (đợt 3–5)

- Đợt 3 (chốt khi duyệt thiết kế, 06/12/2026): `schedules` thêm `weekdays` (mặt nạ 7 thứ, bit 0 là thứ hai; dữ liệu cũ là cả 7), `anytime` (không giờ cố định; khi có thì `time_of_day` là giờ nhắc), `remind` (có nhắc giờ; dữ liệu cũ là có). Thêm cột bằng `ALTER TABLE ... ADD COLUMN` với giá trị mặc định nên lịch và bản sao lưu cũ giữ nguyên nghĩa. Truy vấn lịch theo ngày, ngày hết, nhắc giờ ở phần native đều xét thêm thứ.
- Đợt 4, 5 thêm bảng cho lịch tập, lịch món ăn và trạng thái từng ngày (đã làm, bỏ qua, dòng nhật ký liên quan).
- Sửa hay xóa lịch không đổi quá khứ. Sao lưu, khôi phục, "Bắt đầu lại" gồm bảng mới; bản sao lưu cũ vẫn khôi phục được. Bảng, truy vấn, di chuyển lược đồ có test qua SQLite3MultipleCiphers.

## Tiêu chí đạt

Đợt 0:

- [ ] Còn 40 viên, lịch 4 viên mỗi ngày, ngày D chưa uống lần nào: đủ uống đến hết ngày D+9.
- [ ] Ghi uống thêm 1 viên: còn 39 viên, đủ đến hết D+8, ngày D+9 còn 3 viên; đổi ngay trên màn. Xóa hay hoàn tác thì trở lại 40 viên và D+9.
- [ ] Bỏ qua lịch hôm nay: vẫn 40 viên, đủ đến hết D+10.
- [ ] Hôm nay chỉ uống 2 viên theo lịch: còn 38 viên, đủ đến hết D+9, ngày D+10 còn 2 viên.
- [ ] Hộp quá hạn trước ngày dùng tới không được tính vào ngày hết.
- [ ] Ghi 1 viên cách giờ lịch 4 viên 30 phút: chọn sẵn "Lần uống thêm"; lưu xong lịch vẫn chờ và vẫn nhắc.
- [ ] Ghi đúng lượng của lịch trong khung 2 giờ: chọn sẵn "theo lịch", lịch thành đã uống.
- [ ] Sản phẩm 2 viên mỗi khẩu phần: nhập 1 viên thì trừ đúng 1 viên, chất tính bằng nửa khẩu phần. Sản phẩm 3 viên mỗi khẩu phần: nhập 1 viên ba lần từ 40 còn đúng 37.
- [ ] Lần theo lịch hôm qua chưa đánh dấu có trong danh sách; "Đã uống" ghi đúng ngày giờ đó, trừ kho, ngày hết tính lại; "Bỏ qua" không trừ; cả hai đều rời danh sách. Không đánh dấu thì kho không đổi.

Đợt 1:

- [ ] Chọn 08:00, chọn 3 sản phẩm, lưu một lần: "Lần uống hôm nay" và Chi tiết từng sản phẩm thấy đúng lịch; lịch đặt từ Chi tiết sản phẩm hiện đúng giờ trong thời gian biểu.
- [ ] Đổi giờ cả nhóm: nhắc theo giờ mới; lần uống đã ghi không đổi. Bỏ một sản phẩm khỏi một giờ: chỉ lịch đó kết thúc.
- [ ] Tạm dừng tới ngày X: trước X không có lần uống, không nhắc, ngày hết lùi; từ X chạy lại.
- [ ] Tổng lịch ngày vượt giới hạn: cảnh báo trước khi lưu, vẫn cho lưu. Lưu lỗi giữa chừng: không lịch nào được lưu một nửa.

Đợt 2:

- [ ] "Đặt nhắc" giờ chưa tới: nhật ký và kho không đổi; đúng giờ có thông báo; hôm sau không còn lịch đó; ngày hết không đổi vì nó.
- [ ] "Nhắc sau 30 phút": thông báo hiện lại sau 30 phút nếu chưa đánh dấu; đã đánh dấu thì không.
- [ ] Còn đủ từ 7 ngày trở xuống: một thông báo chung không tên; tắt được.

Đợt 3:

- [ ] Lịch thứ 2, 4, 6: ngày khác không có lần uống, không nhắc, không tính kho. Qua ngày kết thúc thì hết nhắc.
- [ ] Lịch không giờ cố định: có trong danh sách ngày; đánh dấu ghi giờ thực.
- [ ] Tổng theo lịch của một ngày vượt giới hạn: cảnh báo nêu đúng ngày. Nâng lược đồ giữ nguyên lịch cũ, hiểu là hằng ngày.

Đợt 4:

- [ ] Lịch gym thứ 2, 4, 6 lúc 18:00 gồm hai hoạt động: chỉ có buổi vào các ngày đó; một lần đánh dấu ghi cả hai.
- [ ] "Đã tập" ghi đúng một lần; bấm hai lần không ghi đôi; "Hoàn tác" bỏ cả mục đã ghi và dấu; "Bỏ qua" không ghi.
- [ ] Buổi chưa đánh dấu không vào calo và gợi ý mức vận động. Lịch 60 phút, thực tế 40: sửa thành 40 thì calo và tổng tuần theo 40.
- [ ] Hôm sau mở lại ngày trước vẫn đánh dấu được; xóa buổi đã ghi thì lịch trở lại chưa đánh dấu.
- [ ] App đã đóng vẫn nhắc đúng giờ; buổi đã đánh dấu không nhắc.

Đợt 5:

- [ ] Món đặt hằng ngày, theo thứ, một lần chỉ hiện đúng các ngày đó; đánh dấu ngày này không đánh dấu ngày khác.
- [ ] Bữa dự kiến 900 kcal hiện ở màn lịch và dòng dự kiến của ngày đó; phần đã nạp không đổi. "Đã ăn" ghi đúng 900; sửa thành 1.200 thì ngày đó tính 1.200.
- [ ] Mục chưa có kcal: không hiện số; "Đã ăn" mở màn ghi.
- [ ] Ghi tay bữa tối khi còn bữa tối dự kiến, chọn "Thay cho dự kiến": dòng dự kiến mất.
- [ ] Ẩn số calo: không thấy kcal dự kiến ở đâu.

## Ngoài phạm vi

- Đặt lịch hay nhắc uống nước (làm riêng ở [thời gian biểu uống nước](water-schedule.md), 10/12/2026); không đổi cách ghi nước.
- Gợi ý liều, giáo án (bài, hiệp, mức tạ), thực đơn; mục tiêu giảm cân.
- Tự đánh dấu đã uống, đã tập, đã ăn.
- Đồng bộ Google Calendar, Health Connect, đồng hồ.
- Nút "Đã tập" ghi ngay từ thông báo mà không mở app; nhắc bữa ăn.
- Lặp kiểu cách ngày hay N ngày một lần; nhắc bám theo bữa ăn; nhiều người dùng trong một app.

## Câu hỏi còn mở

Không còn.
