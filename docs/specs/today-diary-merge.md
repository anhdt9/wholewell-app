# Đặc tả: Gộp tab Hôm nay và Nhật ký

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/today-diary-merge.md](../design/today-diary-merge.md)
Thứ tự MVP: việc thêm, chủ dự án nêu ý định 07/12/2026. Phần thứ ba, **làm sau cùng**, của đợt gồm [water-quick-add](water-quick-add.md) (nước ghi nhanh) và [nutrient-groups](nutrient-groups.md) (vi chất theo nhóm, cảnh báo đường và muối); hai phần trước đã gộp (PR #174, 08/12/2026). Viết lại 08/12/2026 cho khớp màn Hôm nay hiện tại (khung "Cảnh báo hôm nay", bố cục ba phần).

## Mục tiêu

Hôm nay (đạt gì) và Nhật ký (đã ghi gì) là hai mặt của cùng một ngày, dùng chung thanh chọn ngày và nút "Ghi". Chủ dự án mở app chủ yếu để **xem thiếu gì, vượt gì**. Gộp thành **một tab Hôm nay**: cảnh báo và số liệu ở trên, những gì đã ghi ở dưới; Nhật ký đầy đủ thành màn con.

## Người dùng và tình huống

- Mở app thấy ngay cảnh báo hôm nay, vitamin, năng lượng; kéo xuống thấy các lần ghi mới nhất, sửa hay xóa được tại đó.
- Cần xem cả ngày, lọc, xếp theo bữa: "Xem tất cả" mở Nhật ký ngày.
- Xem ngày khác: thanh chọn ngày như hiện nay; mọi phần đổi theo ngày.
- Trên điện thoại. Thanh dưới còn 3 tab: Hôm nay, Bổ sung, Tôi.

## Ràng buộc

- Không số liệu hay chuẩn mới. Cách tính không đổi.
- Không quảng cáo ở màn Hôm nay (đã chốt). Ẩn số calo vẫn được tôn trọng.
- Luật phụ thuộc: `ui/today` không import `ui/diary` và ngược lại; phần dùng chung (dòng một lần ghi, vuốt xóa) chuyển sang `ui/common/`.
- Chia PR nhỏ, không đổi hành vi ở bước chuyển chỗ.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Bố cục Hôm nay (giữ ba phần đã chốt 08/12/2026, chỉ thêm một mục):**
  - **Trên** (như hiện nay): khung "Cảnh báo hôm nay", dòng thận trọng, chờ xóa Drive, lưu ý lịch, nhắc tuổi, "nhắc giờ có thể trễ", thẻ lần uống kế tiếp, thẻ gợi ý khi chưa ghi gì (đã bỏ 09/12/2026).
  - **Nội dung:** Nước uống, Vitamin và khoáng chất, Năng lượng, rồi **mới: "Đã ghi hôm nay"**.
  - **Cuối** (như hiện nay): "Bạn có biết", nhắc sao lưu, dòng lưu ý.
- **Bỏ hàng "Cần chú ý"** của bản nháp 07/12: khung "Cảnh báo hôm nay" đã cho thấy chất vượt, bộ lọc "Dưới mức khuyến nghị" cho thấy chất thiếu; thêm hàng tóm tắt là lặp.
- **"Đã ghi hôm nay":** tối đa 6 lần ghi mới nhất của ngày đang xem, đủ loại (món, bổ sung, nước, buổi tập), mới nhất ở trên. Mỗi dòng như dòng ở Nhật ký (biểu tượng loại, tên, giờ và lượng); chạm mở màn sửa đúng loại; vuốt trái xóa ngay, "Đã xóa …" kèm Hoàn tác (cùng cơ chế `delete_undo`). Dưới cùng "Xem tất cả ({n})" khi ngày có hơn 6 lần ghi, hoặc "Mở Nhật ký ngày" khi ít hơn (vẫn cần để lọc, xếp theo bữa). Ngày chưa ghi gì: không dựng mục (ghi bằng nút Ghi; thẻ gợi ý ở phần trên đã bỏ 09/12/2026). Xem ngày khác: tiêu đề "Đã ghi ngày {d/m}".
- **Nhật ký ngày:** giữ `DiaryScreen` và `DiaryViewModel` (lọc Tất cả, Món, Bổ sung, Nước, Tập; xếp theo bữa hoặc theo giờ; vuốt xóa, Hoàn tác; nút nổi Ghi/Sửa), mở như **màn con** qua `go_router` (route mới `AppRoutes.diary`, có nút quay lại, không thanh dưới), dùng ngày đang xem chung (`JournalDayRepository`), đổi ngày trong màn con thì Hôm nay cũng đổi theo.
- **Thanh dưới:** bỏ tab Nhật ký; chỉ số tab đổi (Bổ sung 2 → 1, Tôi 3 → 2), sửa mọi chỗ chọn tab (mở Bổ sung, Tôi từ thông báo, Back về Hôm nay). Rời Hôm nay sang Bổ sung hay Tôi thì về hôm nay như hiện nay (tab-return-today).
- **Ghép (sửa khi làm PR 1, 08/12/2026):** mục "Đã ghi hôm nay" là widget `DiaryRecentSection` của tính năng Nhật ký, dùng `DiaryViewModel` (thêm `recent`, `entryCount`, `day`, `setDay`); màn chính ghép vào `TodayScreen` qua tham số `recentEntries`. Nhờ vậy dòng, sửa, vuốt xóa dùng đúng một mã với Nhật ký (`DiaryEntryTile`), `TodayViewModel` không đổi, hai tính năng không import nhau. Mục chỉ nghe nhật ký khi được dựng (cuộn tới).
- **Lỗi và biên:** đang tải: mục chưa dựng (không khung chờ chặn màn); lỗi đọc: giữ thông báo lỗi hiện có của Hôm nay; xóa lỗi: dòng hiện lại kèm thông báo như Nhật ký.
- **Chia PR (mỗi PR giữ toàn bộ test qua):**
  1. Chuyển dòng một lần ghi và vuốt xóa của Nhật ký sang `ui/common/` (không đổi hành vi); thêm mục "Đã ghi hôm nay" và nút mở Nhật ký ngày (route con); tab Nhật ký vẫn còn.
  2. Bỏ tab Nhật ký, đổi chỉ số tab; sửa test và tài liệu.

## Tiêu chí đạt

- [x] Thanh dưới còn 3 tab; Back từ Bổ sung và Tôi về Hôm nay; mở Bổ sung từ thông báo ("Có sản phẩm sắp hết") đúng tab (không thông báo nào mở tab Tôi).
- [ ] "Đã ghi hôm nay" ở cuối phần nội dung, dưới thẻ Năng lượng, trên "Bạn có biết"; tối đa 6 lần ghi mới nhất của đúng ngày đang xem, mới nhất ở trên, đủ bốn loại.
- [ ] Chạm một dòng mở đúng màn sửa; vuốt xóa có Hoàn tác, số liệu cả màn cập nhật.
- [ ] "Xem tất cả ({n})" / "Mở Nhật ký ngày" mở Nhật ký ngày của đúng ngày, lọc và xếp như cũ; quay lại về Hôm nay đúng vị trí cuộn.
- [ ] Ngày chưa ghi gì: không có mục; ngày khác: tiêu đề "Đã ghi ngày {d/m}".
- [ ] Mọi chức năng cũ của Nhật ký còn dùng được (lọc, xếp theo giờ, vuốt xóa, sửa từng loại, nút Sửa ở ngày cũ).
- [ ] Chữ 200% ở 360 dp không tràn; vùng chạm 48 dp; TalkBack đọc tiêu đề mục và từng dòng.
- [ ] Hiệu năng: mở Hôm nay không chậm hơn bản hiện nay (bản dev, mốc `today_ready`).
- [ ] Test cũ chạm tab Nhật ký sửa theo đường mới; thêm test màn, ViewModel, điều hướng; luật phụ thuộc không thêm vi phạm.

## Ngoài phạm vi

- Hàng tóm tắt "Cần chú ý" (bỏ, xem trên).
- Dòng thời gian đầy đủ ngay trong Hôm nay (thay "Xem tất cả").
- Tab mới thế chỗ Nhật ký; gộp Bổ sung vào Hôm nay.

## Câu hỏi còn mở

Không còn. Đã chốt (chủ dự án 07/12/2026): thanh dưới còn 3 tab (Hôm nay, Bổ sung, Tôi). Bản viết lại 08/12/2026 cần chủ dự án duyệt: bỏ hàng "Cần chú ý"; "Đã ghi hôm nay" đặt cuối phần nội dung; ngày chưa ghi gì không dựng mục.
