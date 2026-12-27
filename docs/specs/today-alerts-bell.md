# Đặc tả: Chuông cảnh báo hôm nay và thanh chọn ngày ở giữa

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/today-alerts-bell.md](../design/today-alerts-bell.md)
Thứ tự MVP: mục 78 trong docs/status.md

## Mục tiêu

Ở tab Hôm nay và Nhật ký:
- thanh chọn ngày nằm giữa thanh trên cùng;
- lề phải có chuông. Chạm chuông mở bảng tổng hợp mọi chất đang vượt giới hạn an toàn và mọi lưu ý lịch của hôm nay.

Dữ liệu trong bảng luôn khớp với dữ liệu lúc đó. Chủ dự án yêu cầu ngày 01/12/2026.

## Người dùng và tình huống

- Người dùng vừa uống thêm viên bổ sung và muốn xem ngay hôm nay có chất nào vượt giới hạn, có lưu ý lịch nào, mà không phải cuộn tab Hôm nay.
- Thẻ vượt giới hạn ở Hôm nay chỉ hiện chất vừa vượt gần nhất. Chuông là chỗ xem đủ mọi chất.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay CSDL. Không có thông báo hệ thống mới; "chuông" chỉ là nút trong app.
- Dùng đúng dữ liệu tab Hôm nay đang dùng, không tính riêng:
  - `TodayViewModel.ulFlags`: cờ vượt giới hạn của ngày, mỗi chất một cờ;
  - `TodayViewModel.groupedScheduleNotices`: lưu ý lịch hôm nay, gộp theo quy tắc.
- Chỉ hiện khi xem hôm nay, giống thẻ vượt giới hạn (ui-fixes-batch-1, mục 7).
- Màu: đỏ (`danger`) chỉ cho phần vượt giới hạn; lưu ý lịch dùng tông hổ phách hoặc xám như thẻ Lưu ý lịch.

## Nguồn

Không có số hay quy tắc mới. Giới hạn an toàn và quy tắc lịch lấy từ gói dữ liệu (NASEM, NIH ODS… như hiện nay).

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi.
- **Thanh trên cùng** (`home_screen.dart`), ở tab Hôm nay và Nhật ký:
  - **Bỏ chữ tiêu đề** "Hôm nay" / "Nhật ký": thanh chọn ngày đã ghi "Hôm nay, 1/12" và thanh tab dưới đã cho biết tab nào. Nếu giữ chữ tiêu đề, thanh chọn ngày không nằm giữa được trên màn hẹp mà không đè lên chữ.
  - Thanh chọn ngày là `title`, `centerTitle: true`.
  - Lề phải là một ô 48 dp ở ngoài cùng: xem hôm nay là chuông, xem ngày khác là nút » "Về hôm nay" (chủ dự án duyệt 05/12/2026), nền tonal của M3 để không lạc xa nút ›. Ô này luôn được chừa, kể cả khi trống, để thanh chọn ngày không xê dịch khi đổi ngày. Lề trái chừa cùng độ rộng cho cân.
  - Tab Bổ sung và Tôi giữ tiêu đề chữ như cũ.
- **Mất tính năng chạm tiêu đề "Hôm nay" để về hôm nay** (today-warnings-and-energy, mục 8), vì không còn tiêu đề. Vẫn về hôm nay được bằng:
  - nút » ở ngoài cùng bên phải khi đang xem ngày khác (từ 05/12/2026, thay thao tác nhấn giữ ›; nút › có lại bong bóng "Ngày sau");
  - chạm lại tab Hôm nay;
  - rời tab Bổ sung hoặc Tôi rồi quay lại.
- **Chuông** (`LucideIcons.bell`):
  - **Điều kiện hiện** (chủ dự án duyệt 01/12/2026):
    - đang xem hôm nay (`viewingToday`);
    - đã đọc xong cài đặt, nhật ký, lịch và kho (`loaded`, lịch và kho đã nạp), để chuông không chớp lúc mở app;
    - có ít nhất một chất vượt (`ulFlags`), hoặc có lưu ý lịch **chưa "Đã hiểu"**.

    Không đủ cả ba thì không hiện chuông, nhưng chỗ chuông vẫn được chừa.
  - **Không tính vào chuông:** lưu ý đã "Đã hiểu"; cờ trung bình 7 ngày; cờ lịch dự kiến vượt; lưu ý lịch mức khác "notice". Giống tab Hôm nay.
  - **Huy hiệu số** = số chất vượt + số lưu ý chưa "Đã hiểu" (sau gộp). Đỏ (`danger`) khi có chất vượt; hổ phách (`warningBorder`, chữ `onWarningContainer`) khi chỉ có lưu ý.
  - **Chỉ ở tab Hôm nay và Nhật ký.** Tab Bổ sung và Tôi không có chuông.
  - nhãn trợ năng "Cảnh báo hôm nay: {a} chất vượt giới hạn, {b} lưu ý lịch".
- **Bảng mở ra** khi chạm chuông: bảng kéo từ dưới lên (`showAppModalSheet`), cao tối đa 85% màn, cuộn được. Bảng bọc `ListenableBuilder` theo `TodayViewModel`, nên khi dữ liệu đổi lúc bảng đang mở thì nội dung cập nhật ngay.
  - Ví dụ dữ liệu đổi: qua nửa đêm, nhắc giờ ghi lần uống, khôi phục sao lưu.
  - Qua nửa đêm thì bảng hiện dữ liệu của ngày mới, tức là hôm nay mới.
  1. **Phần "Vượt giới hạn an toàn"**: mọi cờ trong `ulFlags`, sắp % vượt giảm dần. Mỗi chất một mục có:
     - tên chất;
     - lượng đã nạp (đỏ, đậm);
     - "Giới hạn {x} · vượt {y} ({z}%)", trong đó cụm "vượt" đỏ;
     - dòng phạm vi nếu khác "mọi nguồn";
     - mũi tên › mở Chi tiết chất, đồng thời đóng bảng.
     Cuối phần là một dòng lời khuyên chung: "Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn." Phần trống thì ghi "Không có chất nào vượt giới hạn an toàn." Từ 27/12/2026 ([kiem-toan-dinh-duong-quyet-dinh](kiem-toan-dinh-duong-quyet-dinh.md), mục 3): ngày có món thư viện chưa tách phần axit folic thêm vào thì ghi "Chưa thấy chất nào vượt giới hạn an toàn." và "Chưa tính được axit folic thêm vào {n} món."
  2. **Phần "Lưu ý lịch hôm nay"**: mọi mục trong `groupedScheduleNotices`, đủ chữ, không thu gọn, kèm "Lịch lúc 07:15 · 19:00". Hiện cả lưu ý đã bấm "Đã hiểu" ở tab Hôm nay; các lưu ý này không tính vào việc hiện chuông và số trên huy hiệu. Bảng vẫn mở được qua chuông khi có chất vượt. Không có lưu ý nào thì ẩn cả mục (đổi theo [rà soát UX 04/12/2026](../audit-ux-2026-12-04.md), mục 25).
- **Tab Hôm nay giữ nguyên** thẻ vượt giới hạn (một chất) và thẻ Lưu ý lịch.
- **Lỗi và biên:**
  - chưa có hồ sơ: không có báo cáo, nên không có chất vượt; chuông chỉ hiện nếu có lưu ý lịch chưa "Đã hiểu";
  - qua nửa đêm: ngày mới chưa có gì, nên chuông ẩn; đang xem ngày cũ thì cũng ẩn;
  - bảng đang mở mà cảnh báo và lưu ý cùng hết (vd. sửa lần uống): bảng ghi hai câu trống; đóng bảng thì chuông ẩn;
  - đang ở tab Nhật ký: chuông vẫn dùng dữ liệu hôm nay của `TodayViewModel` (hai tab dùng chung ngày);
  - cỡ chữ 200%: thanh chọn ngày co lại, chữ ngày rút gọn bằng dấu "…" như hiện nay.

## Tiêu chí đạt

- [ ] Tab Hôm nay và Nhật ký: không có chữ tiêu đề; thanh chọn ngày nằm giữa (tâm lệch tâm màn không quá 1 dp); chỗ chuông ở lề phải (test màn).
- [ ] Xem ngày cũ: không có chuông; thanh chọn ngày vẫn ở cùng vị trí (test màn).
- [ ] Xem ngày cũ: nút » nằm đúng chỗ chuông, bên phải ›; chạm thì về hôm nay và » biến mất. Xem hôm nay không có » (test màn).
- [ ] Hôm nay có kẽm, sắt vượt và 2 lưu ý: huy hiệu "4" màu đỏ. Bảng có:
  - phần vượt giới hạn với 2 mục, đủ lượng, giới hạn, % vượt, theo thứ tự % giảm dần;
  - phần lưu ý với 2 mục, đủ chữ và giờ (test màn).
- [ ] Chỉ có lưu ý, không chất vượt: huy hiệu hổ phách; phần vượt giới hạn ghi câu trống (test màn).
- [ ] Không có chất vượt và không có lưu ý: không có chuông; thanh chọn ngày vẫn ở giữa (test màn).
- [ ] Chỉ có lưu ý và đã bấm "Đã hiểu": không có chuông. Có thêm chất vượt: chuông hiện, huy hiệu chỉ đếm chất vượt, và bảng vẫn có lưu ý đã hiểu (test màn).
- [ ] Bảng đang mở, sửa dữ liệu làm hết cả cảnh báo lẫn lưu ý: bảng ghi hai câu trống (test màn).
- [ ] Bảng đang mở, ghi thêm lần uống làm một chất mới vượt: bảng có thêm mục đó mà không cần đóng mở lại (test màn).
- [ ] Chạm › ở một mục thì mở Chi tiết chất đó (test màn).
- [ ] Cỡ chữ 200%: thanh trên cùng không tràn; vùng chạm chuông ≥ 48 dp; `pumpApp` kiểm trợ năng qua.

## Ngoài phạm vi

- Thông báo hệ thống, lịch sử cảnh báo các ngày trước, đánh dấu đã đọc.
- Cờ trung bình 7 ngày và cờ theo lịch (vẫn không hiện ở Hôm nay).
- Đổi thẻ vượt giới hạn và thẻ Lưu ý lịch ở tab Hôm nay.
