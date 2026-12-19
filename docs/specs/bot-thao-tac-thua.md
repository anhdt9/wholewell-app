# Đặc tả: Bớt lớp màn và thao tác thừa

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/bot-thao-tac-thua.md](../design/bot-thao-tac-thua.md)
Thứ tự MVP: mục 288 trong [status.md](../status.md); bốn mục của [rà soát thao tác thừa 19/12/2026](../audit-thao-tac-thua-2026-12-19.md), chủ dự án chọn làm cả bốn.

## Mục tiêu

Người dùng tìm và chọn ngay trên màn đang làm, không phải qua một lớp màn chỉ để gõ chữ. Thêm nhiều nguyên liệu cho món nhà nấu không phải ra vào màn tìm cho từng nguyên liệu. Bỏ lưu món không phải xác nhận lại, vì đã có Hoàn tác.

## Người dùng và tình huống

- Sau bữa trưa, mở Ghi → Món ăn, gõ "ca kho", chọn món, lưu, rồi gõ tiếp món thứ hai mà vẫn thấy mình đang ghi vào bữa trưa.
- Ghi buổi tập: sửa số phút, gõ "bơi" để tìm hoạt động, chọn, lưu; số phút và giờ vẫn thấy trong lúc tìm.
- Tạo món "Thịt kho trứng": thêm thịt ba chỉ, trứng, nước mắm, đường liền một lượt rồi quay lại màn món.
- Bỏ một món đã lưu không còn ăn; lỡ tay thì bấm Hoàn tác.

## Ràng buộc

- Theo [AGENTS.md](../../AGENTS.md): dữ liệu ở máy, không thêm chuẩn, không đổi số liệu hay cách tính, không quảng cáo.
- Giữ nguyên cách tìm (không dấu, cách xếp hạng, số kết quả, thời điểm tìm sau 120 ms), cách ghi nhiều món, phản hồi sau khi ghi, cảnh báo vượt giới hạn, ẩn số calo, nhãn "ước tính".
- Không làm chậm khi gõ so với [số đo hiện tại trên S24](../perf/2026-12-19-s24-ab-cuon-tim-mon.json) ([đặc tả scroll-food-search-perf](scroll-food-search-perf.md)).
- Theo kiến trúc: thành phần ô tìm tại chỗ thêm vào `packages/design_system` kèm test; màn chỉ ghép thành phần, ViewModel không import `material_ui`.

## Nguồn

Không có số liệu hay quy tắc dinh dưỡng mới. Hành vi tìm tại chỗ đối chiếu với các app ghi ăn uống phổ biến, chỉ để tham khảo cách bố trí (xem rà soát).

## Thiết kế kỹ thuật

### Nguyên tắc ô tìm (thay mục C7 của [ui-dong-bo](../design/ui-dong-bo.md))

- **Tìm tại chỗ:** màn đã hiện các mục để chọn và người dùng chọn liên tiếp trên chính màn đó: Ghi món, Thêm buổi tập, Chọn hoạt động cho lịch tập.
- **Màn tìm riêng (K7):** chọn một mục rồi đi tiếp hoặc quay về, màn gốc không có danh sách đó: Thêm sản phẩm (thư viện bổ sung), chọn vi chất ở Nhập theo nhãn và Ghi một lần. Tìm nguyên liệu của Món nhà nấu vẫn là màn riêng (mục C).

### A. Ghi món: tìm tại chỗ

- **Thành phần mới** `InlineSearchField` trong `design_system`: ô cao 44 dp, bo tròn như thanh tìm hiện nay, kính lúp đầu ô; có chữ thì có ✕ "Xóa tìm kiếm"; nhận một nút trong ô ở mép phải (micro, như [PR #317](https://github.com/anhdt9/wholewell-app/pull/317)). Trình đọc màn hình đọc là ô nhập có gợi ý "Tìm món". `SearchViewBar` giữ cho Thêm sản phẩm.
- **Bố cục:** thanh trên, hàng chọn bữa, ô tìm đứng yên; chỉ danh sách bên dưới cuộn.
- **Ô trống:** danh sách như hiện nay ([food-entry-shortcuts](../design/food-entry-shortcuts.md)): "Vừa ghi", "Ghi lại bữa…", hai lối tạo món, "Gần đây", "Món bạn đã lưu". Chạm ô chỉ bật bàn phím, không đổi danh sách.
- **Có chữ (sau khi bỏ khoảng trắng hai đầu):** danh sách thay bằng kết quả như màn tìm hiện nay: nhóm Món nhà nấu, món đã lưu, kết quả thư viện, dòng không thấy, dải lỗi kèm "Thử lại", rồi hai lối tạo món ở cuối. Nhập theo nhãn điền sẵn chữ đã gõ. Đổi giữa hai trạng thái thì danh sách về đầu.
- **Kéo danh sách** thì bàn phím đóng, giữ chữ.
- **Ghi xong từ kết quả** (lưu ở Chọn khẩu phần, Nhập theo nhãn, ghi món nhà nấu): xóa chữ, đóng bàn phím, danh sách về đầu, món vào "Vừa ghi", phản hồi như hiện nay. Đóng Chọn khẩu phần không lưu thì giữ chữ và kết quả.
- **Quay lại (← trên thanh hoặc cử chỉ của hệ thống):** ô có chữ thì xóa chữ, đóng bàn phím, ở lại Ghi món; ô trống thì rời màn như hiện nay. Bàn phím đang mở thì cử chỉ quay lại đóng bàn phím trước (hành vi của Android).
- **Giọng nói:** chữ nghe được điền vào ô và tìm ngay, không bật bàn phím.
- **Kết quả đến muộn:** chỉ kết quả của chữ đang có trong ô được hiện (như hiện nay).
- **ViewModel:** `AddFoodViewModel` giữ nguyên hợp đồng tìm (`search`, `query`, kết quả). Bỏ trạng thái mở màn tìm ở màn (`SearchController`, `_closeSearch`), thay bằng `TextEditingController` và `FocusNode` của màn.

### B. Thêm buổi tập: lọc tại chỗ

- Ô tìm trong phần ghim (cùng ô phút, dòng tóm tắt hoạt động đang chọn) dùng `InlineSearchField`, gợi ý "Tìm hoạt động".
- **Có chữ:** phần dưới (giờ, buổi theo lịch, "Gần đây", "Hoạt động của bạn", các hoạt động khác) thay bằng kết quả như màn tìm hiện nay: hoạt động khớp (không dấu), dòng "Thêm “{chữ}”" mở Thêm hoạt động với tên đã gõ.
- **Chọn một kết quả:** chọn hoạt động đó (như chạm dòng), xóa chữ, đóng bàn phím, danh sách trở lại; dòng tóm tắt và số phút theo lần trước cập nhật như hiện nay.
- **Quay lại (cử chỉ của hệ thống):** có chữ thì xóa chữ trước, như mục A. ✕ trên thanh đóng màn như hiện nay. Biểu mẫu đã sửa mà chưa lưu thì vẫn hỏi "Bỏ thay đổi?" khi rời màn (chữ đang gõ trong ô tìm không tính là sửa).
- Chọn hoạt động cho lịch tập (`/workout-plans/pick-activity`, `pickOnly`) dùng cùng cách.

### C. Món nhà nấu: thêm nhiều nguyên liệu một lượt

- Màn tìm nguyên liệu (`HomeIngredientPickerScreen`) dùng chung `HomeRecipeViewModel`. Bấm "Thêm" ở bảng nhập gam thì gọi `addIngredient` ngay và **ở lại** màn tìm: xóa chữ, giữ bàn phím, hiện dòng "Đã thêm {n}: …" trên đầu danh sách.
- Thanh trên có nút chữ "Xong" khi đã thêm ít nhất một nguyên liệu trong lượt này. "Xong", ← hay cử chỉ quay lại đều về Món nhà nấu, giữ mọi nguyên liệu đã thêm. Không hỏi lại.
- Đủ 40 nguyên liệu: thêm xong nguyên liệu thứ 40 thì tự về Món nhà nấu, có thông báo "Tối đa 40 nguyên liệu." (chuỗi có sẵn). Chạm một kết quả khi đã đủ thì báo như vậy, không mở bảng gam.
- Sửa gam, xóa nguyên liệu vẫn làm ở Món nhà nấu.

### D. Bỏ lưu món: làm ngay, có Hoàn tác

- ⋮ → "Bỏ lưu món này" (ở Ghi món và trong kết quả tìm) bỏ lưu ngay, không hộp thoại. Thông báo nhỏ "Đã bỏ lưu “{tên}”." có Hoàn tác (K6).
- Hoàn tác đưa món trở lại danh sách đúng chỗ cũ: món tự nhập xếp theo `created_at`, món nhà nấu theo `updated_at`; bỏ lưu không đổi hai cột này.
- **Dữ liệu:** thêm `unarchiveCustomFood(int id)` và `unarchiveHomeRecipe(int id)` vào `JournalRepository`, `DriftJournalRepository` (`UPDATE … SET archived = 0`), `FoodRepository` và bản giả. Không đổi lược đồ. Phát sự kiện thay đổi như `archive…` để danh sách cập nhật.
- Bỏ chuỗi của hộp thoại cũ (`addFoodArchiveTitle`, `addFoodArchive`).

### Lỗi và biên

- Tìm lỗi một nguồn, thư viện hỏng, đang tải: như màn tìm hiện nay, hiện tại chỗ.
- Bỏ lưu lỗi: thông báo "Chưa lưu được. Thử lại" (chuỗi có sẵn); Hoàn tác lỗi: "Chưa hoàn tác được." như mọi nút Hoàn tác. Danh sách giữ trạng thái đúng với CSDL.
- Chữ 200% và màn 320 dp có bàn phím: ô tìm và ít nhất một dòng kết quả vẫn thấy; nếu phần đứng yên chiếm quá nhiều chỗ thì cuộn cùng danh sách như cách Thêm buổi tập đang làm.

## Tiêu chí đạt

- [x] Ghi món: chạm ô tìm không mở màn mới (ngăn xếp điều hướng không đổi), hàng chọn bữa vẫn thấy, ô nhận tiêu điểm.
- [x] Ghi món: gõ chữ thì kết quả thay danh sách; xóa hết chữ thì danh sách cũ trở lại và về đầu; hai lối tạo món có đúng một lần ở mỗi trạng thái.
- [x] Ghi món: chọn món thư viện → Lưu ở Chọn khẩu phần: chữ trong ô bị xóa, món vào "Vừa ghi", bàn phím đóng; đóng Chọn khẩu phần không lưu thì giữ chữ và kết quả.
- [x] Ghi món: quay lại khi ô có chữ thì chỉ xóa chữ; lần quay lại sau rời màn.
- [x] Ghi món: giọng nói điền chữ và hiện kết quả tại chỗ; kết quả cũ không đè chữ mới; chạm cùng vị trí sau khi đổi chữ mở đúng món mới (test hiện có giữ nguyên ý).
- [x] Ghi món: các test hiện có về món gần đây ghi một chạm, ghi lại bữa, khẩu phần, ước tính, ẩn calo, thư viện hỏng, đọc lỗi, chữ 200%, khung 360 × 800 vẫn đạt (đổi cách mở ô tìm trong test).
- [x] Thêm buổi tập và Chọn hoạt động cho lịch tập: gõ chữ thì lọc tại chỗ, ô phút và dòng tóm tắt vẫn thấy; chọn kết quả thì chọn hoạt động và xóa chữ; không khớp thì có "Thêm “{chữ}”" mở Thêm hoạt động với tên đó.
- [x] Món nhà nấu: thêm 3 nguyên liệu liên tiếp không rời màn tìm; về Món nhà nấu có đủ 3 dòng đúng gam; ← cũng giữ nguyên liệu; nguyên liệu thứ 40 tự về và báo.
- [x] Bỏ lưu món đã lưu và món nhà nấu: không có hộp thoại, có thông báo kèm Hoàn tác; Hoàn tác đưa món về đúng vị trí; `journal_db` có test cho hai hàm mới trên CSDL mã hóa thật.
- [x] `InlineSearchField` có test trong `design_system`: ✕ xóa chữ, nút trong ô, trợ năng, vùng chạm.
- [x] Trợ năng (`pumpApp`), chữ 200%, sáng và tối, kiểm tra kiến trúc đạt; không thêm ngoại lệ.
- [x] Đo gõ tìm món trên S24 (bản dev profile, xen kẽ bản cũ và mới, 3 lượt trở lên mỗi bản): thời gian dựng p99 và tỷ lệ khung quá 8 ms không tệ hơn bản cũ quá mức dao động giữa các lượt. Đã đo 20/12/2026 ([số đo](../perf/2026-12-20-s24-ab-o-tim-tai-cho.json)): trung vị build p99 10,6 → 7,1 ms, raster p99 7,2 → 6,2 ms.

## Ngoài phạm vi

- Thêm sản phẩm (thư viện bổ sung), chọn vi chất: giữ màn tìm riêng.
- Đổi cách xếp hạng, số kết quả, nút "+" ghi ngay ở kết quả, tự bật bàn phím khi mở Ghi món.
- Màn khác ngoài bốn mục trên.

## Câu hỏi đã chốt

Chủ dự án duyệt theo đề xuất ngày 19/12/2026:

1. Quay lại khi ô có chữ: xóa chữ trước, lần quay lại sau mới rời màn.
2. Mở Ghi món: chưa bật bàn phím, để thấy "Gần đây" và ghi một chạm.
3. Màn tìm nguyên liệu: ← giữ nguyên liệu đã thêm như "Xong", không hỏi lại.
