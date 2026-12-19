# WholeWell: rà soát lớp màn và thao tác thừa

Ngày 19/12/2026 · `main` tại `f279e42` · Chủ dự án hỏi vì sao chạm ô tìm ở Ghi món lại mở màn mới, rồi yêu cầu rà toàn app tìm các chỗ thừa cùng kiểu để sửa một lần.

Cách rà:

- Đọc [app_router.dart](../app/lib/routing/app_router.dart) và mọi lệnh mở màn, mở bảng, mở hộp thoại trong `app/lib/ui/` (55 màn).
- Tìm bốn kiểu thừa: màn chỉ để dẫn sang màn khác; cùng một danh sách hiện ở hai lớp; một việc phải ra vào cùng một màn nhiều lần; hộp thoại hỏi lại cho việc hoàn tác được.
- Không lặp các mục đã rà ở [rà soát 17/12](audit-flow-ux-2026-12-17.md) và [rà soát 18/12](audit-ux-thao-tac-2026-12-18.md), kể cả danh sách "Không làm" của hai bản đó.
- Không chạy app; số chạm đếm theo code, tính từ màn Hôm nay.

## Tóm tắt

| # | Chỗ thừa | Sửa | Bớt được |
|---|---|---|---|
| 1 | Ghi món: ô tìm mở màn tìm riêng, lặp lại "Gần đây" và hai lối tạo món | Tìm tại chỗ trên Ghi món | 1 lớp màn, 1 danh sách lặp; hàng chọn bữa và "Vừa ghi" vẫn thấy |
| 2 | Thêm buổi tập (và Chọn hoạt động cho lịch tập): màn đã có đủ danh sách hoạt động, ô tìm lại mở màn khác | Gõ thì lọc ngay danh sách trên màn | 1 lớp màn; ô phút và giờ vẫn thấy khi tìm |
| 3 | Món nhà nấu: mỗi nguyên liệu phải mở, chọn, nhập gam, đóng màn tìm | Ở lại màn tìm để thêm liên tiếp, bấm "Xong" một lần | Món 6 nguyên liệu: 18 chạm và 6 lần ra vào còn 14 chạm và 1 lần |
| 4 | "Bỏ lưu" món đã lưu: hỏi lại bằng hộp thoại | Bỏ lưu ngay, thông báo nhỏ có Hoàn tác | 3 chạm còn 2 |

Mục 1 và 2 không bớt số chạm (vẫn phải chạm ô để gõ). Chúng bớt một lần chuyển màn và một lớp nội dung trùng, giữ người dùng ở lại chỗ đang làm. Các app ghi ăn uống phổ biến (MyFitnessPal, Lose It!, Yazio, Cronometer, Samsung Health) đều có màn ghi món là màn tìm luôn: gõ thì kết quả thay danh sách tại chỗ, không mở thêm lớp. Phần này dựa trên hiểu biết chung về các app đó, chưa mở lại từng app để kiểm bản mới nhất.

## Nguyên tắc đề xuất thay mục C7

[Thiết kế ui-dong-bo](design/ui-dong-bo.md), mục C7 và khung K7: mọi ô tìm mở màn tìm toàn màn hình. Đề xuất tách hai trường hợp:

- **Tìm tại chỗ:** màn đã hiện sẵn các mục để chọn và người dùng chọn liên tiếp trên chính màn đó: Ghi món, Thêm buổi tập, Chọn hoạt động cho lịch tập. Chạm ô thì bàn phím bật, phần đầu màn (chọn bữa, phút, giờ) giữ nguyên; gõ thì danh sách bên dưới đổi thành kết quả; xóa hết chữ thì danh sách cũ trở lại.
- **Màn tìm riêng (K7, giữ nguyên):** chọn một mục rồi đi tiếp hoặc quay về, và màn gốc không có danh sách đó: tìm trong thư viện bổ sung ở Thêm sản phẩm, chọn vi chất ở Nhập theo nhãn và Ghi một lần, tìm nguyên liệu của Món nhà nấu.

## 1. Ghi món: ô tìm mở màn tìm riêng

**Hiện tại** ([add_food_screen.dart](../app/lib/ui/food/widgets/add_food_screen.dart)):

- Màn Ghi món có hàng chọn bữa, ô tìm, "Vừa ghi", "Ghi lại bữa…", hai lối tạo món, "Gần đây", "Món bạn đã lưu".
- Chạm ô tìm mở màn tìm toàn màn hình (`SearchViewBar`, `SearchAnchor(isFullScreen: true)`). Khi chưa gõ, màn tìm lại hiện hai lối tạo món và "Gần đây" ([thiết kế food-entry-shortcuts](design/food-entry-shortcuts.md)).
- Trong màn tìm không thấy bữa đang ghi và "Vừa ghi". Ghi xong một món thì màn tìm đóng; ghi món tiếp lại mở màn tìm lần nữa.

**Đề xuất:**

- Chạm ô tìm: ở lại Ghi món, bàn phím bật, hàng chọn bữa giữ trên cùng.
- Chưa gõ: danh sách như hiện nay. Đang gõ: phần dưới ô tìm thay bằng kết quả (thư viện, món đã lưu, món gần đây khớp chữ), cuối danh sách là hai lối tạo món như màn tìm hiện nay. Xóa hết chữ hoặc bấm ← của hệ thống: về danh sách cũ, bàn phím đóng.
- Ghi xong một món từ kết quả: về Ghi món, xóa chữ, món vào "Vừa ghi" như hiện nay.
- Micro trong ô tìm ([PR #317](https://github.com/anhdt9/wholewell-app/pull/317)): chữ nghe được điền vào ô, kết quả hiện tại chỗ.
- Giữ nguyên cách tìm, thứ tự kết quả, khẩu phần, nhãn "ước tính", ẩn số calo, đo hiệu năng ([đặc tả scroll-food-search-perf](specs/scroll-food-search-perf.md)).

**Cần:** sửa đặc tả và thiết kế food-multi-log, food-entry-shortcuts, ui-dong-bo (C7); thêm thành phần ô tìm tại chỗ vào `design_system` kèm test.

## 2. Thêm buổi tập: danh sách có sẵn mà vẫn mở màn tìm

**Hiện tại** ([workout_log_screen.dart](../app/lib/ui/log/widgets/workout_log_screen.dart)):

- Phần ghim trên đầu: ô phút, ô tìm; bên dưới là giờ, "Gần đây", "Hoạt động của bạn", các hoạt động khác (đủ danh sách).
- Chạm ô tìm mở màn tìm riêng chỉ để lọc lại chính danh sách đó; chọn xong thì quay về.
- Màn Chọn hoạt động của lịch tập (`/workout-plans/pick-activity`) dùng cùng màn, cùng cách tìm.

**Đề xuất:** gõ thì lọc ngay danh sách trên màn (tìm không dấu như hiện nay); ô phút, giờ, dòng tóm tắt hoạt động đang chọn vẫn thấy. Không khớp thì hiện dòng “Thêm “{chữ}”” (tạo hoạt động mới với tên đã gõ) như màn tìm hiện nay.

**Cần:** sửa thiết kế custom-activity, audit-ux-2026-12-04 (mục 16) và ui-dong-bo (C7); dùng chung thành phần ô tìm tại chỗ ở mục 1.

## 3. Món nhà nấu: ra vào màn tìm cho từng nguyên liệu

**Hiện tại** ([home_recipe_screen.dart:70](../app/lib/ui/food/widgets/home_recipe_screen.dart#L70), [home_ingredient_picker.dart](../app/lib/ui/food/widgets/home_ingredient_picker.dart)):

- "Thêm nguyên liệu" mở màn tìm nguyên liệu → gõ → chọn → bảng nhập gam → "Thêm" → màn tìm đóng, về Món nhà nấu.
- Món 6 nguyên liệu: 6 lần như vậy, 18 chạm.

**Đề xuất:**

- Thêm xong một nguyên liệu thì ở lại màn tìm: ô tìm xóa chữ, giữ bàn phím, dòng trên cùng ghi "Đã thêm: Thịt ba chỉ 200 g, Trứng 100 g" và có nút "Xong".
- "Xong" hoặc ← về Món nhà nấu với mọi nguyên liệu đã thêm. Sửa gam, xóa nguyên liệu vẫn làm ở Món nhà nấu như hiện nay.
- Món 6 nguyên liệu: 1 + 6 × 2 + 1 = 14 chạm, ra vào màn tìm một lần.

**Cần:** sửa thiết kế home-recipes.

## 4. "Bỏ lưu" món đã lưu: hỏi lại bằng hộp thoại

**Hiện tại** ([add_food_screen.dart:385](../app/lib/ui/food/widgets/add_food_screen.dart#L385), [:396](../app/lib/ui/food/widgets/add_food_screen.dart#L396)): ⋮ → "Bỏ lưu" → hộp thoại "Bỏ lưu {tên}?" → "Bỏ lưu". Bỏ lưu chỉ ẩn món khỏi danh sách (lưu trữ), nhật ký cũ giữ nguyên.

**Đề xuất:** bỏ lưu ngay, thông báo nhỏ "Đã bỏ lưu {tên}" có Hoàn tác, như xóa một món trong "Vừa ghi".

**Cần:** thêm hàm bỏ lưu trữ cho món đã lưu và món nhà nấu ở `journal_db` (hiện chỉ có `archiveCustomFood`, `archiveHomeRecipe`), kèm test di chuyển nếu cần; sửa thiết kế home-recipes và food-library.

## Đã xét, không đề xuất

| Chỗ | Vì sao giữ |
|---|---|
| Bảng Ghi (Món ăn, Bổ sung, Nước, Buổi tập) trước mỗi màn ghi | Một nút Ghi cho bốn loại; các app phổ biến cũng mở bảng chọn loại. Việc hằng ngày đã có lối một chạm ở Hôm nay. |
| Thêm sản phẩm: ô tìm thư viện bổ sung mở màn tìm riêng | Chọn một sản phẩm rồi đi tiếp sang Xác nhận thành phần; màn gốc là chỗ chọn cách thêm (tìm, quét, chụp, nhập tay), không có danh sách để lọc. Kết quả tại chỗ sẽ đẩy khung camera. |
| Xác nhận thành phần → Thông tin sản phẩm (hai màn liên tiếp) | Hai việc khác nhau: kiểm từng dòng chất và kiểm số viên, khẩu phần, hộp đầu. Rà soát 17/12 (mục 2.2) đã chọn giữ đường quay lại giữa hai màn. Từ thư viện thì "Xác nhận tất cả" đã đi tiếp bằng một chạm. |
| Lần uống hôm nay và Thời gian biểu | Hai việc khác nhau: đánh dấu trong ngày và lập lịch. |
| Kết nối Drive → màn đồng ý → tạo bản sao lưu | Đồng ý riêng cho Drive là yêu cầu của đặc tả; chỉ gặp lần đầu. |
| Ghi nước từ bảng Ghi (biểu mẫu) và "Khác…" ở thẻ Nước (bảng nhập lượng) | Biểu mẫu có chọn giờ, sửa và xóa; bảng chỉ để ghi nhanh lúc này. |
| Hộp thoại xác nhận khác | Đều cho việc không hoàn tác được (xóa lịch, xóa giờ uống, xóa lịch tập, xóa hẳn sản phẩm, lưu trữ sản phẩm kéo theo dừng lịch) hoặc có rủi ro (khôi phục đè dữ liệu, xuất tệp không mã hóa, rút đồng ý). |
| Nút "+" ghi ngay ở kết quả tìm món, tự mở Đặt lịch sau khi lưu sản phẩm, bỏ bước Giờ trong ngày | Đã quyết không làm ở rà soát 17/12 và 18/12. |

## Thứ tự làm đề xuất

1. Mục 1 và 2 cùng một đặc tả và một thiết kế (cùng thành phần ô tìm tại chỗ, cùng sửa C7).
2. Mục 3 và 4 trong cùng PR hoặc PR sau, cùng bộ tài liệu home-recipes.

Mỗi phần theo quy trình trong [AGENTS.md](../AGENTS.md): đặc tả và thiết kế dừng chờ duyệt, rồi test, code, PR.
