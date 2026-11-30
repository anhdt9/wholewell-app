# Đặc tả: Thao tác khi xem ngày khác hôm nay

Trạng thái: Nháp
Thiết kế UX: [docs/design/past-day-actions.md](../design/past-day-actions.md)
Thứ tự MVP: mục 73 trong docs/status.md (cùng PR với chữ ngày hôm nay đậm)

## Mục tiêu

Khi xem một ngày cũ, người dùng phải thấy ngay mình đang **sửa** ngày đó chứ không phải **ghi** cho hôm nay, và phải về lại hôm nay nhanh. Chủ dự án yêu cầu ngày 01/12/2026.

## Người dùng và tình huống

- Người dùng lùi về hôm qua hay tuần trước để xem lại hoặc bổ sung món quên ghi, rồi muốn quay về hôm nay.
- Khi lùi xa nhiều ngày, bấm "Ngày sau" từng ngày một để về hôm nay thì rất chậm.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay CSDL.
- Vẫn ghi hoặc sửa được dữ liệu của ngày cũ: cả 4 loại (món ăn, bổ sung, nước, buổi tập) vẫn đi qua bảng Ghi như hiện nay.
- Trợ năng: ai không nhấn giữ được vẫn về hôm nay được bằng cách đang có, là chạm tiêu đề "Hôm nay" (từ PR #98).

## Nguồn

Không có số liệu hay quy tắc chuẩn; đây chỉ là thay đổi giao diện.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi.
- **Interface:** không có interface mới. Thêm 2 chuỗi ARB: `homeEditAction` "Sửa" và `homeNextDayLongPressHint` "Về ngày hôm nay" (gợi ý trợ năng cho thao tác nhấn giữ).
- **Luồng xử lý:**
  1. **Thẻ Nước uống ở tab Hôm nay** (`_WaterCard`): nếu `isToday` là false thì bỏ mũi tên `›` và thẻ không chạm được (không có `InkWell`). Chữ "Đã uống … ml" hoặc "Chưa ghi nước" giữ nguyên.
  2. **Nút nổi ở tab Hôm nay và Nhật ký** (`home_screen.dart`):
     - hôm nay giữ icon `plus` và chữ "Ghi";
     - ngày khác đổi thành icon `pencil` (Lucide) và chữ "Sửa".
     Bấm vẫn mở bảng Ghi cho ngày đang xem; bảng không đổi.
  3. **Mũi tên "Ngày sau"** (`_DaySwitcherPill`):
     - nhấn giữ khi đang xem ngày khác thì gọi `onSelectDay(hôm nay)` và rung nhẹ (`HapticFeedback.mediumImpact`);
     - đang xem hôm nay thì nút đã tắt, nhấn giữ không làm gì;
     - `IconButton` dùng nhấn giữ để hiện tooltip, nên bỏ `tooltip` khỏi nút này và thay bằng `Semantics(label: "Ngày sau", onLongPressHint: "Về ngày hôm nay")`, để trình đọc màn hình vẫn đọc tên nút và báo có thao tác nhấn giữ.
- **Lỗi và biên:**
  - Ngày trong tương lai không chọn được (như hiện nay), nên không có trường hợp đó.
  - Qua nửa đêm khi đang xem "hôm nay cũ": `viewingToday` đã tính theo `clock.now()`, nên mọi chỗ trên dùng chung cờ này.

## Tiêu chí đạt

- [ ] Tab Hôm nay, xem ngày cũ: thẻ Nước uống không có mũi tên, chạm vào không mở màn Ghi nước. Về hôm nay thì có mũi tên và chạm mở màn Ghi nước (test màn).
- [ ] Tab Hôm nay và Nhật ký, xem ngày cũ: nút nổi có chữ "Sửa" và icon bút, không còn chữ "Ghi". Hôm nay thì có chữ "Ghi" và icon dấu cộng. Bấm "Sửa" mở bảng "Ghi cho {ngày}" của ngày đang xem (test màn).
- [ ] Đang xem ngày lùi 5 ngày, nhấn giữ mũi tên "Ngày sau" thì về hôm nay ngay (chữ "Hôm nay, …") (test màn).
- [ ] Đang xem hôm nay, nhấn giữ mũi tên "Ngày sau" không đổi ngày (test màn).
- [ ] Mũi tên "Ngày sau" vẫn có nhãn trợ năng "Ngày sau"; `pumpApp` kiểm trợ năng vẫn qua.

## Ngoài phạm vi

- Nhấn giữ mũi tên "Ngày trước" (nhảy về đầu tuần, đầu tháng…).
- Đổi nội dung bảng Ghi khi sửa ngày cũ (tiêu đề "Ghi cho {ngày}" giữ nguyên).
- Ẩn nút ghi ở các thẻ khác ngoài thẻ Nước uống.
