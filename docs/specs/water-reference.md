# Đặc tả: Mức tham chiếu tổng nước trên thẻ Nước uống

Trạng thái: Đã duyệt
Thiết kế UX: [docs/design/water-reference.md](../design/water-reference.md)
Thứ tự MVP: mục 77 trong docs/status.md

## Mục tiêu

Người dùng thấy mức nước NASEM khuyến nghị cho giới và tuổi của mình, ghi rõ đó là **tổng nước gồm cả nước trong thức ăn**, để tự liệu lượng uống. App vẫn không đặt mục tiêu uống và không so số ml đã uống với mức này. Chủ dự án yêu cầu ngày 01/12/2026.

## Người dùng và tình huống

- Người dùng ghi nước và muốn biết "người như mình cần khoảng bao nhiêu nước mỗi ngày".

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md. Không đổi engine, gói dữ liệu hay CSDL.
- Số đã có trong gói: AI "Tổng nước" của NASEM theo nhóm tham chiếu (`water`, đơn vị L), gồm cả nhóm 14–18 cho người 18 tuổi.
- **Vẫn không có mục tiêu**, thanh tiến độ, phần trăm hay cảnh báo thiếu nước. Lý do không đổi: mức này gồm cả nước trong thức ăn và thay đổi theo thời tiết, vận động. Đặc tả này sửa quyết định ở [eligibility-caution-water.md](eligibility-caution-water.md) ("không hiện mức") và dòng tương ứng trong [plan.md](../plan.md), mục 4: nay hiện mức để tham khảo, nhưng vẫn không so sánh.
- Không hiện chữ "AI" hay tên chuẩn viết tắt.
- **Sửa 09/12/2026 (chủ dự án quyết):** nước đã uống đạt từ 90% mức tham chiếu thì dòng tham chiếu có dấu tích xanh ở đầu và chữ cùng màu xanh. Đây là quy tắc của app, không phải chuẩn. Vẫn không có mục tiêu, thanh, phần trăm hay cảnh báo: uống nhiều hơn mức không có màu cảnh báo vì NASEM không đặt giới hạn cho nước. So riêng nước uống với mức gồm cả thức ăn là cách tính thận trọng: khi nước uống đã tới 90% thì tổng nước đã đủ. Xem [small-fixes-12-09](../design/small-fixes-12-09.md).

## Nguồn

- NASEM, *Dietary Reference Intakes for Water, Potassium, Sodium, Chloride, and Sulfate*, chương 6 (Water): <https://www.nationalacademies.org/read/10925/chapter/6>. Số đã có trong `tools/build_pack.py` kèm link và ô đối chiếu. Đặc tả này không thêm hay đổi số.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi.
- **Interface:**
  - `TodayViewModel.waterReferenceLiters` (`double?`) lấy `pack.nutrients['water'].target[driGroupFor(pack, profile)]`; trả `null` khi chưa có hồ sơ hoặc nhóm không có số;
  - chuỗi ARB mới `todayWaterReference`: "Tham chiếu tổng nước: {liters} L/ngày, gồm cả nước trong thức ăn".
- **Luồng xử lý:** thẻ Nước uống ở tab Hôm nay thêm một dòng chữ nhỏ màu `onSurfaceVariant` dưới dòng "Đã uống …" hoặc "Chưa ghi nước".
  - Số lít hiện dấu phẩy thập phân, vd. "2,7".
  - Dòng chỉ hiện khi xem hôm nay; xem ngày cũ thì không có dòng này (chủ dự án yêu cầu 01/12/2026, sau khi xem bản thử).
  - Không có thanh, phần trăm hay màu cảnh báo.
- **Lỗi và biên:**
  - chưa có hồ sơ: không hiện dòng;
  - chế độ thận trọng: vẫn hiện như thường, vì đây là số của chuẩn và không bị điều chỉnh;
  - người 18 tuổi: dùng nhóm 14–18 (nam 3,3 L, nữ 2,3 L) như các chất khác.

## Tiêu chí đạt

- [ ] Nữ 30 tuổi: thẻ Nước uống có "Tham chiếu tổng nước: 2,7 L/ngày, gồm cả nước trong thức ăn" (**từ 07/12/2026 rút gọn thành "Tham chiếu 2,7 L/ngày, tính cả thức ăn"** khi chủ dự án yêu cầu thẻ Nước thật gọn, xem [water-quick-add](water-quick-add.md)). Nam 30 tuổi: 3,7 L. Nam 18 tuổi: 3,3 L (test màn).
- [ ] Thẻ không có thanh tiến độ hay phần trăm; uống 3.000 ml vẫn không có cảnh báo hay màu khác (test màn).
- [ ] Xem ngày cũ: không có dòng tham chiếu; về hôm nay thì hiện lại (test màn).
- [ ] `plan.md` và đặc tả `eligibility-caution-water.md` ghi lại quyết định mới.

## Ngoài phạm vi

- Mục tiêu uống nước, ước tính nước trong thức ăn (nhắc uống nước: [thời gian biểu uống nước](water-schedule.md), 10/12/2026).
- Hiện mức tham chiếu ở màn Ghi nước hay Nhật ký.
