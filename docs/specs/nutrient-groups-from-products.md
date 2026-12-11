# Đặc tả: Chất của sản phẩm đang dùng lên danh sách vi chất

Trạng thái: Đã duyệt (10/12/2026, chủ dự án duyệt theo các đề xuất ở cuối tệp)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/nutrient-groups-from-products.md](../design/nutrient-groups-from-products.md)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 10/12/2026

> **Đổi 11/12/2026 (chủ dự án yêu cầu):** màn Hôm nay chỉ hiện thẳng bảy nhóm mặc định. Khi không lọc, mọi dòng sau Omega-3 (chất của kho, "Không có mức khuyến nghị", chất còn lại) nằm trong dòng gập "Các chất khác ({n})", theo đúng thứ tự trong tệp này; {n} đếm mọi chất bên trong. Khi lọc thì vẫn hiện thẳng như cũ. Phần dưới giữ nguyên để tra lịch sử.

## Mục tiêu

Khi thêm một sản phẩm vào kho, app đã biết người dùng sẽ uống những chất nào. Chất nào chưa có dòng riêng ở danh sách vi chất (Hôm nay) thì tự có dòng riêng, không nằm lẫn trong "Các chất khác".

## Hiện nay

- Danh sách vi chất ở Hôm nay có bảy nhóm cố định ([đặc tả nutrient-groups](nutrient-groups.md)): Magie, Canxi, Vitamin D3, Vitamin tổng hợp, Vitamin C, Kẽm, Omega-3. Mọi chất còn lại nằm trong dòng gập "Các chất khác ({n})".
- Ví dụ: uống viên sắt, hay viên có selen, crom, thì các chất đó chỉ thấy khi mở "Các chất khác".
- `nutrientGroups(extra: …)` đã chừa sẵn chỗ thêm nhóm ở cuối.

## Người dùng và tình huống

- Thêm sản phẩm sắt bisglycinat vào kho: từ đó "Sắt" có dòng riêng ngay dưới bảy nhóm, thấy tổng trong ngày mà không phải mở "Các chất khác".
- Lưu trữ sản phẩm đó (không uống nữa): "Sắt" về lại "Các chất khác".

## Ràng buộc

- Không đổi số: tổng, mức khuyến nghị, giới hạn an toàn vẫn do engine tính như hiện nay; chỉ đổi chất nào có dòng riêng.
- Không đổi lược đồ, không lưu gì thêm: danh sách tính lại từ kho mỗi lần.
- Natri vẫn ở thẻ Đường và muối, không lên danh sách này (như đặc tả nutrient-groups).

## Nguồn

Không có con số hay quy tắc mới. Mức khuyến nghị, giới hạn lấy từ gói dữ liệu như hiện nay.

## Thiết kế kỹ thuật

- **Chất của kho:** mọi chất của thành phần các sản phẩm chưa lưu trữ, kể cả sản phẩm chưa đặt lịch hay kho đã hết.
- **Nhóm thêm:** mỗi chất của kho **có mức khuyến nghị** và chưa thuộc bảy nhóm mặc định thành một nhóm một chất, nằm sau bảy nhóm, theo thứ tự chất như trong "Các chất khác". Chất đó không còn trong "Các chất khác".
- **Dòng "Không có mức khuyến nghị (n)"** (chủ dự án duyệt thêm 11/12/2026), ngay trên "Các chất khác", gom:
  - chất ghi theo tên trên nhãn (creatine, inositol, CoQ10…): lượng là tổng các lần uống bổ sung trong ngày, cùng tên thì cộng (đổi được giữa µg, mg, g), chỉ hiện lượng;
  - bo, niken, vanadi: gói dữ liệu chỉ có giới hạn, hiện lượng kèm giới hạn mỗi ngày, vượt thì báo như mọi chất.
  - Không gồm EPA, DHA (đã ở Omega-3), dòng calo, chất béo, đường, cholesterol trên nhãn, và dòng nhãn không ghi lượng.
- **Cách hiện:** dòng nhóm thêm giống dòng Magie, Kẽm: tổng, thanh, mở ra từng nguồn (món ăn, từng sản phẩm). Bộ lọc (Tất cả, Có bổ sung, Dưới mức, Vượt) áp như mọi nhóm.
- **Đã làm thêm khi code (11/12/2026):** chất ghi theo tên của lần uống trong ngày mà kho không còn (sản phẩm đã lưu trữ, ghi một lần) vẫn hiện lượng trong dòng này; bo, niken, vanadi không có trong kho mà có lượng hay vượt giới hạn cũng nằm ở dòng này (trước đây nằm ở "Các chất khác" khi vượt), nên không mất cảnh báo nào.
- **Tính ở đâu:** hàm thuần trong `domain/nutrient_groups.dart` nhận các nhóm mặc định và chất của kho, trả nhóm thêm. ViewModel của Hôm nay lấy chất của kho từ cache kho bổ sung đang nghe (thành phần sản phẩm chưa lưu trữ), truyền vào `nutrientGroups(extra: …)`.
- **Màn 7 ngày và Chi tiết chất:** cùng danh sách nhóm như Hôm nay.

## Tiêu chí đạt

- [x] Kho chỉ có sản phẩm canxi, vitamin D: danh sách như hiện nay (bảy nhóm, không nhóm thêm).
- [x] Thêm sản phẩm có sắt và selen: "Sắt", "Selen" có dòng riêng sau bảy nhóm, theo thứ tự của "Các chất khác"; "Các chất khác" bớt đúng hai chất đó.
- [x] Sản phẩm chưa có lịch, hay kho đã hết, vẫn tính.
- [x] Lưu trữ sản phẩm đó: hai chất về lại "Các chất khác".
- [x] Chất đã thuộc bảy nhóm (vd. kẽm, vitamin B12) không thành nhóm thêm.
- [x] Natri không thành nhóm thêm.
- [x] Sản phẩm có creatine: dòng "Không có mức khuyến nghị (1)" ghi "Creatine 0 g" lúc chưa uống, "Creatine 5 g" sau khi ghi; không có thanh, phần trăm.
- [x] Sản phẩm có bo: nằm trong dòng đó kèm giới hạn; vượt giới hạn thì báo đỏ và có trong bộ lọc "Vượt giới hạn an toàn".
- [x] EPA, DHA, dòng calo, chất béo, đường, cholesterol, dòng không ghi lượng: không nằm trong dòng đó.
- [x] 7 ngày: chất ghi theo tên không hiện; bo, niken, vanadi hiện trung bình.
- [x] Tổng và cảnh báo vượt giới hạn của mọi chất không đổi so với trước.

## Ngoài phạm vi

- Người dùng tự chọn, tự xếp, ẩn nhóm; nhóm theo món ăn; giữ nhóm thêm sau khi lưu trữ sản phẩm.

## Đã chốt (chủ dự án, 10/12/2026)

1. Lưu trữ sản phẩm thì chất của nó về lại "Các chất khác".
2. Nhóm thêm xếp theo thứ tự chất của "Các chất khác".
