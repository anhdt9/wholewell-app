# Đặc tả: Đợt sửa lỗi 2 (ngày cũ, dòng đạm béo carb)

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/ui-fixes-batch-2.md](../design/ui-fixes-batch-2.md)
Thứ tự MVP: mục 73 trong docs/status.md

## Mục tiêu

Chủ dự án yêu cầu ngày 01/12/2026, sau khi dùng thử bản dev.
- Khi xem ngày cũ, người dùng thấy ngay mình đang **sửa** ngày đó chứ không phải **ghi** cho hôm nay, và về lại hôm nay nhanh.
- Ba dòng đạm, béo, carb dưới thanh "Năng lượng đến từ" dễ đọc hơn.

## Người dùng và tình huống

- Người dùng lùi về hôm qua hay tuần trước để xem lại hoặc thêm món quên ghi, rồi muốn về hôm nay. Khi đã lùi nhiều ngày, bấm "Ngày sau" từng ngày rất chậm.
- Người dùng liếc thẻ năng lượng để biết bữa ăn trong ngày có lệch về đạm, béo hay carb không.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay CSDL.
- Ngày cũ vẫn ghi và sửa được: cả 4 loại (món ăn, bổ sung, nước, buổi tập) vẫn đi qua bảng Ghi như hiện nay.
- Ai không nhấn giữ được vẫn về hôm nay được bằng cách đang có: chạm tiêu đề "Hôm nay" (PR #98).
- Khoảng đạm, béo, carb là khoảng khuyến nghị, không phải giới hạn an toàn. Ra ngoài khoảng thì dùng màu nhắc nhẹ (hổ phách), không dùng màu đỏ `danger`.

## Nguồn

Không có số liệu hay quy tắc mới. Khoảng đạm, béo, carb vẫn lấy từ gói dữ liệu (AMDR, NASEM).

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi.
- **Interface:** không có interface mới. Chuỗi ARB:
  - mới: `homeEditAction` "Sửa", `homeNextDayLongPressHint` "Về ngày hôm nay", `todayMacroRangeShort` "{min}–{max}%", `todayMacroRangeLong` "Khuyến nghị {min}–{max}%" (chữ lớn), `todayMacroRangeHeader` "Khuyến nghị";
  - đổi chữ: `todayMacroWithin` "Trong khoảng", `todayMacroBelow` "Thấp hơn", `todayMacroAbove` "Cao hơn";
  - bỏ `todayMacroRange`.

### 1. Chữ ngày hôm nay đậm (đã làm trong PR này)

Ở thanh chọn ngày, hôm nay chữ đậm (700) màu `onSurface`; ngày khác chữ thường (400) màu `onSurfaceVariant`.

### 2. Thẻ Nước uống ở tab Hôm nay, ngày cũ

`_WaterCard`: nếu `isToday` là false thì bỏ mũi tên `›` và thẻ không chạm được (không có `InkWell`). Chữ "Đã uống … ml" hoặc "Chưa ghi nước" giữ nguyên.

### 3. Nút nổi ở tab Hôm nay và Nhật ký

Trong `home_screen.dart`:
- hôm nay: icon `plus`, chữ "Ghi" (như cũ);
- ngày khác: icon `pencil` (Lucide), chữ "Sửa".

Bấm vẫn mở bảng Ghi cho ngày đang xem; bảng không đổi.

### 4. Nhấn giữ mũi tên "Ngày sau" để về hôm nay

> Thay ngày 05/12/2026 (chủ dự án duyệt): bỏ thao tác nhấn giữ; khi xem ngày khác hôm nay có nút » "Về hôm nay" ở ngoài cùng bên phải ([today-alerts-bell](today-alerts-bell.md)). Phần dưới và tiêu chí của mục 4 giữ làm lịch sử.


Trong `_DaySwitcherPill`:
- nhấn giữ khi đang xem ngày khác thì gọi `onSelectDay(hôm nay)` và rung (`HapticFeedback.mediumImpact`);
- đang xem hôm nay thì nút đã tắt, nhấn giữ không làm gì;
- `IconButton` dùng nhấn giữ để hiện tooltip, nên bỏ `tooltip` khỏi nút này và bọc bằng `Semantics(label: "Ngày sau", onLongPressHint: "Về ngày hôm nay")`, để trình đọc màn hình vẫn đọc tên nút và báo có thao tác nhấn giữ.

### 5. Bố cục dòng đạm, béo, carb

Trong `_MacroShareSection` và `_MacroRow`:
- **Bỏ hàng chú giải** dưới thanh chồng ("■ Đạm 19%  ▨ Béo 42% …"), vì mỗi dòng bên dưới đã có ô màu và phần trăm, nên hai chỗ lặp nhau.
- **Mỗi nhóm một dòng, chia cột thẳng hàng:**
  - ô màu (`ShareSwatch`, đúng màu và họa tiết trên thanh) và tên;
  - phần trăm (đậm, căn phải, số đều nét);
  - khoảng khuyến nghị "10–35%" (xám);
  - trạng thái gồm icon và chữ: `circleCheck` màu `inRange` với "Trong khoảng"; `arrowUp` hoặc `arrowDown` màu `warningBorder` với "Cao hơn" hoặc "Thấp hơn". Chữ trạng thái màu `onSurfaceVariant`, hoặc `onSurface` khi ngoài khoảng.
- **Tiêu đề cột:** một hàng nhỏ màu xám, chỉ có chữ "Khuyến nghị" đặt trên cột khoảng.
- **Bỏ icon ⓘ:** icon này không bấm được và không cho thêm thông tin. Trạng thái giờ đã có icon riêng.
- **Chữ lớn** (`textScaler` > 1,3): mỗi nhóm thành 2 dòng. Dòng 1 là ô màu, tên và phần trăm; dòng 2 là "Khuyến nghị 10–35% · {icon} {trạng thái}". Hàng tiêu đề cột bị bỏ.
- **Trợ năng:** giữ nhãn `todayMacroSemantics` như cũ (đọc đủ tên, phần trăm, khoảng, trạng thái).

- **Lỗi và biên:**
  - Ngày trong tương lai không chọn được (như hiện nay).
  - Qua nửa đêm khi đang xem "hôm nay" cũ: `viewingToday` đã tính theo `clock.now()`, nên mọi chỗ trên dùng chung cờ này.
  - Ẩn số calo không ảnh hưởng mục 5, vì phần trăm năng lượng vẫn hiện như hiện nay.

## Tiêu chí đạt

- [ ] Tab Hôm nay, xem ngày cũ: thẻ Nước uống không có mũi tên, chạm vào không mở màn Ghi nước. Về hôm nay thì có mũi tên, chạm mở màn Ghi nước (test màn).
- [ ] Tab Hôm nay và Nhật ký, xem ngày cũ: nút nổi có chữ "Sửa" và icon bút, không còn chữ "Ghi". Hôm nay thì có "Ghi" và icon dấu cộng. Bấm "Sửa" mở bảng "Ghi cho {ngày}" của ngày đang xem (test màn).
- [ ] Đang xem ngày lùi 5 ngày, nhấn giữ "Ngày sau" thì về hôm nay ngay (test màn). Đang xem hôm nay, nhấn giữ không đổi ngày (test màn).
- [ ] Mũi tên "Ngày sau" vẫn có nhãn trợ năng "Ngày sau"; `pumpApp` kiểm trợ năng vẫn qua.
- [ ] Thẻ năng lượng:
  - không còn hàng chú giải;
  - mỗi nhóm hiện phần trăm, "10–35%" và một trong "Trong khoảng", "Cao hơn", "Thấp hơn";
  - không còn icon ⓘ;
  - icon trạng thái đúng màu (test màn).
- [ ] Thẻ năng lượng ở cỡ chữ 200% không tràn (test màn với `textScaler` 2).

## Ngoài phạm vi

- Nhấn giữ "Ngày trước" (nhảy về đầu tuần, đầu tháng).
- Đổi nội dung bảng Ghi khi sửa ngày cũ (tiêu đề "Ghi cho {ngày}" giữ nguyên).
- Ẩn nút ghi ở các thẻ khác ngoài thẻ Nước uống.
- Đổi thanh chồng "Năng lượng đến từ" hoặc vòng năng lượng.
