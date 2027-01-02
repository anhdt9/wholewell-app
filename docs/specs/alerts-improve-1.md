# Đặc tả: Cải thiện cảnh báo vượt giới hạn và lưu ý lịch, đợt 1

Trạng thái: Đã duyệt (mục D sửa và duyệt lại 01/12/2026)
Thiết kế UX: [docs/design/alerts-improve-1.md](../design/alerts-improve-1.md)
Thứ tự MVP: mục 79 trong docs/status.md

## Mục tiêu

Cảnh báo đúng ngữ cảnh hơn, báo trước khi xảy ra, lưu ý lịch dễ hiểu, và thẻ đã đọc không chiếm chỗ ở Hôm nay. Đây là 4 mục chủ dự án chọn ngày 01/12/2026 trong 10 đề xuất cải thiện (mục 1, 2, 6, 9), mục D sửa theo góp ý cùng ngày:

- **A.** Cảnh báo vượt giới hạn ghi rõ lượng đến từ bổ sung và từ món ăn; câu khuyên đổi theo nguồn.
- **B.** Báo trước khi lưu lần uống bổ sung nếu lần đó làm vượt giới hạn.
- **C.** Lưu ý lịch ghi tên sản phẩm, không chỉ giờ.
- **D.** Thẻ đã đọc thì ẩn khỏi Hôm nay, xem lại qua chuông. Chuông hiện khi có cảnh báo hoặc lưu ý; huy hiệu chỉ đếm mục chưa đọc.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay CSDL. Không thêm chuẩn hay quy tắc mới.
- Chỉ dùng hàm và số của engine: `UlFlag`, `amountForUl` (lượng tính giới hạn đúng phạm vi), `checkUlDay`, `lineCountsTowardUl`.
- Không gợi ý liều: mục B chỉ đối chiếu lượng sau lần uống với giới hạn có sẵn, không nói "nên uống bao nhiêu".
- Câu chữ không chẩn đoán, không lời khuyên y tế mới. Câu về món ăn chỉ nói sự thật về nguồn và định nghĩa giới hạn an toàn theo NASEM ("lượng nạp trung bình mỗi ngày").

## Nguồn

- Định nghĩa giới hạn an toàn (UL): NASEM, mức nạp **trung bình hằng ngày** cao nhất mà gần như không gây hại cho hầu hết người khỏe mạnh. Đã có trong gói và màn Nguồn số liệu.

## Thiết kế kỹ thuật

### A. Nguồn của lượng vượt

- **Hàm thuần** `ulSourceSplitOf(pack, dayItems, UlFlag)` (`domain/ul_source_split.dart`): gọi `amountForUl` của engine trên các mục bổ sung và trên các mục còn lại của ngày, nên hai phần cộng lại đúng bằng lượng của cờ (kể cả lượng tính giới hạn khác lượng khuyến nghị, vd. vitamin E, dạng chưa rõ). Trả về:
  - `supplement`: lượng từ bổ sung;
  - `other`: lượng từ nguồn khác **trong phạm vi giới hạn**;
  - `otherKind`: `food` (phạm vi mọi nguồn, gồm thực phẩm và thực phẩm tăng cường) hoặc `fortified` (phạm vi tổng hợp, chỉ thực phẩm tăng cường).

  Phạm vi chỉ tính bổ sung thì không tách (trả `null`). Chất có giới hạn riêng (retinol, axit folic) cũng tách được vì cờ mang id của chính chất giới hạn. Đã duyệt bản đầu dùng `NutrientStatus`; đổi sang `amountForUl` khi code vì `NutrientStatus` không có retinol, axit folic và tính theo lượng khuyến nghị, không theo lượng tính giới hạn.
- **Thẻ vượt giới hạn** (tab Hôm nay) và **mỗi mục trong bảng chuông** thêm dòng xám "Từ bổ sung {a} · từ món ăn {b}" (hoặc "· từ thực phẩm tăng cường {b}"), khi tách được và cả hai phần lớn hơn 0. Chỉ một phần lớn hơn 0 thì ghi "Tất cả từ món ăn" hoặc "Tất cả từ bổ sung". Từ 09/12/2026, khung "Cảnh báo hôm nay" trên Hôm nay bỏ dòng này; bảng chuông và Chi tiết chất giữ ([today-compact](today-compact.md), quyết định 1).
- **Câu khuyên theo nguồn:**
  - có phần bổ sung lớn hơn 0: giữ câu cũ "Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn.";
  - phần bổ sung bằng 0 (chỉ từ món ăn hoặc thực phẩm tăng cường): "Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa.";
  - bảng chuông có nhiều chất: mỗi chất không có phần bổ sung ghi câu món ăn ngay trong mục của chất đó; câu chung cuối phần chỉ hiện khi có ít nhất một chất có phần bổ sung.

### B. Báo trước khi lưu lần uống

- `SupplementDoseRepository.previewUl({at, lines, replacingDoseId})`:
  - đọc dữ liệu ngày của `at`;
  - bỏ lần uống đang sửa (nếu có), thêm lần uống giả định từ `lines`;
  - chạy `checkUlDay` (cùng cờ `daily` của `dailyReport`), rồi chỉ giữ cờ của chất mà `lines` góp vào (`lineCountsTowardUl`).
  - Không ghi gì vào CSDL.
- `SupplementDoseViewModel` gọi `previewUl` mỗi khi sản phẩm, số khẩu phần, giờ hoặc thành phần (ghi một lần) đổi, chờ 300 ms sau thay đổi cuối. Kết quả nằm trong `ulPreview`; lỗi thì để rỗng, không chặn việc lưu.
- **Màn Ghi bổ sung / Sửa lần uống:** ngay trên nút Lưu, khi `ulPreview` không rỗng, hiện khung hổ phách:
  - dòng "Sau lần này sẽ vượt giới hạn an toàn:";
  - mỗi chất một dòng "Kẽm 80 / 40 mg (vượt 100%)", trong đó số và cụm vượt màu đỏ.

  Nút Lưu vẫn bấm được; sau khi lưu vẫn có bảng phản hồi như hiện nay.

### C. Tên sản phẩm trong lưu ý lịch

- `GroupedScheduleNotice` thêm `occurrences`: danh sách `(productIds, timeOfDay)` không lặp, theo giờ tăng dần. `group()` giữ nguyên `timesOfDay`.
- `TodayViewModel.noticeDetail(GroupedScheduleNotice)` trả các lần liên quan (tên sản phẩm, giờ); widget dựng chuỗi theo mẫu "Canxi Carbonat 600 + Sắt 18 lúc 07:15; Canxi Carbonat 600 lúc 19:00" (ViewModel không dùng chuỗi giao diện):
  - tên lấy từ kho sản phẩm (`_catalog.products`);
  - sản phẩm đã xóa thì ghi "Sản phẩm đã xóa".
- Chuỗi này thay "Lịch lúc 07:15 · 19:00" ở bảng chuông và ở màn sửa lịch nếu màn đó đang dùng cùng chuỗi.

### D. Ẩn thẻ đã đọc; chuông và huy hiệu

Bản đầu (thẻ Lưu ý lịch thu thành một dòng mở bảng chuông, nút "Đã hiểu" trong bảng) đã code ở PR #109 rồi bỏ theo góp ý của chủ dự án; bản dưới thay thế.

**"Đã đọc"** của từng mục:
- Lưu ý lịch: bấm "Đã hiểu" trên thẻ Lưu ý lịch ở Hôm nay. **Đổi 02/01/2027 (chủ dự án yêu cầu):** nhớ **theo loại lưu ý** (mã quy tắc, vd. "canxi mỗi lần không quá 500 mg") và nhớ luôn: loại đã hiểu không lên Hôm nay nữa dù đổi giờ hay đổi sản phẩm, chỉ còn trong chuông, không tính vào huy hiệu (`acknowledgeScheduleNotices`, `acknowledged_notices.dart`). Giá trị lưu của bản cũ (kèm giờ và sản phẩm) vẫn được tính. Trước đó nhớ cả bộ lưu ý, lịch đổi thì hiện lại.
- Chất vượt giới hạn, một trong các cách:
  - mở Chi tiết chất của chất đó từ bất kỳ đâu (thẻ vượt giới hạn, bảng chuông, danh sách vi chất, bộ lọc) khi đang xem hôm nay và chất đó đang vượt (vitamin A, folate: tính cho chất giới hạn retinol, axit folic);
  - bảng phản hồi sau khi ghi báo chất đó mới vượt. Bảng này che màn và chỉ đóng bằng "Đã hiểu" hoặc vuốt xuống, nên app ghi đã đọc ngay khi lưu lần ghi (repository ghi món, ghi bổ sung), chỉ khi lần ghi thuộc hôm nay.

  Ghi theo ngày và chất vào trạng thái giao diện (khóa mới `seen_ul_nutrients`, giá trị "{ngày}|{chất},{chất}"; ngày khác thì coi như chưa đọc chất nào). Không đổi lược đồ CSDL.
- Chỉ mở bảng chuông thì **không** tính là đã đọc.
- Lịch sinh **loại** lưu ý chưa từng "Đã hiểu": thẻ hiện riêng loại đó, huy hiệu chỉ đếm loại đó (đổi 02/01/2027 (chủ dự án yêu cầu); trước đó tính theo cả bộ).

**Thẻ Lưu ý lịch (tab Hôm nay):** như trước PR #109 (`CollapsibleScheduleNote`): xem trước 1 mục, "Xem thêm {n} lưu ý" / "Thu gọn", nút "Đã hiểu"; dòng chi tiết ghi tên sản phẩm (mục C).
- Bấm "Đã hiểu": thẻ **ẩn hẳn** (không còn dòng thu gọn "Lưu ý lịch (n)" như trước). Xem lại qua chuông.
- Có loại lưu ý mới: thẻ hiện riêng loại đó.

**Thẻ vượt giới hạn (tab Hôm nay):** như hiện nay, nhưng chỉ xét các chất **chưa đọc** hôm nay: thẻ hiện chất vừa vượt gần nhất trong số đó (`latestUlCrossing` trên các cờ chưa đọc). Mọi chất vượt đã đọc thì không có thẻ.
- Đã đọc kẽm, sau đó sắt mới vượt: thẻ hiện sắt.
- Chất đã đọc tăng thêm: không hiện lại (bảng phản hồi sau khi ghi và khung báo trước ở mục B đã báo).
- Chất đã đọc, hết vượt rồi vượt lại mà không có bảng phản hồi (ghi từ nút trên thông báo): bỏ dấu đã đọc, thành chưa đọc (sửa 05/12/2026).
- Ngày mới: mọi chất thành chưa đọc.

**Chuông:** hiện khi xem hôm nay, đã đọc xong dữ liệu, và có ít nhất một chất vượt hoặc một lưu ý lịch, **kể cả đã đọc**.
- Huy hiệu: số chất vượt chưa đọc + số lưu ý chưa "Đã hiểu" (đã gộp theo quy tắc). Bằng 0 thì chuông không có huy hiệu.
- Màu huy hiệu như hiện nay: đỏ khi còn chất vượt chưa đọc, hổ phách khi chỉ còn lưu ý chưa hiểu.
- Nhãn trợ năng nói cả số chưa đọc.

**Bảng chuông:** giữ như trước PR #109 (đủ hai phần, cập nhật theo thời gian thực, **không** có nút "Đã hiểu"), thêm dòng nguồn (A) và tên sản phẩm (C). Chạm một chất: ghi đã đọc chất đó rồi mở Chi tiết chất (như hiện nay).

### Lỗi và biên

- A: không có hồ sơ thì không có cờ. Folate, vitamin A: cờ là của chất giới hạn (axit folic, retinol) nên tách theo chất đó.
- B: giờ lần uống ở ngày cũ thì tính theo ngày đó. Đổi ngày khi đang mở màn thì xem trước theo ngày mới. Chưa chọn sản phẩm hoặc số khẩu phần không hợp lệ thì không xem trước.
- C: hai sản phẩm trùng tên vẫn ghi cả hai.
- D: không có chất vượt và lưu ý thì không có chuông (như today-alerts-bell). Ghi "đã đọc" lỗi thì bỏ qua (thẻ vẫn hiện, lần sau ghi lại). Xem ngày cũ: không chuông, không thẻ (như hiện nay).

## Tiêu chí đạt

- [x] A: phốt pho 4.796 mg, gồm 600 mg từ bổ sung và còn lại từ món ăn: thẻ và bảng có "Từ bổ sung 600 mg · từ món ăn 4196 mg" và câu khuyên cũ. Chỉ từ món ăn: "Tất cả từ món ăn" và câu món ăn, không có "Xem lại liều bổ sung". Magie (phạm vi chỉ bổ sung): không có dòng tách (test đơn vị và màn).
- [x] B: đã uống kẽm 30 mg; chọn sản phẩm kẽm 50 mg rồi chờ 300 ms thì khung hổ phách có "Kẽm 80 / 40 mg (vượt 100%)". Đổi về 0,5 khẩu phần (55 mg) thì vẫn vượt; sản phẩm 5 mg thì khung biến mất. Sửa lần uống không bị tính hai lần. Lưu vẫn được (test ViewModel và màn).
- [x] C: lịch canxi 07:15 và sắt 07:15 cùng quy tắc: chi tiết "Canxi Carbonat 600 + Sắt 18 lúc 07:15" (test đơn vị và màn).
- [ ] D (test màn):
  - lưu ý lịch: thẻ xem trước 1 mục, Xem thêm / Thu gọn; "Đã hiểu" thì thẻ ẩn hẳn, chuông vẫn hiện, không huy hiệu; bảng chuông vẫn có lưu ý và không có nút "Đã hiểu"; đổi lịch hay sản phẩm mà cùng loại lưu ý thì thẻ và huy hiệu không hiện lại, loại mới thì thẻ chỉ hiện loại mới;
  - kẽm vượt: thẻ hiện kẽm, huy hiệu 1. "Xem chi tiết" rồi quay lại: không thẻ, chuông không huy hiệu. Sắt mới vượt: thẻ hiện sắt, huy hiệu 1. Chạm sắt trong bảng chuông rồi quay lại: không thẻ, không huy hiệu;
  - chỉ mở bảng chuông rồi đóng: thẻ và huy hiệu giữ nguyên;
  - ghi bổ sung làm kẽm mới vượt (bảng phản hồi hiện): về Hôm nay không có thẻ kẽm, chuông không huy hiệu;
  - mở Kẽm từ danh sách vi chất ở Hôm nay rồi quay lại: không thẻ, không huy hiệu;
  - sang ngày mới (đổi giờ giả lập): chất vượt lại thành chưa đọc.
- [x] Engine, gói dữ liệu, fixtures không đổi.

## Ngoài phạm vi

Các đề xuất còn lại:
- 3: gỡ cảnh báo do dạng chưa rõ;
- 4: nghi nhập nhầm đơn vị;
- 5: cờ lịch dự kiến vượt;
- 7: nút đổi giờ;
- 8: "Đã hiểu" theo từng lưu ý (đã làm theo loại lưu ý 02/01/2027);
- 10: thời điểm bắt đầu vượt.
