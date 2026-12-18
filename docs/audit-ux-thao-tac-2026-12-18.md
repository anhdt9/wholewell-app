# WholeWell: rà soát trải nghiệm, rút ngắn thao tác

Ngày 18/12/2026 · Bản kiểm `main` tại `542c430` · Trạng thái: đề xuất, chờ chủ dự án duyệt từng mục

Cách rà: đọc code mọi màn, đếm số chạm của từng luồng từ màn Hôm nay. Không chạy app, không chạy test.

Các việc hằng ngày đã ngắn:

- 1 chạm: lần uống đúng giờ, buổi tập theo lịch, nước +50 ml.
- 3 chạm: món gần đây, bữa hôm qua, lần uống thêm. Đạt mức tối đa 3 chạm trong [nguyên tắc thiết kế](design/README.md).

Còn dài ở bốn chỗ: đánh dấu bù nhiều lần uống, thêm sản phẩm rồi đặt lịch, thêm hộp, ghi buổi tập ngoài lịch. Có một chỗ code khác thiết kế đã duyệt: nút "Uống sớm?".

| # | Vấn đề | Bớt được | Cần trước khi code |
|---|---|---|---|
| 1 | Lần chưa đánh dấu chỉ đánh dấu được từng lần | 7 sản phẩm × 3 ngày: 21 chạm còn 3 | Thiết kế |
| 2 | "Uống sớm?" ở thẻ Hôm nay khác màn Lần uống hôm nay, và khác thiết kế | 1 chạm ở màn Lần uống hôm nay (phương án B) | **Chủ dự án chọn phương án** |
| 3 | Sản phẩm chưa có lịch nhưng nút chính là "Ghi lần uống" | Không bớt chạm, bớt bấm nhầm | Đổi nhỏ |
| 4 | "Thêm hộp" mở danh sách hộp; dòng "Sắp hết" ở Kho mở Chi tiết | 1 chạm mỗi lối | Đổi nhỏ |
| 5 | Ghi buổi tập: ô phút luôn là 30 | Bớt gõ; về sau ghi 1 chạm | Đổi nhỏ; ghi 1 chạm cần thiết kế |
| 6 | Quét sản phẩm có trong thư viện DSLD: không điền số viên của hộp đầu | Bớt gõ | Đặc tả và thiết kế |
| 7 | Hai điểm nhỏ | 1 chạm mỗi điểm | Chủ dự án quyết có làm không |

- **Đổi nhỏ:** ghi thay đổi vào đặc tả và thiết kế đang có, như mục 113 trong [status.md](status.md), chủ dự án duyệt rồi mới code.
- **Thiết kế**, **Đặc tả và thiết kế:** theo quy trình bắt buộc trong [AGENTS.md](../AGENTS.md).

Xong mục nào thì cập nhật `docs/status.md` trong cùng PR.

## Số chạm từng luồng

Cách đếm:

- Tính từ màn Hôm nay, không tính lúc mở app.
- "Gõ" là phải nhập chữ số.
- Hộp thoại xin quyền của Android tính là một chạm.

| Luồng | Hiện tại | Sau đề xuất | Mục |
|---|---|---|---|
| Lần uống đúng giờ (thẻ Hôm nay, nút trên thông báo) | 1 | 1 | |
| Uống sớm, trong 1 giờ trước giờ uống | Thẻ: 1, không hỏi. Màn Lần uống hôm nay: 2, có hỏi | 1 ở cả hai nơi (phương án B) | 2 |
| Lần quá giờ hôm nay | 3 | 2 | 7 |
| Đánh dấu bù 7 sản phẩm × 3 ngày | 2 + 21 | 2 + 3 | 1 |
| Lần uống thêm (Ghi → Bổ sung → nút Ghi của sản phẩm) | 3 | 3 | |
| Quét mã sản phẩm có trong thư viện, rồi đặt lịch | 6 + gõ số viên, xem ghi chú dưới bảng | 6, không gõ số viên | 3, 6 |
| Đặt lịch cho sản phẩm đã có | 4 | 4 | |
| Thêm hộp từ bảng cảnh báo sau khi ghi | 3 + gõ | 2 + gõ | 4 |
| Thêm hộp từ Kho, nhóm "Sắp hết" | 6 + gõ | 5 + gõ | 4 |
| Buổi tập ngoài lịch, hoạt động gần đây | 4, phải gõ nếu khác 30 phút | 4, phút như lần trước; về sau 3 | 5 |
| Buổi tập theo lịch (thẻ Hôm nay) | 1 | 1 | |
| Nước | "+50 ml": 1. "Khác…": 2 + gõ | Như cũ | |
| Món gần đây, bữa hôm qua | 3 | 3 | |
| Món mới từ thư viện | 4 + gõ tìm | 4, hoặc 3 nếu làm nút "+" | 7 |

Ghi chú cho luồng "Quét mã sản phẩm có trong thư viện, rồi đặt lịch":

- Các chạm: Bổ sung → nút thêm → "Xác nhận tất cả" (xác nhận và đi tiếp luôn) → Lưu → Đặt lịch → Lưu.
- "Xác nhận tất cả" chỉ hiện khi không dòng nào cần kiểm lại.
- Lần đầu thêm tới 3 chạm: Giờ trong ngày, mời bật nhắc giờ, quyền của Android.
- Mã có nhiều phiên bản thì thêm 1 chạm để chọn.

## 1. Lần chưa đánh dấu chỉ đánh dấu được từng lần

**Hiện tại:**

- Màn Lần chưa đánh dấu (7 ngày trước hôm nay) chỉ có ba nút trên từng dòng: Đã uống, Bỏ qua, Sửa ([unmarked_doses_screen.dart:140](../app/lib/ui/schedule/widgets/unmarked_doses_screen.dart#L140)).
- "Đã uống" ghi theo giờ lịch của dòng.
- Lịch 7 sản phẩm một ngày, quên 3 ngày: 21 chạm, cộng 2 chạm để mở màn.

**Đề xuất:**

- Mỗi ngày có nút "Đã uống cả {n}" dưới tiêu đề ngày.
- Mỗi lần được ghi theo giờ lịch của nó, như nút trên từng dòng.
- Một thông báo nhỏ, một Hoàn tác cho cả nhóm.
- Giữ nút trên từng dòng.

**Gợi ý cách làm:**

- Đường ghi cả nhóm đã có, dùng ở nút nhóm của màn Lần uống hôm nay:
  - [`logScheduledDoses`](../app/lib/ui/schedule/widgets/scheduled_dose_flow.dart#L74) gọi [`recordScheduledDoses`](../app/lib/data/repositories/supplement_dose_repository.dart#L133).
  - Hoàn tác bằng `undoGroup`.
- Đường này cho cả nhóm dùng chung một `at`, còn các lần trong một ngày khác giờ nhau. Cần cho mỗi mục mang giờ riêng, ví dụ `({Schedule schedule, String day, DateTime at})`, vẫn một giao dịch và một Hoàn tác.
- Hộp hết hạn (`DoseNeedsExpiredChoice`) và bảng cảnh báo vượt giới hạn: hỏi, hiện một lần cho cả nhóm, như nút nhóm hiện nay.
- Lượng nạp vẫn tính đúng ngày, vì mỗi lần ghi theo giờ lịch của chính ngày đó.
- Đang ghi cả ngày thì các nút khác của ngày đó bỏ qua lần bấm. Hiện ViewModel đã có `startWriting` cho từng dòng.

**Nghiệm thu:**

- Ngày có 3 lần chưa đánh dấu lúc 08:00, 12:00, 20:00. Bấm "Đã uống cả 3":
  - có 3 lần uống đúng giờ lịch;
  - kho trừ đúng;
  - ngày đó biến khỏi danh sách.
- Bấm Hoàn tác: cả 3 lần quay lại danh sách, kho trả lại.
- Có hộp hết hạn: hỏi một lần.
- Có chất vượt giới hạn: hiện bảng cảnh báo một lần.

## 2. "Uống sớm?" mỗi nơi một cách

**Hiện tại:**

- **Thẻ Lần uống ở Hôm nay:** "Uống sớm?" ghi ngay thành lần theo lịch, không hỏi ([next_dose_card.dart:170](../app/lib/ui/today/widgets/next_dose_card.dart#L170)). Khung giờ có nhiều sản phẩm thì ghi cả nhóm.
- **Màn Lần uống hôm nay:** "Uống sớm?" mở bảng hỏi "Lần {giờ} theo lịch" hay "Lần uống thêm" ([today_doses_screen.dart:407](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L407); bảng ở [:524](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L524)).
- **Thiết kế đã duyệt:** nút này phải hỏi ([next-dose-card.md:29](design/next-dose-card.md#L29), [mvp-overview.md:130](design/mvp-overview.md#L130)).

**Phương án:**

- **A. Thẻ cũng hỏi.**
  - Đúng thiết kế, thẻ thêm 1 chạm.
  - Khó ở khung giờ nhiều sản phẩm: `recordScheduledDoses` không có `asExtra`. Muốn ghi "lần uống thêm" cho cả nhóm thì phải thêm đường ghi mới.
- **B. Cả hai nơi ghi ngay, có Hoàn tác.**
  - Màn Lần uống hôm nay bớt 1 chạm; phải sửa thiết kế.
  - Lý do: "Uống sớm?" chỉ hiện trong 1 giờ trước giờ uống. Lúc đó đã ở trong khung ±2 giờ, mà trong khung này nút Ghi cũng tự gắn lần uống vào lần theo lịch ([mvp-overview.md:129](design/mvp-overview.md#L129)).
  - Muốn ghi lần uống thêm thì Hoàn tác rồi ghi từ nút Ghi.
  - Code: `_takeEarly` gọi thẳng `_take` với giờ hiện tại, bỏ `_showEarlyDoseSheet` và các chuỗi chỉ bảng đó dùng.

**Đề xuất:** phương án B, chủ dự án chọn.

**Nghiệm thu (B):**

- 30 phút trước giờ uống, "Uống sớm?" ở thẻ và ở màn Lần uống hôm nay đều ghi một lần theo lịch.
- Thông báo nhỏ có Hoàn tác.
- Test của bảng hỏi đổi theo.

## 3. Sản phẩm chưa có lịch nhưng nút chính là "Ghi lần uống"

**Hiện tại:**

- Lưu sản phẩm mới xong, app về màn đầu rồi mở Chi tiết sản phẩm ([product_info_screen.dart:161](../app/lib/ui/supplements/widgets/product_info_screen.dart#L161)).
- Nút ghim đáy luôn là "Ghi lần uống" ([product_detail_screen.dart:533](../app/lib/ui/supplements/widgets/product_detail_screen.dart#L533)).
- "Đặt lịch" chỉ là một dòng trong mục lịch ([:301](../app/lib/ui/supplements/widgets/product_detail_screen.dart#L301)).
- Người vừa thêm sản phẩm dễ bấm "Ghi lần uống" thay vì đặt lịch.
- Rà soát 17/12 đã nêu ([mục 4.1, ý 3](audit-flow-ux-2026-12-17.md#L122)). Chưa làm, và không có trong danh sách "Không làm".

**Đề xuất:**

- Sản phẩm chưa lưu trữ và chưa có lịch: nút chính là "Đặt lịch", gọi [`_openSchedule`](../app/lib/ui/supplements/widgets/product_detail_screen.dart#L139); bên dưới là nút chữ "Ghi lần uống".
- Có lịch rồi: như hiện nay.
- Sản phẩm đã lưu trữ: giữ nút "Dùng lại".
- [`BottomActions`](../app/lib/ui/common/common_widgets.dart#L613) đã nhận nhiều nút xếp dọc.

**Không khuyên:** lưu sản phẩm mới xong mở luôn màn Đặt lịch. Cách này bớt 1 chạm, nhưng bắt người chưa muốn đặt lịch qua thêm một màn.

**Nghiệm thu:**

- Sản phẩm mới chưa có lịch: nút chính "Đặt lịch" mở màn Đặt lịch (lần đầu qua Giờ trong ngày).
- Lưu lịch xong: nút chính đổi về "Ghi lần uống".
- Ảnh mẫu (golden) của Chi tiết sản phẩm cập nhật.

## 4. "Thêm hộp" mở danh sách hộp; dòng "Sắp hết" ở Kho mở Chi tiết

**Hiện tại:**

- **Bảng cảnh báo sau khi ghi:** chỉ hiện khi có chất mới vượt giới hạn. Kho hết thì bảng có nút "Thêm hộp" ([food_feedback_sheet.dart:222](../app/lib/ui/common/food_feedback_sheet.dart#L222)).
  - Nút này mở danh sách hộp, người dùng phải bấm "Thêm hộp" lần nữa mới tới biểu mẫu.
  - Bốn chỗ gọi: [scheduled_dose_flow.dart:65](../app/lib/ui/schedule/widgets/scheduled_dose_flow.dart#L65), [:130](../app/lib/ui/schedule/widgets/scheduled_dose_flow.dart#L130), [supplement_dose_screen.dart:182](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L182), [:272](../app/lib/ui/supplements/widgets/supplement_dose_screen.dart#L272).
- **Thông báo nhỏ "… · Kho đã hết":** gặp thường hơn, nhưng chỉ có nút Hoàn tác ([food_feedback_sheet.dart:151](../app/lib/ui/common/food_feedback_sheet.dart#L151)). Không có lối thêm hộp.
- **Màn Kho:**
  - Dòng nhóm "Sắp hết" mở Chi tiết sản phẩm ([stock_overview_screen.dart:95](../app/lib/ui/supplements/widgets/stock_overview_screen.dart#L95)); nhóm hết hạn thì mở thẳng danh sách hộp ([:111](../app/lib/ui/supplements/widgets/stock_overview_screen.dart#L111)).
  - Thêm hộp từ Kho: Bổ sung → Kho → dòng sản phẩm → dòng Kho → Thêm hộp → Lưu = 6 chạm.

**Đề xuất:**

- Nút "Thêm hộp" mở thẳng biểu mẫu Thêm hộp. Lưu hay đóng đều về lại màn trước.
- Dòng nhóm "Sắp hết" mở danh sách hộp, như nhóm hết hạn. Nếu chủ dự án muốn giữ Chi tiết vì ở đó có dự báo, bỏ ý này.
- Thông báo nhỏ giữ nút Hoàn tác (thông báo nhỏ chỉ có một nút), không thêm nút.

**Gợi ý cách làm:**

- Biểu mẫu `_BoxForm` là lớp riêng trong [product_boxes_screen.dart:114](../app/lib/ui/supplements/widgets/product_boxes_screen.dart#L114) và cần `ProductBoxesViewModel`.
- Thêm route con, ví dụ `/product/:id/boxes/add`, cạnh route [`boxes`](../app/lib/routing/app_router.dart#L732). Route này dựng ViewModel và biểu mẫu.
- Đổi bốn chỗ gọi ở trên sang route mới.

**Nghiệm thu:**

- Ghi một lần uống làm hết kho và có chất vượt giới hạn → "Thêm hộp" → biểu mẫu → Lưu → về màn trước, thấy thông báo "Đã thêm hộp."
- Kho → dòng nhóm "Sắp hết" → danh sách hộp.

## 5. Ghi buổi tập: ô phút luôn là 30

**Hiện tại:**

- Ghi buổi tập mới: ô phút luôn là "30" ([workout_log_screen.dart:39](../app/lib/ui/log/widgets/workout_log_screen.dart#L39)).
- Chọn hoạt động chỉ đổi mã hoạt động ([:117](../app/lib/ui/log/widgets/workout_log_screen.dart#L117)).
- Danh sách "Gần đây" chỉ có mã: [`recentActivityCodes`](../packages/journal_db/lib/src/drift_repository.dart#L2635) → [`watchRecentActivities`](../app/lib/data/repositories/journal_day_repository.dart#L142).
- Người đi bộ 45 phút mỗi ngày phải sửa ô phút mỗi lần ghi. Thẻ buổi tập theo lịch thì đã điền đúng số phút dự kiến.

**Đề xuất:**

- Chọn một hoạt động khi người dùng chưa sửa ô phút: điền số phút của lần ghi gần nhất của hoạt động đó. Chưa ghi lần nào thì giữ 30.
- Bước sau, cần thiết kế riêng: dòng "Gần đây" có nút ghi 1 chạm (giờ hiện tại, số phút lần trước, có Hoàn tác), như "Gần đây" ở Thêm món.

**Gợi ý cách làm:**

- Truy vấn trả thêm số phút của lần gần nhất, ví dụ `List<({String code, double minutes})>`: mỗi mã lấy dòng có `start_at` lớn nhất.
- `TodayViewModel` cũng nghe danh sách này ([today_view_model.dart:99](../app/lib/ui/today/view_models/today_view_model.dart#L99)), đổi theo.
- Thêm test ở `packages/journal_db/test/repository_test.dart`.

**Nghiệm thu:**

- Ghi Đi bộ 45 phút. Mở lại Ghi buổi tập, chọn Đi bộ: ô phút là 45.
- Gõ 20 rồi chọn hoạt động khác: ô vẫn là 20.
- Hoạt động chưa ghi lần nào: 30.

## 6. Quét sản phẩm có trong thư viện DSLD: không điền số viên của hộp đầu

**Hiện tại:**

- Thêm sản phẩm bằng ảnh nhãn: app gợi ý số viên của hộp đầu ([scan_product_screen.dart:221](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L221)).
- Lấy từ thư viện DSLD: không truyền `boxRemaining` ([:172](../app/lib/ui/supplements/widgets/scan_product_screen.dart#L172)), người dùng phải tự gõ.
- Dữ liệu DSLD có trường `netContents`, ví dụ `{"quantity": 60, "unit": "Tablet(s)"}`. Nhưng lược đồ gọn đã bỏ cột `products.net_contents`, vì lúc đó app không đọc ([dsld-slim.md:52](specs/dsld-slim.md#L52), [build_dsld.py:9](../tools/build_dsld.py#L9)).

**Đề xuất:**

- Đưa số lượng tịnh trở lại thư viện.
- Chỉ điền sẵn ô số còn lại của hộp đầu khi đơn vị khớp đơn vị đếm gợi ý (viên, viên nang…). Không khớp (mL, g) thì để trống như hiện nay.
- Người dùng vẫn sửa được.

**Gợi ý cách làm:**

- Sửa đặc tả dsld-slim. Cột cũ dạng chữ tốn 1,7 MB trên máy ([dsld-slim.md:44](specs/dsld-slim.md#L44)); có thể lưu gọn hơn bằng số và mã đơn vị.
- Thêm trường vào `DsldProductDetail`.
- Đổi đơn vị theo cùng bảng chữ với [`_parseServing`](../app/lib/domain/dsld_ingredient_mapper.dart#L214).
- Truyền `boxRemaining` trong `_openDsldProduct`.
- Kiểm ngân sách kích thước APK trong `release.yml`.

**Nghiệm thu:**

- Quét sản phẩm DSLD có "60 Tablet(s)" và đơn vị gợi ý là viên: ô số còn lại điền 60.
- Sản phẩm "30 mL": ô để trống.

## 7. Hai điểm nhỏ

- **Lần quá giờ ở thẻ Hôm nay:**
  - Hiện tại: "Đánh dấu" mở màn Lần uống hôm nay; ở đó bấm "Đánh dấu" lần nữa rồi chọn giờ ([next_dose_card.dart:170](../app/lib/ui/today/widgets/next_dose_card.dart#L170), [today_doses_screen.dart:392](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L392)).
  - Có thể mở thẳng bộ chọn giờ từ thẻ, rồi ghi cả khung giờ như nút nhóm của màn đó ([today_doses_screen.dart:280](../app/lib/ui/schedule/widgets/today_doses_screen.dart#L280)). Giờ mặc định vẫn là lúc chạm (rà soát 03/12 đã chốt). Bớt 1 chạm.
- **Kết quả tìm món:** nút "+" ghi ngay khẩu phần mặc định, có Hoàn tác. Món mới bớt 1 chạm. Cần thiết kế, vì dễ ghi nhầm món.

## Logic

1. **Code khác thiết kế đã duyệt:** "Uống sớm?" (mục 2).
2. **Chữ không khớp việc:** nút "Thêm hộp" lại mở danh sách hộp (mục 4).
3. **Hết kho mà không có chất vượt giới hạn:** thông báo không có lối thêm hộp (mục 4).
4. **Hai đường thêm sản phẩm khác nhau:** ảnh nhãn gợi ý số viên, thư viện thì không (mục 6).
5. **Ba thay đổi mới nhất:** #299 (mời bật nhắc giờ một lần), #300 ("Bắt đầu từ…"), #301 (lịch tập thêm lúc 23 giờ bắt đầu từ ngày mai). Đọc code không thấy lỗi.

## Không đề xuất lại

Đã chốt hoặc đã có. Danh sách đầy đủ ở mục ["Không làm"](audit-flow-ux-2026-12-17.md#L168) của rà soát 17/12.

| Ý | Vì sao |
|---|---|
| Thêm mức chọn sẵn vào bảng "Khác…" của nước | Đặc tả water-quick-add chốt chỉ có ô số ([water-quick-add.md:35](specs/water-quick-add.md#L35)) |
| Nút "Bỏ qua" ở màn Giờ trong ngày | "Không làm" 17/12: nút "Tiếp tục" đã đi tiếp bằng một chạm |
| Gom hay đổi thứ tự thẻ ở Hôm nay | "Không làm" 17/12: thứ tự đã duyệt |
| Chuyển Xuất báo cáo ra khỏi Quyền riêng tư | Thiết kế report-export đã duyệt ([report-export.md:23](design/report-export.md#L23)) |
| Vuốt để xóa ở Nhật ký | Đã có, kèm Hoàn tác |
| Đổi giờ mặc định khi đánh dấu lần quá giờ | Rà soát 03/12 (mục L1) đã chốt là giờ lúc chạm |

## Chưa kiểm

- Không chạy app, không chạy test. Số chạm đếm theo code, chưa đếm trên máy thật.
- Chưa đọc kỹ các màn Chi tiết chất, Nhập theo nhãn, Món nhà nấu, Khôi phục sao lưu (đã rà ngày 17/12).

## Kết quả (18/12/2026, [status.md](status.md) mục 272)

Chủ dự án đồng ý làm các mục 1, 3, 4, 5, 6 và ý 1 của mục 7; mục 2 chỉ sửa tài liệu. [Đặc tả](specs/ux-thao-tac-2026-12-18.md), [thiết kế](design/ux-thao-tac-2026-12-18.md).

| Mục | Kết quả |
|---|---|
| 1 | Đã làm: "Đã uống cả {n}" dưới tiêu đề ngày có từ 2 lần; mỗi lần ghi đúng giờ lịch (`recordScheduledDoses(atScheduleTime: true)`), một giao dịch, một Hoàn tác. |
| 2 | Bản rà soát nhầm một nửa: thẻ ghi ngay là quyết định của chủ dự án ngày 08/12/2026 ([đặc tả next-dose-card](specs/next-dose-card.md), dòng 31); chỉ thiết kế cũ chưa ghi lại. Giữ code; sửa [next-dose-card](design/next-dose-card.md) và [mvp-overview](design/mvp-overview.md). Màn Lần uống hôm nay vẫn hỏi, vì đó là chỗ duy nhất ghi lần uống thêm khi gần giờ uống. |
| 3 | Đã làm: chưa có lịch thì nút chính "Đặt lịch", "Ghi lần uống" là nút chữ. |
| 4 | Đã làm: route `/product/:id/add-box` mở thẳng biểu mẫu; bốn chỗ gọi đổi sang route này; dòng "Sắp hết" ở Kho mở Quản lý hộp. Thông báo nhỏ giữ một nút Hoàn tác. |
| 5 | Đã làm: `lastWorkoutMinutes(code)`; chọn hoạt động khi chưa gõ ô phút thì điền số phút lần trước. Ghi một chạm ở "Gần đây": chưa làm, cần thiết kế riêng. |
| 6 | Đã làm: thư viện `2026.01.16-4` có `net_qty` và bảng `net_units` (tệp nén +0,26 MB). Chỉ điền khi đơn vị là viên như đơn vị đếm gợi ý, hoặc trùng hẳn (gói). |
| 7 | Ý 1 đã làm: "Đánh dấu" trên thẻ mở bộ chọn giờ rồi ghi cả khung giờ. Ý 2 (nút "+" ở kết quả tìm món) không làm: dễ ghi nhầm món. |
