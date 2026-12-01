# Đặc tả: Cải thiện cảnh báo vượt giới hạn và lưu ý lịch, đợt 1

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/alerts-improve-1.md](../design/alerts-improve-1.md)
Thứ tự MVP: mục 79 trong docs/status.md

## Mục tiêu

Cảnh báo đúng ngữ cảnh hơn, báo trước khi xảy ra, và lưu ý lịch dễ hiểu, ít chiếm chỗ. Đây là 4 mục chủ dự án chọn ngày 01/12/2026 trong 10 đề xuất cải thiện (mục 1, 2, 6, 9):

- **A.** Cảnh báo vượt giới hạn ghi rõ lượng đến từ bổ sung và từ món ăn; câu khuyên đổi theo nguồn.
- **B.** Báo trước khi lưu lần uống bổ sung nếu lần đó làm vượt giới hạn.
- **C.** Lưu ý lịch ghi tên sản phẩm, không chỉ giờ.
- **D.** Thẻ Lưu ý lịch ở tab Hôm nay thu thành một dòng, mở bảng của chuông.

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
- **Thẻ vượt giới hạn** (tab Hôm nay) và **mỗi mục trong bảng chuông** thêm dòng xám "Từ bổ sung {a} · từ món ăn {b}" (hoặc "· từ thực phẩm tăng cường {b}"), khi tách được và cả hai phần lớn hơn 0. Chỉ một phần lớn hơn 0 thì ghi "Tất cả từ món ăn" hoặc "Tất cả từ bổ sung".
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

### D. Thẻ Lưu ý lịch thành một dòng

- **Tab Hôm nay**, thay `CollapsibleScheduleNote` bằng một dòng chạm được "{n} lưu ý lịch hôm nay" có icon ⓘ và mũi tên ›.
  - Chạm mở bảng chuông, cuộn sẵn tới phần lưu ý.
  - Chưa "Đã hiểu": icon và viền hổ phách. Đã hiểu: xám.
- **Bảng chuông, phần lưu ý:** thêm nút chữ "Đã hiểu" khi còn lưu ý chưa hiểu. Bấm thì giống "Đã hiểu" cũ: ghi chữ ký bộ lưu ý (`dismissScheduleNotices`), nên chuông bỏ đếm các lưu ý này. Bảng vẫn mở và vẫn hiện lưu ý.
- `CollapsibleScheduleNote` còn dùng ở chỗ khác thì giữ widget; không còn chỗ dùng thì xóa.

### Lỗi và biên

- A: không có hồ sơ thì không có cờ. Folate, vitamin A: cờ là của chất giới hạn (axit folic, retinol) nên tách theo chất đó.
- B: giờ lần uống ở ngày cũ thì tính theo ngày đó. Đổi ngày khi đang mở màn thì xem trước theo ngày mới. Chưa chọn sản phẩm hoặc số khẩu phần không hợp lệ thì không xem trước.
- C: hai sản phẩm trùng tên vẫn ghi cả hai.
- D: không có lưu ý thì không có dòng.

## Tiêu chí đạt

- [x] A: phốt pho 4.796 mg, gồm 600 mg từ bổ sung và còn lại từ món ăn: thẻ và bảng có "Từ bổ sung 600 mg · từ món ăn 4196 mg" và câu khuyên cũ. Chỉ từ món ăn: "Tất cả từ món ăn" và câu món ăn, không có "Xem lại liều bổ sung". Magie (phạm vi chỉ bổ sung): không có dòng tách (test đơn vị và màn).
- [x] B: đã uống kẽm 30 mg; chọn sản phẩm kẽm 50 mg rồi chờ 300 ms thì khung hổ phách có "Kẽm 80 / 40 mg (vượt 100%)". Đổi về 0,5 khẩu phần (55 mg) thì vẫn vượt; sản phẩm 5 mg thì khung biến mất. Sửa lần uống không bị tính hai lần. Lưu vẫn được (test ViewModel và màn).
- [x] C: lịch canxi 07:15 và sắt 07:15 cùng quy tắc: chi tiết "Canxi Carbonat 600 + Sắt 18 lúc 07:15" (test đơn vị và màn).
- [x] D:
  - tab Hôm nay không còn `CollapsibleScheduleNote`, có dòng "2 lưu ý lịch hôm nay"; chạm mở bảng chuông ở phần lưu ý;
  - bấm "Đã hiểu" trong bảng thì chuông bỏ đếm và dòng chuyển xám (test màn).
- [x] Engine, gói dữ liệu, fixtures không đổi.

## Ngoài phạm vi

Các đề xuất còn lại:
- 3: gỡ cảnh báo do dạng chưa rõ;
- 4: nghi nhập nhầm đơn vị;
- 5: cờ lịch dự kiến vượt;
- 7: nút đổi giờ;
- 8: "Đã hiểu" theo từng lưu ý;
- 10: thời điểm bắt đầu vượt.
