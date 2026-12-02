# Đặc tả: Việc để sau, đợt 1 (màn Ghi nước, đóng góp ở Chi tiết chất, chất thiếu số liệu)

Trạng thái: Nháp
Thiết kế UX: [docs/design/later-batch-1.md](../design/later-batch-1.md) (làm sau khi đặc tả được duyệt)
Thứ tự MVP: mục 90 trong docs/status.md

## Mục tiêu

Làm ba việc trong [danh sách việc để sau](../later/README.md), do chủ dự án ghi khi dùng thử bản dev ngày 30/11/2026:

- **Mục 1:** màn Ghi nước gọn và dễ bấm hơn: nút Lưu ở đáy màn, ba lượng chọn nhanh giãn đều.
- **Mục 2:** phần "Đóng góp hôm nay" ở Chi tiết chất gộp các lần giống nhau. Hiện mỗi lần uống là một dòng, nên uống một sản phẩm kẽm 6 lần thì ra 6 dòng giống hệt nhau.
- **Mục 4:** chất mà thư viện món hầu như không có số liệu (vd. florua, clorua) không hiện "0 / … · 0%" như thể người dùng ăn thiếu.

Không làm trong đợt này:
- mục 3 (đã xong ở status mục 81);
- mục 5, 7 (hiệu năng, chuẩn bị phát hành);
- mục 6 (đường từ bổ sung theo bữa; chờ chủ dự án quyết).

## Người dùng và tình huống

- Mục 1: ghi một cốc nước bằng một tay, hoặc gõ lượng khác khi bàn phím đang mở.
- Mục 2: mở Chi tiết chất (vd. kẽm) sau một ngày uống cùng một sản phẩm nhiều lần, hoặc ăn cùng một món nhiều bữa.
- Mục 4: xem danh sách vitamin và khoáng chất ở Hôm nay, thấy florua 0% dù đã ăn đủ bữa.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md.
- Không đổi gói dữ liệu, engine, `reference_engine.py`, fixtures hay lược đồ CSDL.
- Không thêm số liệu florua, clorua… từ nguồn khác: thư viện món chỉ dùng USDA FoodData Central.
- Mục 4 là cách hiển thị của app, không phải chuẩn dinh dưỡng; ngưỡng 5% là quy tắc của app.

## Nguồn

- Mục 4: độ phủ tính từ `app/assets/food_library.db` (USDA FoodData Central, CC0). Đếm ngày 03/12/2026 trên 7.551 món, chỉ đếm món có lượng lớn hơn 0:

  | Chất | Số món có số liệu | Tỷ lệ | Hiện ở danh sách Hôm nay |
  |---|---|---|---|
  | Crom, florua, clorua | 0 | 0% | Có (có mức khuyến nghị) |
  | Bo, niken, vanadi | 0 | 0% | Chỉ khi vượt giới hạn (không có mức khuyến nghị) |
  | Tổng nước | 0 | 0% | Không (thẻ Nước uống riêng) |
  | Iốt | 51 | 0,68% | Có |
  | Molypden | 69 | 0,91% | Có |
  | Biotin | 113 | 1,5% | Có |
  | Vitamin B5 (chất kế tiếp) | 1.357 | 18% | Có, hiện số như thường |

- Mục 1, 2: không có số hay quy tắc mới.

## Thiết kế kỹ thuật

### Mục 1. Bố cục màn Ghi nước (`app/lib/ui/log/widgets/water_log_screen.dart`)

- **Nút Lưu ghim ở đáy màn** (`bottomNavigationBar` + `SafeArea`), cao 48 dp, như màn chọn khẩu phần. Khi bàn phím mở, nút nằm ngay trên bàn phím; thân màn cuộn được.
- **Ba lượng chọn nhanh 150/250/500 ml** thành một hàng ba ô rộng bằng nhau, phủ hết chiều ngang, thẳng lề với ô "Số khác". Hàng này cho phép không chọn ô nào (khi gõ số khác). Ở cỡ chữ lớn, chữ trong ô không bị cắt.
- **Thứ bậc chữ:**
  - "Đang ghi cho {ngày}" (chỉ khi ghi cho ngày khác hôm nay) thành một dòng thông tin có icon lịch, chữ thường màu `onSurfaceVariant`, thay cho chữ đậm;
  - nhãn "Chọn nhanh" và "Số khác" cùng một kiểu chữ.
- **Nút "Xóa khỏi nhật ký"** (khi sửa) vẫn ở trong thân màn, dưới ô Giờ, không ghim.
- Không đổi `WaterLogViewModel`, cách lưu, kiểm lượng hợp lệ, snack hoàn tác.

### Mục 2. Đóng góp hôm nay ở Chi tiết chất (`app/lib/ui/nutrient/`)

- **Model:** `DoseContribution` thêm `doseId`, `productId`, `at`; `FoodContribution` thêm `entryId`, `at`. Thêm `ContributionGroup`, tính trong `NutrientDetailViewModel`:
  - tên;
  - loại: bổ sung, thực phẩm, thực phẩm tăng cường;
  - `countsTowardUl`;
  - số lần;
  - tổng lượng;
  - danh sách mục, sớm trước.

  `contributions` giữ nguyên để test cũ chạy; màn dùng `contributionGroups`. Ghi nhớ theo bản dữ liệu ngày như hiện nay (rà soát P2-1).
- **Khóa gộp:**
  - Lần uống: `productId`. Lần uống không có sản phẩm thì gộp theo tên; không có tên thì vào nhóm "Bổ sung".
  - Món: gộp theo tên món.
  - Khóa gồm cả `countsTowardUl`, nên dòng tính và dòng không tính vào giới hạn không bao giờ chung nhóm.
  - Một lần uống có nhiều dòng cùng chất (vd. hai dạng magie) vẫn là một lần. Số lần đếm theo `doseId` hoặc `entryId`, không theo dòng.
- **Tên nhóm:**
  - Lần uống theo sản phẩm lấy tên đã lưu trên lần uống.
  - Tên rỗng thì lấy tên sản phẩm theo `productId`, qua repository sản phẩm đã có cache.
  - Vẫn không có tên thì giữ "Bổ sung".
- **Mỗi nhóm một dòng:**
  - Nhóm có một lần: giữ nguyên nội dung dòng hiện nay (tên, số khẩu phần, loại, dạng, lượng trên nhãn, tính hay không tính vào giới hạn).
  - Nhóm có từ 2 lần:
    - tiêu đề là tên;
    - dòng phụ gồm số lần và loại, kèm dạng và lượng trên nhãn khi mọi lần giống nhau. Khác dạng thì ghi "nhiều dạng"; khác lượng trên nhãn thì bỏ phần lượng trên nhãn.
    - bên phải là tổng lượng.
  - Sắp nhóm theo tổng lượng, nhiều nhất trước.
- **Chạm nhóm có từ 2 lần:** mở ra từng lần (giờ, khẩu phần, lượng), chạm lại thì thu gọn. Không lưu trạng thái mở khi rời màn.
- **Đường kẻ:** bỏ `Divider` giữa các dòng, cách dòng 8 dp.
- Chế độ "7 ngày" không đổi.

### Mục 4. Chất thư viện món hầu như không có số liệu

- `tools/build_food_library.py` ghi thêm vào `app/assets/food_library_manifest.json` mảng `nutrientsWithoutFoodData`: id các chất trong gói có số liệu ở dưới 5% số món.
  - Manifest hiện tại được cập nhật bằng cùng phép tính, đọc từ thư viện đã có; không dựng lại thư viện, SHA-256 của `food_library.db` không đổi.
  - Danh sách theo số đếm ở mục Nguồn: `chromium`, `fluoride`, `chloride`, `boron`, `nickel`, `vanadium`, `water`, `iodine`, `molybdenum`, `biotin`.
- **App:** `bootstrap.dart` đã đọc manifest thư viện món; thêm việc đọc danh sách này thành một tập id chỉ đọc. `TodayViewModel` và `NutrientDetailViewModel` nhận tập này qua phần lắp ghép. Thiếu trường (manifest cũ) thì coi là tập rỗng, tức hiện như hiện nay.
- **Tab Hôm nay, danh sách vitamin và khoáng chất**, với chất trong tập:
  - **Tổng trong ngày bằng 0:**
    - thay "0 / … · 0%" bằng chữ "Chưa có số liệu" màu `onSurfaceVariant`, thanh để trống;
    - chạm vẫn mở Chi tiết chất;
    - bộ lọc "Dưới mức khuyến nghị" bỏ qua dòng này; "Tất cả" vẫn hiện.
  - **Tổng lớn hơn 0** (thường do bổ sung, hoặc món tự nhập theo nhãn): hiện số như các chất khác.
- **Chi tiết chất** của các chất này luôn có thêm một dòng ghi chú, ở cả chế độ "Hôm nay" và "7 ngày": thư viện món ăn hầu như chưa có số liệu chất này, nên lượng từ món ăn có thể chưa được tính.
  - Câu chữ chốt ở bước thiết kế.
  - Ghi chú không nói người dùng thiếu hay đủ.

### Lỗi và biên

- **Mục 1:**
  - Ở cỡ chữ 200%, màn rộng 360 dp, ba ô chọn nhanh không tràn.
  - Chế độ sửa vẫn hiện nút xóa.
- **Mục 2:**
  - Lần uống đã sửa số khẩu phần vẫn gộp đúng; tổng nhóm bằng tổng các lần.
  - Ngày không có mục nào: giữ thông báo trống hiện nay.
- **Mục 4:**
  - Chế độ thận trọng và ẩn calo không ảnh hưởng.
  - Chất trong tập đang vượt giới hạn (từ bổ sung) có tổng lớn hơn 0, nên hiện số và cờ vượt như thường.

## Tiêu chí đạt

- [ ] **Mục 1** (test màn ở cỡ chữ thường và 200%, màn 360 dp):
  - nút Lưu nằm ở đáy màn, cả khi danh sách ngắn;
  - ba ô chọn nhanh rộng bằng nhau và thẳng lề với ô "Số khác";
  - chọn ô rồi gõ số khác thì bỏ chọn ô, và ngược lại;
  - ghi cho ngày khác hôm nay thì có dòng "Đang ghi cho …" kèm icon;
  - không tràn khung.
- [ ] **Mục 2** (test ViewModel và màn):
  - 6 lần uống cùng sản phẩm thành một nhóm "6 lần", tổng đúng;
  - chạm mở ra 6 dòng có giờ, sớm trước; chạm lại thu gọn;
  - món cùng tên gộp lại;
  - dòng tính và không tính vào giới hạn không chung nhóm;
  - một lần uống có hai dòng cùng chất được đếm 1 lần;
  - lần uống tên rỗng lấy tên sản phẩm;
  - nhóm một lần hiện như dòng hiện nay;
  - không còn `Divider` giữa các dòng.
- [ ] **Mục 4:**
  - manifest có `nutrientsWithoutFoodData` đúng danh sách ở mục Nguồn;
  - một test đếm lại từ `food_library.db` và so với manifest;
  - Hôm nay: florua với tổng 0 hiện "Chưa có số liệu", không có trong lọc "Dưới mức khuyến nghị"; ghi một lần uống có florua thì hiện số;
  - Chi tiết chất florua có dòng ghi chú; kẽm thì không;
  - manifest thiếu trường thì hiện như cũ.
- [ ] `docs/later/README.md` ghi mục 1, 2, 4 đã xong.

## Ngoài phạm vi

- Thêm số liệu florua, clorua, crom… từ nguồn khác.
- Đổi cách engine tính tổng hay phần trăm.
- Gộp ở chế độ "7 ngày" của Chi tiết chất.
- Mục 3, 5, 6, 7 của danh sách việc để sau.

## Câu hỏi còn mở

1. **Mục 4:** danh sách để sau chỉ ghi florua và clorua. Đề xuất áp cho mọi chất có số liệu ở dưới 5% số món, tức thêm crom, iốt, molypden, biotin, vì cùng hiện 0% dù đã ăn. Anh đồng ý mở rộng không?
2. **Mục 4:** ngưỡng 5% là quy tắc của app. Giữ 5% hay chọn số khác?
