# Đặc tả: Ghi lại một bữa đã ăn

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/food-repeat-meal.md](../design/food-repeat-meal.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 09/12/2026; mục 161 trong [docs/status.md](../status.md). Nguồn yêu cầu: [rà soát Flutter best practices 08/12/2026](../audit-flutter-best-practices-2026-12-08.md) ("chép lại bữa trước"). Làm sau [food-multi-log](food-multi-log.md): người dùng bỏ món không ăn lần này bằng mục "Vừa ghi" của đặc tả đó.

## Mục tiêu

Nhiều người ăn lặp lại: bữa sáng gần như ngày nào cũng giống nhau, cơm trưa văn phòng ít đổi. Đặc tả này cho **ghi lại cả một bữa đã ghi trước đó bằng một chạm** ở màn Ghi món, thay vì chạm từng món.

## Người dùng và tình huống

- **Bữa sáng ngày nào cũng giống nhau.** Sáng nào cũng "Bánh mì trứng" và "Cà phê sữa": người dùng mở Ghi → Món ăn (bữa sáng), chạm "Ghi lại bữa sáng hôm qua". Cả bữa mất 3 lần chạm.
- **Lần này bỏ một món.** Hôm nay không uống cà phê: người dùng ghi lại cả bữa, rồi vuốt xóa "Cà phê sữa" trong mục "Vừa ghi" ([food-multi-log](food-multi-log.md)).
- **Ghi bù cho hôm qua.** Người dùng quên ghi hôm qua, mở Nhật ký ngày của hôm qua rồi bấm Ghi → Món ăn. Bữa nguồn là bữa cùng loại gần nhất **trước** ngày đang xem.

## Ràng buộc

- **Chỉ chép nhật ký của chính người dùng.** App không chọn món, không gợi ý thực đơn, không xếp hạng bữa (AGENTS.md). Chữ trên màn không dùng từ "gợi ý".
- **Không có số liệu, chuẩn hay quy tắc mới.** Mỗi món được tính như khi ghi lại một món Gần đây (`logRecentFood`):
  - Món thư viện: tính lại theo gói dữ liệu hiện tại.
  - Món nhập theo nhãn, món đã lưu, món không còn trong thư viện: giữ nguyên các dòng chất đã ghi.
- **Chỉ chép món ăn.** Không chép bổ sung, nước hay buổi tập.
- **Cả bữa chỉ có một phản hồi** ([ui-dong-bo](../design/ui-dong-bo.md), mục C1): thông báo nhỏ có nút "Hoàn tác" để bỏ cả bữa vừa ghi, hoặc bảng cảnh báo khi có chất mới vượt giới hạn.
- **Không đổi lược đồ.**

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Bữa nguồn.** Gọi ngày đang xem là D, bữa đang chọn là M:
  - App tìm ngày gần nhất trong 7 ngày trước D (từ D−1 về D−7) có ít nhất một món thuộc bữa M.
  - Bữa nguồn là mọi món của bữa M trong ngày đó, xếp theo giờ ghi. Không tìm thấy thì không hiện dòng.
  - `FoodRepository` thêm `previousMeal(day, meal)`, dùng `JournalRepository.foodsBetween` có sẵn; không thêm truy vấn vào `journal_db`.
  - Người dùng đổi bữa (chip) thì app tìm lại bữa nguồn.
- **Dòng trên màn Ghi món.** Khi ô tìm trống, dòng này nằm ở đầu danh sách, trên Gần đây, và gồm:
  - Tiêu đề "Ghi lại bữa trưa {d/m}"; nếu bữa nguồn là hôm qua thì ghi "hôm qua" thay cho ngày.
  - Dòng phụ là tên các món, ví dụ "Cơm trắng, Canh chua, Cá kho".
  - Tổng kcal ở bên phải; ẩn khi bật "Ẩn số calo".
  - Ghi xong thì dòng ẩn trong lần mở màn này, để tránh ghi hai lần. Nếu người dùng bấm "Hoàn tác", dòng hiện lại.
- **Ghi:** `FoodRepository.logMealAgain(List<FoodEntry> sources, {meal, at})` làm các bước sau.
  1. Đọc báo cáo của ngày trước khi ghi.
  2. Ghi mọi món trong **một giao dịch** (`JournalRepository.transaction` có sẵn). Mỗi món dựng `FoodEntryInput` như `logRecentFood`: món thư viện tính lại, món khác giữ dòng chất. Một món lỗi thì không món nào được ghi.
  3. Đọc báo cáo sau khi ghi và tạo một `FoodLogFeedback` gồm cờ vượt mới, chất vẫn vượt và đường bổ sung của bữa. Cờ vượt mới được đánh dấu là đã đọc như hiện nay.
  - `FoodLogFeedback` thêm trường `savedFoodIds`, một danh sách giống `savedDoseIds` của bổ sung.
  - Thêm câu tóm tắt mới `MealRepeatedSummary(count, meal)`, hiện là "Đã ghi 3 món vào bữa trưa".
  - **Giờ ghi:** mọi món lấy cùng giờ mặc định của bữa (`defaultAtFor`), như khi ghi một món Gần đây.
  - **"Hoàn tác":** xóa mọi mã trong `savedFoodIds` trong một giao dịch.
- **Cùng với food-multi-log:** các món vừa ghi vào mục "Vừa ghi"; người dùng bỏ từng món bằng vuốt xóa.
- **Lỗi và biên:**
  - **Lỗi giữa chừng:** giao dịch bị hủy, không món nào được ghi, app hiện "Chưa lưu được. Thử lại".
  - **Món thư viện không còn, hoặc khẩu phần không đổi được ra gam:** giữ dòng chất đã ghi, như `logRecentFood`.
  - **Bữa nguồn có món lặp** (ví dụ hai lần "Cơm trắng"): ghi đúng hai dòng như nguồn.
  - **Bữa nguồn có nhiều món:** không giới hạn số món ghi. Dòng phụ chỉ hiện vài tên đầu, sau đó "và {n} món khác".
  - **Đang ghi** (có vòng xoay): các dòng khác tắt; chạm hai lần không ghi đôi.
  - **"Bữa phụ":** một ngày có thể có nhiều lần ăn phụ. App chép mọi món bữa phụ của ngày nguồn, như mọi bữa khác.

## Tiêu chí đạt

- [ ] Ngày 9/12, bữa trưa, và ngày 8/12 có 3 món ở bữa trưa:
  - dòng "Ghi lại bữa trưa hôm qua" hiện đủ 3 tên;
  - chạm dòng thì nhật ký ngày 9/12 thêm đúng 3 món vào bữa trưa, cùng khẩu phần như nguồn.
- [ ] Bữa nguồn là ngày gần nhất có bữa đó trong 7 ngày trước ngày đang xem. Nếu bữa đó chỉ có cách hơn 7 ngày, hoặc không có, thì không có dòng.
- [ ] Đổi chip bữa: dòng đổi theo bữa mới, hoặc ẩn đi.
- [ ] Ngày đang xem là 5/12: app chỉ tìm bữa nguồn từ 28/11 đến 4/12, không lấy món từ 5/12 trở đi.
- [ ] Món thư viện được tính lại theo gói hiện tại. Món nhập theo nhãn và món đã lưu giữ đúng dòng chất của nguồn (so từng chất).
- [ ] Cả bữa chỉ có một phản hồi: thông báo "Đã ghi 3 món vào bữa trưa" kèm "Hoàn tác". Bấm "Hoàn tác" xóa cả 3 món, và dòng ghi lại hiện lại.
- [ ] Bữa ghi lại làm một chất mới vượt giới hạn: chỉ mở một bảng cảnh báo. "Hoàn tác lần ghi" xóa cả bữa vừa ghi.
- [ ] Giả lập lỗi ở món thứ hai: không món nào được ghi, app hiện "Chưa lưu được. Thử lại".
- [ ] Bật "Ẩn số calo": dòng không hiện kcal.
- [ ] App không bao giờ chép bổ sung, nước hay buổi tập.

## Ngoài phạm vi

- Bỏ chọn từng món trước khi ghi (người dùng bỏ sau, ở mục "Vừa ghi" của food-multi-log); đổi khẩu phần cho cả bữa.
- Chép từ một ngày bất kỳ, chọn trong danh sách nhiều bữa cũ, hay lưu "bữa mẫu" có tên.
- **Lịch món ăn định kỳ.** Việc này thuộc [đợt 5 của lịch kế hoạch](planner.md#đợt-5-lịch-món-ăn): đặc tả đã duyệt 05/12/2026, chưa có thiết kế, chưa làm. Đặc tả này độc lập và không cần bảng mới. Khi làm đợt 5, có thể thêm "Đặt thành lịch" từ một bữa đã ghi; việc đó thuộc đợt 5.
- Lối vào từ Nhật ký ngày, ví dụ nút "Chép bữa này sang hôm nay" trên tiêu đề bữa.

## Câu hỏi còn mở

1. **Một chạm ghi cả bữa, hay mở bảng chọn món trước?** Bảng chọn sẽ tích sẵn mọi món, rồi có nút "Ghi {n} món".
   - Đề xuất: một chạm, rồi bỏ món không ăn ở mục "Vừa ghi". Bữa không đổi chỉ mất 3 lần chạm.
   - Bảng chọn thêm một chạm mỗi lần ghi.
2. **Tìm bữa nguồn trong bao lâu?** Đề xuất 7 ngày trước, khớp với cửa sổ 7 ngày đang dùng trong app. Cách khác là chỉ tìm hôm qua.
3. **Ngày đang xem đã có món ở bữa đang chọn:**
   - Đề xuất: vẫn hiện dòng; người dùng tự quyết.
   - Cách khác: ẩn dòng để tránh ghi đôi.
4. **Thêm lối vào ở Nhật ký ngày** để chép một bữa cũ sang hôm nay? Đề xuất để sau.
