# Đặc tả: Kho dùng chung trong nhà

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/kho-dung-chung.md](../design/kho-dung-chung.md)
Thứ tự: [plan](../plan.md) mục 2, dòng "Gia đình", giai đoạn 1. [Rà soát tính năng 11/12/2026](../audit-tinh-nang-2026-12-11.md) từng dời "một hộp nhiều người" sang làm cùng nhiều hồ sơ. Ngày 20/12/2026 chủ dự án chốt lại: đây là một tính năng tùy chọn, bật ở tab Tôi, để xem tình trạng dùng chung kho vi chất trên một điện thoại. Không làm nhiều hồ sơ đầy đủ, không đồng bộ giữa nhiều máy. Cùng ngày chủ dự án thêm:
- Người nhà có hồ sơ vắn tắt (tên, tuổi, giới), nhập nhanh, để cảnh báo lịch vượt giới hạn an toàn.
- Thời gian biểu của người nhà quản lý tập trung ở một chỗ, tách khỏi thời gian biểu của chủ máy. Code dùng lại widget đang có.
- Chủ máy sửa được lịch sử uống ngày cũ của người nhà.

## Mục tiêu

Người am hiểu vi chất trong nhà mua thuốc bổ về cho cả nhà, nhập mọi hộp vào kho trên điện thoại của mình, rồi đặt lịch uống cho từng người: loại nào, giờ nào, bao nhiêu. App trừ kho theo lịch của mọi người và cho biết mỗi hộp còn bao nhiêu, ai đang dùng, khi nào hết. Lịch của người nhà nào vượt giới hạn an toàn theo tuổi và giới của họ thì app báo, giống như với lịch của chủ máy.

## Người dùng và tình huống

- Chị Lan (chủ máy) mua canxi, vitamin D, omega-3, sắt về cho cả nhà 4 người. Chị bật "Kho dùng chung" trong tab Tôi và thêm người nhà:
  - "Anh Minh", nam 38 tuổi;
  - "Mẹ", nữ 66 tuổi;
  - "Bé Na", nữ 20 tuổi.
- Chị đặt lịch cho từng người:
  - Mẹ: canxi 1 viên lúc 08:00 và 20:00.
  - Anh Minh: omega-3 2 viên lúc 12:00.
  - Bé Na: sắt 1 viên thứ 2, 4, 6.
  - Chị: vitamin D 1 viên lúc 07:00.
- Mở tab Kho, chị thấy hộp canxi còn 38 viên, chỉ Mẹ dùng, 2 viên mỗi ngày, hết khoảng 19 ngày nữa. Hộp vitamin D còn đủ hơn 2 tháng.
- Chị thêm cho Mẹ viên vitamin D 4.000 IU lúc 08:00, cộng với viên canxi có vitamin D. App báo lịch của Mẹ vượt giới hạn an toàn vitamin D, trước khi lưu (giống bảng cảnh báo khi chị đặt lịch cho mình).
- Mặc định ai cũng uống đúng lịch. Cuối tuần Mẹ nhắc: thứ ba không uống canxi tối, thứ năm không uống cả ngày. Chị mở lịch sử uống của Mẹ, chọn thứ ba, đánh dấu liều 20:00 là "Không uống". Rồi chọn thứ năm, bấm nút "Không uống" cạnh ngày. Hộp canxi được cộng lại 3 viên.
- Chị tắt "Kho dùng chung": app trở lại như hiện nay. Người nhà và lịch được giữ nguyên, nhưng ngừng trừ kho cho tới khi bật lại.

## Ràng buộc

- Theo [AGENTS.md](../../AGENTS.md):
  - Dữ liệu chỉ ở trên máy, trong CSDL mã hóa.
  - Không máy chủ, không SDK mới, không thêm chuẩn.
  - Không đổi cách tính của engine, không quảng cáo.
- **Tắt là mặc định.** Khi tắt, mọi màn giống hệt hiện nay. Đây là tính năng thêm, không đổi luồng của người chỉ dùng cho mình.
- **Hồ sơ vắn tắt của người nhà, chỉ hỏi cái cần để cảnh báo:**
  - Tên gọi, tuổi, giới.
  - Một câu mang thai hoặc cho con bú, chỉ khi là nữ.
  - Câu chế độ thận trọng.
  - **Không hỏi chiều cao, cân nặng**: người nhà không có nhật ký ăn nên không có mục tiêu calo, hai số này không dùng tới.
  - Không hỏi tên bệnh, tên thuốc, như màn Điều kiện của chủ máy.
- **Điều kiện như chủ máy:** chỉ người nhà từ 18 tuổi, không mang thai, không cho con bú mới được so với giới hạn an toàn.
  - Người chưa đủ điều kiện vẫn thêm được để trừ kho, nhưng không có cảnh báo cho họ.
  - App **không lưu tuổi, giới hay câu trả lời** của người đó, chỉ lưu tên gọi kèm dấu "chưa so giới hạn". Giống màn Điều kiện: không đủ điều kiện thì không lưu gì.
- **Chế độ thận trọng của người nhà:** như của chủ máy. Màn của người đó có dòng nhắc chung; không điều chỉnh số.
- **Chỉ so với giới hạn an toàn, theo lịch:**
  - Dùng đúng phép kiểm "lịch vượt giới hạn" đang có cho chủ máy: tổng lượng một ngày theo lịch, đúng phạm vi từng chất. Ví dụ: magie chỉ tính bổ sung, vitamin A chỉ retinol, folate chỉ axit folic.
  - **Không** có % mức khuyến nghị, không cảnh báo theo lượng đã ghi, không có thông báo, không vào chuông cảnh báo ở Hôm nay của chủ máy.
- **Đồng ý của người nhà** ([plan](../plan.md) mục 5; Luật 91/2025/QH15): tuổi, giới và lịch uống của người nhà là dữ liệu sức khỏe của họ.
  - Khi thêm người nhà, chủ máy phải tích ô "{tên} đồng ý cho tôi nhập tuổi, giới và lịch uống của {tên} vào app". Ô không tích sẵn, không tích thì không lưu được.
  - App lưu ngày tích ô.
  - Xóa người nhà thì xóa mọi dữ liệu của người đó trên máy.
- **Số liệu của chủ máy không đổi:** lần uống của người nhà không tính vào lượng nạp, cảnh báo, lịch sử 30 ngày, báo cáo hay widget của chủ máy.
- Theo kiến trúc: màn chỉ ghép thành phần của `design_system`; ViewModel không import `material_ui`; test kiểm toán không thêm vi phạm.

## Nguồn

- Giới hạn an toàn theo nhóm tuổi và giới: NASEM, đã có trong gói dữ liệu. Không thêm số mới.
- Bốn điểm sau là **quy tắc của app**:
  - Tối đa 5 người nhà, ngoài chủ máy.
  - Lần uống theo lịch của người nhà tự trừ kho khi tới giờ.
  - Ngày dự kiến hết tính theo lịch của mọi người.
  - Tuổi người nhà tự tăng mỗi 12 tháng. Trong 12 tháng trước một mốc đổi nhóm thì lấy giới hạn thấp hơn của hai nhóm, như hồ sơ chủ máy ([plan](../plan.md) mục 4).

## Thiết kế kỹ thuật

### Dữ liệu (lược đồ v17)

- **Bảng mới `household_members`:**

  | Cột | Kiểu, ràng buộc | Ghi chú |
  |---|---|---|
  | `id` | khóa chính | |
  | `name` | 1–20 ký tự, không trùng giữa người còn dùng | |
  | `color` | 0–5 | Chỉ số màu của `design_system` |
  | `consented_at` | mili giây UTC, không null | Ngày chủ máy tích ô đồng ý của người nhà |
  | `limits_checked` | 0 hoặc 1 | 1 nếu đủ điều kiện so giới hạn |
  | `age_years`, `age_entered_on` | null khi `limits_checked = 0` | |
  | `sex` | `male` hoặc `female`, null khi `limits_checked = 0` | |
  | `caution`, `caution_answered_on` | null khi `limits_checked = 0` | |
  | `created_at`, `updated_at` | | |

  - Ràng buộc `CHECK`: có đủ tuổi, giới và câu thận trọng khi và chỉ khi `limits_checked = 1`.
  - Tuổi trong khoảng 18–120.
  - Chủ máy không có dòng trong bảng này; mọi chỗ khác ghi chủ máy là `member_id IS NULL`.
- **Thêm cột `member_id INTEGER` (null là chủ máy):**
  - `schedule_sets`: mỗi người nhà có đúng một thời gian biểu riêng, tạo khi thêm người. Lịch thuộc người nhà theo thời gian biểu của nó, không thêm cột ở `schedules` (khi code: đủ nhanh với chỉ mục `schedule_sets_member`).
  - `dose_entries`.
- **Lần uống của người nhà:**
  - Có `dose_entries`, `dose_occurrences`, `dose_box_deductions` như của chủ máy, nên trừ hộp đúng quy tắc hiện có: hộp mở trước, hạn gần trước.
  - **Không ghi `intake_lines`.** Vì vậy mọi truy vấn lượng nạp, cảnh báo, lịch sử của chủ máy tự động không thấy lần uống của người nhà.
  - Lần tự trừ theo lịch ghi trạng thái `taken` như lần chủ máy đánh dấu đã uống, không thêm trạng thái mới (khi code: không phải tạo lại bảng `dose_occurrences`). "Không uống" là `skipped`.
- **Cài đặt:** thêm `settings.household_enabled` (0 hoặc 1, mặc định 0) và `settings.household_since` (lúc bật gần nhất, ngày và giờ địa phương, để không trừ bù quãng đã tắt).
- **Di chuyển:**
  - Mọi cột mới nhận null, tức là thuộc chủ máy. Không đổi dữ liệu hiện có.
  - Chạy trong một giao dịch; lỗi thì giữ bản cũ và báo lỗi theo luồng nâng lược đồ hiện có.

### Interface

- **Engine (`health_engine`):**
  - Các hàm giới hạn an toàn (`ulFor`, `checkUlSchedule`, chọn nhóm tham chiếu) hiện nhận `Profile` đầy đủ, nhưng chỉ đọc tuổi, giới và giai đoạn.
  - Tách thành kiểu `DriSubject` gồm tuổi, giới, giai đoạn; `Profile` có `DriSubject` của nó.
  - **Không đổi cách tính**, không đổi fixtures, không đổi `reference_engine.py`. Test: cùng tuổi và giới thì `DriSubject` và `Profile` cho cùng kết quả trên mọi ca hiện có.
- **`JournalRepository`:**
  - Người nhà:
    - `householdMembers()`;
    - `addHouseholdMember(...)`, `updateHouseholdMember(...)`: hồ sơ vắn tắt, ngày đồng ý;
    - `deleteHouseholdMember(id)`.
  - Bật tắt: `setHouseholdEnabled(bool)`.
  - Lần uống của người nhà:
    - `forMember(memberId)`: cùng repository trong phạm vi một người nhà (cùng kết nối, hàng chờ ghi, luồng sự kiện). Lịch, thời gian biểu, lần theo lịch, lần uống đọc và ghi qua đây; màn Thêm giờ, Sửa giờ và đường trừ, trả kho hiện có dùng lại nguyên vẹn;
    - `deductDueMemberDoses(now)`: trừ các lần đã tới giờ mà chưa đánh dấu, từ `household_since` (và lúc thêm người) tới `now`, tối đa 366 ngày. Lần tới giờ trước mốc này không trừ; lịch không giờ cố định tính cả ngày của mốc. Chạy khi mở hoặc quay lại app, khi mở các màn kho dùng chung, lúc 0 giờ, và đúng giờ của lần kế tiếp khi app đang mở (hẹn giờ ở tiền cảnh, tính lại khi lịch đổi);
    - đổi một lần, hay mọi lần của một ngày, trong một giao dịch (`HouseholdRepository.setTaken` của app): bỏ dấu cũ qua `clearOccurrence` (lần đã uống thì xóa lần uống, trả kho về đúng hộp), rồi `skipOccurrence` hoặc `recordDose` kèm lần theo lịch.
  - Các hàm đọc lịch, lần uống hiện có của chủ máy lọc `member_id IS NULL`. Dự báo kho (`listProducts`) đọc lịch của mọi người khi đang bật; hôm nay bỏ các lần của người nhà tới giờ trước mốc bắt đầu tự trừ (cùng điều kiện với `deductDueMemberDoses`).
- **`ScheduleSafetyUseCase`:** `ulFlags`, `worstUlFlags`, `worstUlReport` nhận `DriSubject` thay vì `Profile`, nên dùng được cho chủ máy lẫn người nhà. Người nhà có `limits_checked = 0` thì không gọi, không có cờ.
- **`stock_forecast`:** không đổi cách tính. Chỗ gọi truyền lịch của mọi người đang bật thay vì chỉ của chủ máy; hàm hiện có đã cộng mọi lịch của một sản phẩm.
- **Trừ tự động** chạy trong app ở tiền cảnh, không thêm việc chạy nền:
  - Mở app sau nhiều ngày thì trừ bù mọi lần đã qua trong 366 ngày gần nhất, tính từ `household_since` và từ ngày bắt đầu của lịch. Lần cũ hơn không tự trừ: ở lịch sử uống hiện như không uống, tích vào thì mới ghi.
  - Không trừ hai lần nhờ khóa `(schedule_id, day)` của `dose_occurrences`.

### Luồng xử lý

1. **Bật** bằng công tắc trên dòng "Kho dùng chung" (Tôi → Hồ sơ và lịch sinh hoạt; chủ dự án đổi 20/12/2026, bỏ công tắc ở màn Kho dùng chung). Màn Kho dùng chung mở từ tab Bổ sung; chưa có người nhà thì hiện chữ giải thích và nút Thêm người nhà.
2. **Thêm người nhà**, nhập nhanh trên một màn:
   - Tên gọi, tuổi và giới trên cùng một hàng.
   - Hai câu có/không (mang thai hoặc cho con bú, chỉ khi là nữ; thận trọng) là nút chọn nhỏ.
   - Ô đồng ý.
   - Màu tự chọn màu chưa ai dùng, đổi được.
   - Dưới 18 tuổi, hoặc trả lời có ở câu mang thai, cho con bú: hiện dòng "Không so giới hạn an toàn cho {tên}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {tên} vẫn dùng kho chung được."
   - Lưu: chỉ tên, màu, ngày đồng ý, `limits_checked = 0`.
3. **Đặt lịch cho người nhà** ở màn thời gian biểu của từng người (mở từ thẻ "Thời gian biểu của {tên}" ở tab người đó):
   - Màn riêng, tách khỏi "Thời gian biểu uống" của chủ máy. Chỉ người đó: các giờ của họ và nút Thêm giờ.
   - Code dùng lại dòng giờ của màn chủ máy.
   - Thêm giờ, Sửa giờ dùng màn hiện có, không có phần nhắc giờ.
   - Dòng "Tổng các chất theo lịch" mở tổng mỗi chất theo lịch của người đó ([đặc tả](tong-chat-theo-lich.md), 30/12/2026).
   - Lưu mà lịch vượt giới hạn của người đó thì hiện bảng cảnh báo hiện có, với tên người nhà ở tiêu đề. Vẫn lưu được, như với lịch của chủ máy.
4. **Xem tình trạng** ở màn "Kho dùng chung" (chủ dự án đổi 20/12/2026): mỗi người nhà một tab, tab cuối "+" thêm người nhà.
   - Tab có dấu cảnh báo khi lịch của người đó vượt giới hạn; trong tab có thẻ "Lịch của {tên} vượt giới hạn an toàn: {chất}".
   - Sản phẩm dùng chung xem ở danh sách Sản phẩm của tab Bổ sung (dòng ai dùng, bộ lọc Dùng chung); ngày dự kiến hết đã tính cả người nhà.
5. **Sửa lịch sử uống** (tab của người đó → Lịch sử uống):
   - Chọn được mọi ngày từ lúc bật tính năng tới hôm nay. Mặc định ai cũng uống đúng lịch, nên mỗi lần đã qua giờ là "Đã uống".
   - Đổi một lần sang "Không uống": trả lại đúng hộp đã trừ, như khi xóa lần uống của chủ máy hiện nay. Hộp đã dùng hết thì mở lại.
   - Nút "Không uống" cạnh hàng chọn ngày: đổi mọi lần của ngày đó (khi đã đổi hết thì nút là "Đã uống").
   - Đổi "Không uống" về "Đã uống": trừ lại theo quy tắc trừ kho hiện có, tính trên các hộp lúc sửa.
   - Mỗi lần đổi có Hoàn tác.
6. **Sửa hồ sơ người nhà** (menu ⋮ → Sửa thông tin):
   - Đổi được tên, màu, tuổi, giới, các câu hỏi. Không phải tích lại ô đồng ý.
   - Thành không đủ điều kiện thì xóa tuổi, giới, câu trả lời; đủ điều kiện lại thì nhập lại.
7. **Tắt:**
   - Ngừng trừ tự động. Lịch của người nhà ngừng tính vào ngày dự kiến hết.
   - Người nhà và lịch được giữ lại.
   - Bật lại thì chỉ trừ từ lúc bật lại.
8. **Xóa người nhà:**
   - Xác nhận, rồi xóa hồ sơ, thời gian biểu, lịch và lần uống của người đó.
   - Không hoàn lại số đã trừ vào hộp, vì thuốc đã uống thật.
9. **Xóa toàn bộ dữ liệu, rút đồng ý của chủ máy, sao lưu:**
   - Người nhà nằm trong CSDL nên được xóa, sao lưu và khôi phục cùng mọi dữ liệu khác.
   - Khôi phục bản sao lưu cũ thì lên v17 như nâng cấp.
10. **Xuất dữ liệu ([report-export](report-export.md)):** chỉ dữ liệu của chủ máy như hiện nay. Thêm xuất riêng cho người nhà để sau, nếu cần.

### Lỗi và biên

- **Trả lại vào hộp đã bị xóa:** không còn hộp để trả, nên đổi trạng thái mà không đổi kho (dòng trừ kho đi theo hộp đã xóa). Bản đầu không có dòng phụ riêng cho trường hợp này.
- **Sửa ngày cũ có lịch đã sửa sau đó:** lịch sử theo lịch đang có hiệu lực vào ngày đó (`valid_from`, `valid_to`), như lịch của chủ máy.
- **Hộp hết khi tới lần trừ:** lấy hộp kế tiếp. Không còn hộp thì ghi lần uống không trừ kho, như quy tắc hiện có, và kho báo hết.
- **Sản phẩm bị ẩn hoặc xóa khi người nhà còn lịch:** dùng đúng quy tắc hiện có cho lịch của chủ máy.
- **Đổi múi giờ, đổi giờ máy:** ngày và giờ tới hạn tính như lịch của chủ máy hiện nay.
- **Sản phẩm có dòng chưa xác nhận hoặc dạng chưa rõ:** tính giới hạn như cho chủ máy (dạng chưa rõ lấy cách thận trọng nhất).
- **Người nhà qua mốc đổi nhóm tuổi:** tính như hồ sơ chủ máy.
- **Đủ 5 người nhà:** nút Thêm tắt, kèm dòng giải thích. Tên gọi trùng hoặc rỗng thì báo ngay tại ô nhập.

## Tiêu chí đạt

- [ ] Nâng từ v16 có dữ liệu lên v17: mọi số ở Hôm nay, Kho, Lịch, lịch sử 30 ngày giống hệt trước. Test chạy trên CSDL bộ nhớ và CSDL mã hóa.
- [ ] Tắt (mặc định): không màn nào khác hiện nay. Test các màn chính so với bản trước.
- [ ] Engine: `DriSubject` và `Profile` cùng tuổi, giới cho cùng giới hạn trên mọi ca của fixtures; fixtures và `reference_engine.py` không đổi.
- [ ] Mẹ, nữ 66 tuổi, có lịch tổng vitamin D vượt giới hạn: lưu lịch hiện bảng cảnh báo, thẻ của Mẹ có dòng "Lịch vượt giới hạn". Cùng lịch đó của Bé Na, nữ 20 tuổi, cũng báo theo đúng nhóm. Lịch dưới giới hạn thì không báo.
- [ ] Người nhà 16 tuổi, hoặc nữ đang mang thai: thêm được, không có cảnh báo; CSDL không có tuổi, giới hay câu trả lời của người đó.
- [ ] Không tích ô đồng ý thì không lưu được người nhà; tích thì lưu ngày đồng ý.
- [ ] Mẹ có lịch canxi 1 viên lúc 08:00 và 20:00 trên hộp 40 viên. Lúc 20:05 mở app thì hộp còn 38 viên; mở lại không trừ thêm.
- [ ] Mở app sau 3 ngày không mở: trừ bù đúng 6 lần. Không trừ quãng trước khi bật hay quãng đã tắt.
- [ ] Lần uống và cảnh báo của người nhà không làm đổi lượng nạp, cảnh báo, chuông, lịch sử 30 ngày, báo cáo hay widget của chủ máy.
- [ ] Ngày dự kiến hết tính cả lịch của mọi người đang dùng sản phẩm. Ví dụ: chủ máy 1 viên mỗi ngày, Mẹ 1 viên mỗi ngày, hộp 40 viên thì hết sau 20 ngày.
- [ ] Sửa lịch sử ngày cũ:
  - Thứ ba tuần trước đổi liều 20:00 sang "Không uống" thì cộng lại đúng lượng vào đúng hộp đã trừ hôm đó; Hoàn tác trừ lại.
  - Nút "Không uống" cạnh hàng chọn ngày đổi mọi lần của ngày đó.
  - Chọn được từ ngày thêm người nhà tới hôm nay, kể cả khi đã tắt rồi bật lại; không chọn được ngày mai. Xem lịch sử không tự trừ kho.
  - Hộp đã dùng hết thì mở lại; hộp đã xóa thì không đổi kho. Thông báo nhỏ ghi đúng lượng thực đã trả hay đã trừ; kho không đổi thì chỉ báo đã đổi trạng thái.
- [ ] Thời gian biểu người nhà không hiện ở màn "Thời gian biểu uống" của chủ máy; lịch của chủ máy không hiện ở màn thời gian biểu của người nhà. Bật, tắt thời gian biểu của chủ máy không đổi lịch người nhà.
- [ ] Xóa người nhà: xóa hồ sơ, lịch, lần uống; số còn trong hộp giữ nguyên; ngày dự kiến hết tính lại. Tối đa 5 người nhà, tên gọi không trùng.
- [ ] Không có thông báo hay báo thức nào cho người nhà. Kiểm toán quyền riêng tư hiện có không thêm ngoại lệ.
- [ ] Sao lưu rồi khôi phục giữ đủ người nhà, lịch và lần trừ.
- [ ] Cập nhật [chính sách quyền riêng tư](../privacy-policy.md) và chữ trong app: chủ máy có thể nhập tuổi, giới, lịch uống của người nhà khi người nhà đồng ý; dữ liệu đó chỉ ở trên máy và xóa được.
- [ ] Test kiểm toán kiến trúc không thêm vi phạm. Màn mới qua kiểm trợ năng của `pumpApp`.

## Ngoài phạm vi

- Chiều cao, cân nặng, mục tiêu calo, % mức khuyến nghị của người nhà.
- Nhật ký ăn, nước, buổi tập của người nhà.
- Người nhà dưới 18 tuổi, mang thai, cho con bú được so giới hạn: thuộc giai đoạn 2, cùng hồ sơ trẻ em.
- Đồng bộ kho giữa nhiều máy hoặc nhiều tài khoản.
- Nhắc giờ cho người nhà.
- Lưu ý lịch trái quy tắc (ví dụ uống cách giờ) cho lịch của người nhà.

## Câu hỏi đã chốt

Chủ dự án duyệt theo đề xuất ngày 20/12/2026.

Lần 1, 5 câu:

1. Lần uống của người nhà tự trừ kho khi tới giờ; ai bỏ liều thì chủ máy đánh dấu "Không uống".
2. Không nhắc giờ cho người nhà.
3. Tối đa 5 người nhà, ngoài chủ máy.
4. Làm trong MVP.
5. Sửa dòng "Gia đình" của plan: kho dùng chung trong nhà (giai đoạn 1, tùy chọn); nhiều hồ sơ đầy đủ (giai đoạn 2, cùng hồ sơ trẻ em); bỏ kho chung nhiều tài khoản.

Lần 2, sau khi chủ dự án yêu cầu người nhà có hồ sơ vắn tắt:

6. Tuổi và giới dùng để cảnh báo lịch vượt giới hạn an toàn, không có % mức khuyến nghị.
7. Không hỏi chiều cao, cân nặng.
8. Khi thêm người nhà phải tích ô "đã được người nhà đồng ý", ô không tích sẵn, app lưu ngày.
9. Người nhà qua điều kiện vắn tắt (từ 18 tuổi, không mang thai, không cho con bú, câu thận trọng). Chưa đủ điều kiện thì vẫn dùng kho chung, không cảnh báo, không lưu tuổi, giới.

Lần 3, chủ dự án yêu cầu:

10. Thông tin người nhà nhập nhanh trên một màn.
11. Thời gian biểu của người nhà quản lý tập trung ở một màn riêng, tách khỏi của chủ máy; code dùng lại widget.
12. Sửa được lịch sử uống ngày cũ: mặc định uống đúng lịch, người nhà nhắc hôm nào không uống thì chủ máy sửa.
