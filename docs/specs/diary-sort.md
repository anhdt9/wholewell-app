# Đặc tả: Nhật ký xếp theo giờ, và sửa chữ khẩu phần thừa số

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/diary-sort.md](../design/diary-sort.md)
Thứ tự MVP: mục 81 trong docs/status.md

## Mục tiêu

- **A.** Tab Nhật ký xem được mọi mục của ngày theo thứ tự giờ (món, bổ sung, nước, buổi tập xen nhau), ngoài cách xem theo bữa như hiện nay. Chủ dự án yêu cầu 01/12/2026.
- **B.** Sửa chữ khẩu phần bị thừa số, vd. "1 1 (cup)", "1 2 tablespoon".
- **C.** Tab Hôm nay, thẻ Vitamin và khoáng chất: chip lọc (Tất cả, Có bổ sung, Dưới mức khuyến nghị, Vượt giới hạn an toàn) thành một hàng cuộn ngang như Nhật ký (chủ dự án yêu cầu 01/12/2026). Kèm sửa lỗi có sẵn: chữ trạng thái bảng đạm, béo, carb ("Trong khoảng") tràn 11 px ở màn rộng 360 dp, nay xuống dòng.
- **D.** Tab Bổ sung, thẻ Lần uống hôm nay: phần xem trước ghi mỗi lần uống một dòng ("✓ 07:00 Sản phẩm thử 1"), xem trước 2 lần đầu theo giờ, dòng dài cắt "…" (chủ dự án yêu cầu 01/12/2026; trước đây nối các lần bằng " · " trên 2 dòng). **Đổi 06/12/2026 (chủ dự án chọn):** thẻ này gộp với thẻ "Thời gian biểu uống" thành một thẻ lịch uống; phần xem trước từng lần thay bằng số lần đã uống, dòng cảnh báo vượt giới hạn và mỗi giờ uống hôm nay một thẻ nhỏ có trạng thái (xem [thiết kế](../design/ui-dong-bo.md), mục Bổ sung).

## Người dùng và tình huống

- Cuối ngày xem lại mình đã ăn, uống, tập gì theo trình tự thời gian.

## Ràng buộc

- Quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu, thư viện món, lược đồ CSDL.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

### A. Xếp theo giờ

- **Hàng lọc:** các chip lọc (Tất cả, Món ăn, Bổ sung, Nước, Buổi tập) thành **một hàng cuộn ngang** (hiện xuống 2 hàng). Nút **⇅** (`LucideIcons.arrowDownUp`, vùng chạm 48 dp) đứng yên ở lề phải hàng, không cuộn theo.
- **Chạm ⇅:** nút bật/tắt hai trạng thái, chạm là đổi ngay giữa "Theo bữa" (mặc định, như hiện nay) và "Theo giờ" (mới nhất trước); không menu, không bảng (chủ dự án góp ý 01/12/2026). Đang "Theo giờ" thì nút tô màu nhấn (nền `secondaryContainer`). Nhãn trợ năng: "Đang xếp theo bữa. Chạm để xếp theo giờ" / "Đang xếp theo giờ. Chạm để xếp theo bữa".
- **Chế độ "Theo giờ":** một danh sách liền (một thẻ), mọi mục đang hiện theo bộ lọc, mới nhất ở trên (món: giờ ghi; bổ sung: giờ uống; nước: giờ ghi; buổi tập: giờ bắt đầu). Cùng giờ thì theo thứ tự buổi tập, nước, bổ sung, món, rồi mục ghi sau trước. Chủ dự án đổi ngày 10/12/2026: ở mọi chế độ, mục mới nhất ở trên (trước đây sớm trước); ở "Theo bữa", trong mỗi nhóm cũng mới nhất ở trên, thứ tự các nhóm giữ nguyên.
  - Mỗi dòng giữ nguyên như ở chế độ "Theo bữa": icon, chữ, giờ, kcal, chạm để sửa, vuốt để xóa (ở loại đang vuốt được).
  - Không có tiêu đề nhóm (Món ăn, Bữa sáng…). Dòng món vẫn ghi bữa trong dòng phụ ("… · bữa sáng").
  - Bộ lọc vẫn áp dụng: lọc "Món ăn" + "Theo giờ" là các món xếp theo giờ, không chia bữa.
  - Không có mục nào: "Chưa ghi gì trong ngày này."
- **Nhớ lựa chọn:** lưu trong trạng thái giao diện (khóa mới `diary_sort`, giá trị `meal` hoặc `time`), qua `SettingsRepository.setDiarySort`; không đổi lược đồ CSDL. Bộ lọc vẫn không nhớ (như hiện nay).
- **ViewModel:** `DiaryViewModel.sortByTime` và `setSortByTime(bool)`; danh sách theo giờ dựng trong ViewModel (`timeline(filter)` trả các mục đã xếp), widget chỉ vẽ.

### B. Chữ khẩu phần

- Tên khẩu phần lấy từ USDA đã gồm số lượng ("1 (cup)", "2 tablespoon"), trong khi app ghi "{số phần} {tên khẩu phần}".
- Hàm dùng chung `portionLabel(qty, unit)` (`domain/`): tên khẩu phần bắt đầu bằng chữ số thì ghi "{số phần} × {tên}" ("1 × 1 (cup)", "2 × 2 tablespoon"); còn lại giữ "{số phần} {tên}" ("1 Tô", "150 Gram").
- Dùng ở mọi chỗ ghi số phần kèm tên khẩu phần: dòng phụ món ở Nhật ký, câu "Đã ghi …" / "Đã lưu …" sau khi ghi hoặc sửa món, mục "gần đây" ở màn Thêm món, mục món trong Chi tiết chất.
- Không đổi dữ liệu đã ghi, không dịch tên khẩu phần (dịch đơn vị và tách số lượng khỏi tên khẩu phần là một đợt riêng về thư viện món).

### Lỗi và biên

- Ghi lỗi lựa chọn "Theo giờ": vẫn đổi trên màn trong phiên này, lần mở sau về mặc định.
- Hai mục cùng phút: thứ tự cố định như trên, không nhảy khi dựng lại.
- Tên khẩu phần như "½ cup" hoặc bắt đầu bằng khoảng trắng: chỉ xét chữ số 0–9 ở ký tự đầu sau khi bỏ khoảng trắng.

## Tiêu chí đạt

- [x] Chip lọc một hàng cuộn ngang; ⇅ đứng yên ở lề phải, vùng chạm 48 dp.
- [x] Chọn "Theo giờ": món 07:00, nước 08:05, bổ sung 07:30, buổi tập 17:00 hiện đúng thứ tự 07:00, 07:30, 08:05, 17:00; không tiêu đề nhóm; chạm dòng mở đúng màn sửa; vuốt xóa lần uống vẫn được.
- [x] Lọc "Món ăn" + "Theo giờ": chỉ món, theo giờ, không chia bữa.
- [x] Đóng mở lại app (dựng lại màn): vẫn "Theo giờ"; ⇅ tô màu nhấn.
- [x] Món USDA "1 (cup)", 1 phần: "1 × 1 (cup) · bữa sáng"; món "Tô": "1 Tô · bữa sáng"; câu "Đã ghi …" cùng cách ghi. Ở Theo bữa bỏ "· bữa sáng" vì đã có tiêu đề bữa (rà soát UX 04/12/2026, mục 24).
- [x] Cỡ chữ 200%, rộng 360 dp: không tràn.
- [x] C: Hôm nay rộng 360 dp: chip lọc vi chất một hàng, chọn được chip cuối; bảng đạm, béo, carb không tràn.
- [x] D: 3 lịch 07:00, 07:15, 07:30: thẻ có 2 dòng (07:00, 07:15), mỗi dòng 1 dòng chữ cắt "…", không có 07:30.

## Ngoài phạm vi

- Xếp muộn trước; nhớ bộ lọc; dịch tên khẩu phần USDA; tách số lượng khỏi tên khẩu phần trong thư viện món.

## Câu hỏi còn mở

- Không (chủ dự án chốt theo đề xuất 01/12/2026: chỉ sớm trước, đổi thành mới nhất trước ngày 10/12/2026; nhớ lựa chọn, lọc vẫn áp dụng khi xếp theo giờ, sửa chữ khẩu phần cách A).
