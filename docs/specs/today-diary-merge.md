# Đặc tả: Gộp tab Hôm nay và Nhật ký

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/today-diary-merge.md](../design/today-diary-merge.md)
Thứ tự MVP: việc thêm, chủ dự án nêu ý định 07/12/2026. Phần thứ ba, **làm sau cùng**, của đợt gồm [water-quick-add](water-quick-add.md) (nước ghi nhanh) và [nutrient-groups](nutrient-groups.md) (vi chất theo nhóm, đường và muối).

## Mục tiêu

Hôm nay (đạt gì) và Nhật ký (đã ghi gì) là hai mặt của cùng một ngày, dùng chung thanh chọn ngày và nút "Ghi". Chủ dự án mở app chủ yếu để **xem thiếu gì, vượt gì**, và chú ý **đường, muối**. Gộp thành **một tab Hôm nay**: số liệu thiếu, vượt, đường, muối ở trên; những gì đã ghi ở dưới.

## Người dùng và tình huống

- Mở app thấy ngay hôm nay vượt gì, thiếu gì, đường và muối đang ở đâu; kéo xuống thấy các món, lần uống, nước đã ghi và sửa được tại đó.
- Xem ngày khác: dùng thanh chọn ngày như hiện nay; mọi phần của màn đổi theo ngày.
- Trên điện thoại. Thanh dưới còn 3 tab: Hôm nay, Bổ sung, Tôi.

## Ràng buộc

- Không số liệu hay chuẩn mới ở đặc tả này (muối và nhóm vi chất ở [nutrient-groups](nutrient-groups.md)). Cách tính không đổi.
- Không quảng cáo ở màn Hôm nay (đã chốt). Ẩn số calo vẫn được tôn trọng.
- Màn Hôm nay hiện dài (khoảng 1.450 dòng mã) và nhiều test: chia PR nhỏ, không đổi hành vi ở PR chuyển chỗ.

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Bố cục màn Hôm nay mới (từ trên xuống):**
  1. Thanh ngày (chuông cảnh báo), thẻ nhắc đang có (tuổi tăng, nhắc sao lưu…).
  2. **Cần chú ý:** một hàng tóm tắt "Vượt: {chất, chất} · Thiếu: {n} chất" từ `combinedFlags` và danh sách thiếu mức đủ; chạm một mục thì cuộn tới và mở chất đó ở phần Vi chất.
  3. **Đường và muối** (thẻ, ở [nutrient-groups](nutrient-groups.md)).
  4. **Lần uống tiếp theo** (thẻ hiện có).
  5. **Vitamin và khoáng chất** (7 nhóm gập mở, ở [nutrient-groups](nutrient-groups.md)).
  6. **Năng lượng và đa lượng** (thẻ hiện có), **Nước** (thẻ có ghi nhanh, ở [water-quick-add](water-quick-add.md)).
  7. **Đã ghi hôm nay:** nhật ký gọn, các lần ghi **mới nhất trước**, mỗi dòng giờ · tên · lượng, chạm sửa, vuốt xóa như Nhật ký hiện nay; tối đa 6 dòng và nút "Xem tất cả" mở **Nhật ký ngày** đầy đủ.
  8. Lưu ý, thẻ mẹo, nhắc sao lưu, dòng miễn trừ (như hiện nay).
- **Nhật ký ngày:** giữ `DiaryScreen` và `DiaryViewModel` hiện có (bộ lọc Tất cả, Món, Bổ sung, Nước, Tập; xếp theo bữa hoặc theo giờ; xóa vuốt, Hoàn tác), nhưng mở như **một màn con** từ "Xem tất cả" (có nút quay lại, đúng ngày đang xem), không còn là tab. Nhờ đó không viết lại logic Nhật ký, chỉ đổi chỗ vào.
- **Thanh dưới:** bỏ tab Nhật ký; còn Hôm nay, Bổ sung, Tôi. Chỉ số tab và các chỗ chọn tab (`_selectTab(...)`, nút Back về Hôm nay, mở Bổ sung từ thông báo) đổi theo. Nút nổi "Ghi" chỉ còn ở Hôm nay (và Nhật ký ngày).
- **ViewModel:** `TodayViewModel` thêm `recentEntries` (các lần ghi mới nhất của ngày, đủ loại, dùng chung nguồn với `DiaryViewModel`); không import nhau (luật phụ thuộc): phần dùng chung đi qua repository hoặc use case.
- **Phụ thuộc đặc tả:** làm sau khi [water-quick-add](water-quick-add.md) và [nutrient-groups](nutrient-groups.md) đã gộp (thẻ Nước, Vi chất, Đường và muối là của hai đặc tả đó).
- **Lỗi và biên:** ngày không có gì ghi: "Chưa ghi gì" kèm nút Ghi; dữ liệu đang tải: khung chờ từng phần (không chặn cả màn); xem ngày khác: không có nút ghi nhanh nước, "Đã ghi" của ngày đó.
- **Chia PR (mỗi PR giữ toàn bộ test qua):**
  1. [water-quick-add](water-quick-add.md).
  2. [nutrient-groups](nutrient-groups.md): hàm nhóm và màn nhóm; rồi số natri và thẻ Đường và muối.
  3. Thêm mục "Đã ghi hôm nay" và hàng "Cần chú ý" vào Hôm nay (Nhật ký vẫn còn tab).
  4. Bỏ tab Nhật ký, mở "Nhật ký ngày" từ "Xem tất cả"; sửa test và tài liệu.

## Tiêu chí đạt

- [ ] Thanh dưới còn 3 tab; không còn tab Nhật ký; Back từ Bổ sung và Tôi về Hôm nay.
- [ ] Hôm nay có đủ phần theo thứ tự trên; "Cần chú ý" liệt kê đúng chất vượt giới hạn và số chất thiếu mức đủ; chạm một mục đưa tới đúng chất.
- [ ] "Đã ghi hôm nay" hiện tối đa 6 lần ghi mới nhất của đúng ngày đang xem; sửa và xóa (có Hoàn tác) hoạt động như ở Nhật ký.
- [ ] "Xem tất cả" mở Nhật ký ngày của đúng ngày, có bộ lọc và xếp như cũ, quay lại về Hôm nay đúng vị trí cuộn.
- [ ] Đổi ngày ở thanh ngày làm mọi phần của màn đổi theo.
- [ ] Mọi chức năng cũ của Nhật ký còn dùng được (lọc, xếp theo giờ, xóa vuốt, sửa từng loại).
- [ ] Chữ 200% ở 360 dp không tràn ở từng phần; vùng chạm 48 dp; TalkBack đọc được thứ tự phần.
- [ ] Hiệu năng: mở Hôm nay không chậm hơn bản hiện nay (đo bằng bản dev, mốc `today_ready`).
- [ ] Test cũ chạm tab Nhật ký (khoảng 9 tệp) sửa theo đường mới; thêm test màn, ViewModel, điều hướng.

## Ngoài phạm vi

- Dòng thời gian đầy đủ ngay trong Hôm nay (thay "Xem tất cả"): để sau nếu "gọn 6 dòng" thấy thiếu.
- Tab mới thế chỗ Nhật ký (lịch, buổi tập…).
- Gộp màn Bổ sung vào Hôm nay.

## Câu hỏi còn mở

1. Thanh dưới còn 3 tab (Hôm nay, Bổ sung, Tôi): chủ dự án muốn để vậy, hay dành ô thứ tư cho việc khác?
2. "Đã ghi hôm nay" dưới cùng, tối đa 6 dòng rồi "Xem tất cả": thứ tự các phần ở mục Bố cục có cần đổi (vd. Đã ghi lên trên Năng lượng)?
