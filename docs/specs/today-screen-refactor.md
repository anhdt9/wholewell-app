# Đặc tả: tách màn Hôm nay (hiệu năng và bảo trì)

Trạng thái: Đã duyệt
Thiết kế UX: không cần (giao diện, chữ, thứ tự thẻ, hành vi giữ nguyên; xem "Ngoài phạm vi")
Thứ tự MVP: rà soát Flutter 08/12/2026, mục 4 ([báo cáo](../audit-flutter-review-2026-12-08.md)); bảng "Đang mở" trong [status.md](../status.md)

## Mục tiêu

Màn Hôm nay mượt hơn khi ghi nước hay bấm "Đã uống" trên máy yếu, và dễ sửa hơn. Hiện mọi thay đổi của `TodayViewModel` đều dựng lại cả màn. Màn này nằm trong một tệp 1.708 dòng, và logic xét giờ uống lại đặt trong widget.

## Người dùng và tình huống

- Người dùng mở app nhiều lần mỗi ngày để ghi nước, bấm "Đã uống". Máy tầm thấp (Android 11, 360 dp, máy ảo `Low_end_API_30`) thấy giật khi thẻ Năng lượng, vi chất, cảnh báo cùng dựng lại sau một lần ghi nước.

## Ràng buộc

- Không đổi chữ, thứ tự thẻ, bố cục, trợ năng, hành vi. Test màn Hôm nay hiện có phải qua mà không sửa phần kiểm (chỉ được sửa phần dựng test nếu tên lớp đổi).
- Theo [architecture.md](../architecture.md): ViewModel không import `material_ui`; widget không import `data/`. Logic quyết định nằm trong ViewModel hoặc `domain/`, có test đơn vị.
- Không thêm chuẩn, số liệu hay quy tắc mới.

## Nguồn

- Không có số liệu mới. Quy tắc khung giờ uống (`classifyNextDosePhase`, `offersTakeEarly`) giữ nguyên như đặc tả hiện hành: [audit-ux-2026-12](audit-ux-2026-12.md), [schedule-reminders](schedule-reminders.md).

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi CSDL hay gói dữ liệu.
- **Tệp:** `ui/today/widgets/today_screen.dart` chỉ còn khung màn. Mỗi thẻ là một tệp riêng trong `ui/today/widgets/`:
  - `next_dose_card.dart`;
  - `water_card.dart`;
  - `energy_macro_card.dart` (gồm bảng đạm, béo, bột đường và dòng chất xơ);
  - `warnings_box.dart` (khung cảnh báo, đường bổ sung quá mức);
  - `reminder_cards.dart` (nhắc trễ, nhắc sao lưu, tuổi đã cập nhật);
  - `empty_today_hint_card.dart` (đã bỏ cùng thẻ 09/12/2026).
- **Cuộn:** `ListView(children: …)` chuyển thành `CustomScrollView` với `SliverList`. Mỗi thẻ là một phần tử và chỉ được dựng khi sắp hiện (vi chất ở dưới không dựng lúc mở màn). Vị trí cuộn, "Đã ghi hôm nay" và nút Ghi thu nhỏ khi cuộn vẫn như cũ.
- **Kênh báo riêng cho từng thẻ:** `TodayViewModel` có thêm các `ValueListenable` theo phần, như `waterChanges` hiện có. Mỗi thẻ chỉ nghe phần của mình:
  - `doseChanges`: lần uống tới, khung giờ;
  - `reportChanges`: báo cáo ngày (năng lượng, vi chất, cảnh báo);
  - `noticeChanges`: các thẻ nhắc.
  
  `notifyListeners()` chung chỉ còn cho việc đổi cả màn: đổi ngày đang xem, đổi hồ sơ, đổi chế độ Hôm nay / 7 ngày.
- **Logic giờ uống vào ViewModel.** `TodayViewModel.markSlotTaken(slot, now)` trả một trong ba kết quả: `logged`, `outsideWindow` (chỉ làm mới thẻ) hoặc `failed`. Hàm này gồm:
  - phân pha khung giờ;
  - quyết định cho "Uống sớm?";
  - kiểm qua ngày;
  - ghi cả khung trong một giao dịch.
  
  Widget chỉ gọi hàm và hiện phản hồi. Phần phản hồi đang ở `logScheduledDoses(context, …)` tách làm hai: phần quyết định vào ViewModel, phần hiện bảng hay thông báo nổi ở lại widget.
- **Lỗi và biên:**
  - Bấm "Đã uống" đúng lúc qua nửa đêm hay vừa ra khỏi khung: không ghi, thẻ làm mới (như hiện nay).
  - Ghi lỗi: giữ thẻ, báo "Chưa lưu được" (như hiện nay).

## Tiêu chí đạt

- [ ] Có test đơn vị `markSlotTaken` cho các pha: sớm hơn 1 giờ (không ghi), trong 1 giờ trước giờ uống ("Uống sớm?", ghi), đúng khung (ghi), quá khung (không ghi, làm mới), qua nửa đêm giữa lúc dựng thẻ và lúc chạm (không ghi).
- [ ] Ghi 200 ml nước: thẻ Năng lượng, khung cảnh báo, danh sách vi chất không dựng lại. Test đếm số lần build qua một widget đếm, hoặc dùng `debugOnRebuildDirtyWidget`.
- [ ] Toàn bộ test hiện có của Hôm nay, golden, kiểm M3 và chữ 200% ở 360 dp vẫn qua.
- [ ] `today_screen.dart` dưới 400 dòng, mỗi tệp thẻ dưới 400 dòng.
- [ ] Chạy `tools/perf/run_perf.py` trước và sau trên cùng máy, ghi số vào PR: số khung hình chậm khi ghi nước và khi bấm "Đã uống" phải giảm.

## Ngoài phạm vi

- Đổi giao diện, chữ hay thứ tự thẻ (làm thì cần thiết kế UX riêng).
- Tách `TodayViewModel` thành nhiều ViewModel. Lần này chỉ thêm kênh báo theo phần. Nếu đo xong vẫn chậm thì đề xuất ở đặc tả sau.
- Màn khác (Bổ sung, Nhật ký ngày).

## Quyết định

- Chủ dự án duyệt 08/12/2026, chia hai PR theo đề xuất. PR 1: tách tệp, logic giờ uống vào ViewModel (`nextDoseSlot`, `nextDoseHidden`, `canLogSlot`). Phần ghi (`logScheduledDoses`) đã chạy qua Command của ViewModel; widget chỉ hiện hỏi hộp hết hạn, phản hồi. PR 2: sliver, kênh báo theo thẻ, số đo hiệu năng.
- PR 2 (08/12/2026), đo trước khi sửa bằng cách đếm số lần dựng lại từng thẻ (`debugOnRebuildDirtyWidget`):
  - **Ghi thêm nước** (ngày đã có nước): chỉ thẻ Nước dựng lại. Phần này đã tối ưu từ PR 7 (`waterChanges`), không cần sửa.
  - **Bấm "Đã uống", ghi món:** số liệu đổi thật, thẻ Năng lượng và vi chất phải dựng lại.
  - **Chỗ dựng lại thừa:** đổi bộ lọc hay mở nhóm vi chất làm dựng lại cả màn. Đổi cài đặt, lịch hay danh mục mà báo cáo không tính lại cũng làm dựng lại thẻ Năng lượng và danh sách vi chất.
- PR 2 làm khác bản duyệt ở hai chỗ:
  - **Không đổi sang `CustomScrollView`.** `ListView(children:)` vốn đã dùng `SliverList`, chỉ dựng phần tử sắp hiện, nên đổi không được gì.
  - **Không thêm kênh báo riêng cho từng thẻ.** Thay vào đó:
    - phần vi chất thành widget riêng `TodayNutrientSection`, giữ trạng thái bộ lọc và nhóm mở, có key cố định để không mất trạng thái khi thẻ phía trên ẩn hay hiện;
    - thẻ Năng lượng và danh sách vi chất trả lại đúng widget cũ khi đầu vào không đổi (báo cáo, bộ lọc, nhóm mở, chế độ thận trọng, ẩn calo).
- Tiêu chí đo `run_perf.py`: công cụ này không ghi dữ liệu (chỉ đo khởi động, cuộn, gõ tìm), nên chưa đo được lúc ghi nước hay bấm "Đã uống". Số lần dựng lại được kiểm trong `test/ui/today/today_rebuild_test.dart`. Muốn có số khung hình trên máy thì cần thêm kịch bản ghi vào `run_perf.py` (bản dev, máy ảo).
