# Đặc tả: Ghi nhiều món trong một bữa

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/food-multi-log.md](../design/food-multi-log.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc thêm, chủ dự án yêu cầu 09/12/2026; mục 161 trong [docs/status.md](../status.md). Nguồn yêu cầu: [kiểm giao diện 03/12/2026](../audit-ui-2026-12-03.md) ("giảm số lần chạm khi ghi món") và [rà soát Flutter best practices 08/12/2026](../audit-flutter-best-practices-2026-12-08.md) ("đứt luồng khi ghi nhiều món trong một bữa"). Làm trước [food-repeat-meal](food-repeat-meal.md), vì đặc tả đó dùng mục "Vừa ghi" ở đây.

## Mục tiêu

Một bữa ăn Việt thường có 3–5 món: cơm, canh, món mặn, rau, tráng miệng. Hiện ghi xong một món thì màn Ghi món đóng, về Hôm nay. Món thứ hai phải bấm lại Ghi → Món ăn, nên bữa trưa 3 món mất 9 lần chạm dù cả 3 món đều có trong Gần đây.

Đặc tả này cho **ghi liên tiếp nhiều món mà không rời màn Ghi món**. Ghi xong một món thì vẫn ở màn đó, bữa đã chọn giữ nguyên, các món vừa ghi hiện ngay trên màn. Ghi xong cả bữa thì bấm "Xong" hoặc quay lại.

## Người dùng và tình huống

- **Ghi bữa trưa sau khi ăn.** Người dùng mở Ghi → Món ăn, chạm "Cơm trắng" trong Gần đây, tìm "canh chua" rồi chọn khẩu phần, sau đó chạm "Cá kho". Cả 3 món ghi trong một lần mở màn. Nếu cả 3 món đều có trong Gần đây, việc này mất 6 lần chạm (Ghi → Món ăn → 3 món → Xong) thay vì 9.
- **Ghi nhầm món thứ hai.** Bấm "Hoàn tác" trên thông báo nhỏ. Nếu thông báo đã tắt, vuốt xóa dòng đó trong mục "Vừa ghi".
- **Món thứ ba làm một chất vượt giới hạn an toàn.** Bảng cảnh báo mở như hiện nay, nhưng mở ngay trên màn Ghi món. Đóng bảng thì người dùng vẫn ở màn Ghi món.
- **Ghi bữa của ngày khác.** Người dùng mở Ghi món khi Hôm nay hoặc Nhật ký ngày đang xem ngày cũ. Mọi việc giống như trên; món ghi vào ngày đang xem.

## Ràng buộc

- **Không có số liệu, chuẩn hay quy tắc mới.**
- **Mỗi món vẫn được lưu ngay** khi chạm món Gần đây, hoặc khi bấm Lưu ở màn khẩu phần hay màn Nhập theo nhãn, như hiện nay.
  - Không có "giỏ" chờ lưu.
  - Người dùng thoát giữa chừng thì các món đã ghi vẫn còn.
- **Mỗi lần ghi chỉ có một phản hồi,** như hiện nay ([ui-dong-bo](../design/ui-dong-bo.md), mục C1).
  - Phản hồi là thông báo nhỏ có nút "Hoàn tác", hoặc bảng cảnh báo khi có chất mới vượt giới hạn.
  - Phản hồi hiện trên màn Ghi món. Khi quay về Hôm nay, app không hiện thêm phản hồi nào.
- **Cảnh báo giữ cách tính hiện nay.** Gồm cảnh báo vượt giới hạn, việc đánh dấu cảnh báo đã đọc, và cảnh báo đường bổ sung mỗi bữa. Mỗi lần ghi, app vẫn so báo cáo của ngày trước và sau khi ghi.
- **Theo các thiết kế đã duyệt:**
  - Danh sách trải hết chiều rộng màn, không dùng thẻ, không kẻ đường giữa các dòng ([ui-dong-bo](../design/ui-dong-bo.md)).
  - Dòng "Nhập theo nhãn" vẫn ở cuối danh sách ([food-library](../design/food-library.md)).
  - Chữ chỉ dùng độ đậm 400 và 500.
- **Không gợi ý món hay gợi ý bữa** (AGENTS.md: không gợi ý thực đơn).

## Nguồn

- Không có số liệu hay quy tắc mới.

## Thiết kế kỹ thuật

- **Dữ liệu:** không đổi lược đồ. Mục "Vừa ghi" chỉ là danh sách mã các món đã ghi trong lần mở màn này. Danh sách nằm trong ViewModel của màn và mất khi màn đóng.
- **Interface:** không có service hay hàm engine mới.
  - `AddFoodViewModel` thêm `sessionLogged`: các `FoodEntry` vừa ghi, món mới nhất ở trên. Sau mỗi lần ghi thành công, ViewModel đọc lại món theo mã trong phản hồi (`savedFoodId`) bằng `FoodRepository.foodById`.
  - ViewModel vẫn nghe `FoodRepository` như hiện nay. Khi nhật ký đổi, nó đọc lại các mã trong mục và bỏ những mã không còn, ví dụ món đã bị xóa từ bảng cảnh báo.
  - Vuốt xóa một dòng trong mục "Vừa ghi" dùng lại đường xóa của Nhật ký ngày: `JournalDayRepository.deleteEntry` và `showDeleteResult` (thông báo "Đã xóa {tên}" kèm "Hoàn tác").
  - "Hoàn tác" và "Sửa" trên phản hồi vẫn dùng `FoodLogFollowUp`. Vì màn Ghi món không còn đóng sau mỗi lần ghi, mã có thể gọi thẳng qua ViewModel nếu như vậy gọn hơn.
- **Luồng xử lý:**
  1. **Mở Ghi món:** như hiện nay. Bữa mặc định theo giờ, có Gần đây, "Món bạn đã lưu" và ô tìm.
  2. **Ghi một món:** chạm món trong Gần đây; hoặc chọn món thư viện hay món đã lưu rồi bấm Lưu ở màn khẩu phần; hoặc bấm Lưu ở màn Nhập theo nhãn. Sau đó:
     - Màn con đóng và quay về Ghi món. Màn Ghi món không đóng.
     - Màn tìm, nếu đang mở, cũng đóng và xóa chữ đã gõ.
     - Phản hồi hiện trên màn Ghi món.
     - Món vừa ghi được thêm vào đầu mục "Vừa ghi".
  3. **Bữa giữ nguyên giữa các lần ghi.** Nếu người dùng đổi bữa giữa chừng, các món ghi sau đó vào bữa mới. Mỗi dòng trong "Vừa ghi" ghi rõ bữa của món đó.
  4. **"Hoàn tác" trên phản hồi** xóa món khỏi nhật ký và bỏ dòng đó khỏi mục "Vừa ghi".
  5. **Thoát:** bấm "Xong" trên thanh trên (chỉ hiện khi đã ghi ít nhất một món), nút quay lại, hoặc cử chỉ quay lại. App không hỏi lại, vì mọi món đều đã lưu. Màn trước tự cập nhật nhờ cache đang theo dõi nhật ký.
- **Giờ ghi:** mỗi món lấy giờ mặc định tại lúc ghi món đó (`defaultAtFor`), như hiện nay. App không dùng lại giờ của món đầu tiên cho các món sau.
- **Lỗi và biên:**
  - **Ghi lỗi:** thông báo "Chưa lưu được. Thử lại" hiện trên màn Ghi món; mục "Vừa ghi" không thêm dòng.
  - **Đang ghi một món** (dòng Gần đây có vòng xoay): các dòng khác tắt như hiện nay. Chạm nhanh hai lần vào cùng một món không ghi thành hai món.
  - **Thông báo của món trước còn đang hiện khi ghi món sau:** thông báo mới thay thông báo cũ, theo cách `ScaffoldMessenger` vẫn làm. Muốn bỏ món trước thì vuốt xóa dòng của nó trong mục "Vừa ghi".
  - **Thư viện món hỏng:** dải báo lỗi hiện như hiện nay. Gần đây, "Món bạn đã lưu" và Nhập theo nhãn vẫn ghi liên tiếp được.

## Tiêu chí đạt

- [ ] Ghi một món trong Gần đây:
  - màn Ghi món vẫn mở;
  - thông báo nhỏ "Đã ghi {món}, {lượng}" có nút "Hoàn tác" và hiện trên màn này;
  - mục "Vừa ghi" có đúng một dòng.
- [ ] Ghi liên tiếp 3 món, mỗi món qua một đường: Gần đây, món thư viện qua màn khẩu phần, Nhập theo nhãn.
  - Nhật ký có đúng 3 món, đúng bữa đang chọn, đúng ngày đang xem.
  - Mục "Vừa ghi" có 3 dòng, món mới nhất ở trên.
- [ ] Ghi từ màn tìm: màn khẩu phần đóng, màn tìm đóng và xóa chữ, người dùng về danh sách của Ghi món.
- [ ] Đổi bữa giữa chừng: món ghi sau vào bữa mới; mỗi dòng "Vừa ghi" ghi đúng bữa của món đó.
- [ ] "Hoàn tác" trên thông báo xóa món khỏi nhật ký và khỏi mục "Vừa ghi"; các món khác giữ nguyên.
- [ ] Vuốt xóa một dòng "Vừa ghi" thì món bị xóa. "Hoàn tác" khôi phục món, giống vuốt xóa ở Nhật ký ngày.
- [ ] Món làm một chất mới vượt giới hạn:
  - bảng cảnh báo mở trên màn Ghi món;
  - "Đã hiểu" đóng bảng, người dùng vẫn ở màn Ghi món;
  - "Hoàn tác lần ghi" xóa món và bỏ dòng đó khỏi mục "Vừa ghi".
- [ ] "Xong", nút quay lại và cử chỉ quay lại đều về màn trước, không có hộp hỏi, không có phản hồi thêm. Hôm nay hiện đủ các món đã ghi.
- [ ] Mỗi lần ghi chỉ có một phản hồi: không vừa bảng vừa thông báo, và không có thông báo thứ hai khi quay về Hôm nay.
- [ ] Ghi lỗi: hiện "Chưa lưu được. Thử lại", mục "Vừa ghi" không thêm dòng.
- [ ] `pumpApp` kiểm trợ năng không báo lỗi. Trình đọc màn hình đọc được số món trong mục "Vừa ghi" khi số đó đổi.

## Ngoài phạm vi

- Giỏ món chờ lưu một lần; ghi cả bữa bằng một nút. Trường hợp bữa đã từng ghi thuộc [food-repeat-meal](food-repeat-meal.md).
- Đổi khẩu phần ngay trên dòng Gần đây (rà soát 08/12 có nêu; nếu cần sẽ làm thành việc riêng).
- Ghim món; gợi ý món theo bữa hay theo giờ.
- Ghi nhiều sản phẩm bổ sung một lần (ghi bổ sung có luồng riêng).
- Đổi vị trí dòng "Nhập theo nhãn".

## Câu hỏi còn mở

1. **Sau mỗi lần ghi, ở lại màn Ghi món hay đóng như cũ?**
   - Đề xuất: ở lại, như mô tả ở trên, vì bữa nhiều món là trường hợp hay gặp.
   - Cách ít đổi hơn: vẫn đóng về Hôm nay, và thông báo nhỏ có thêm nút "Ghi thêm món". Nhưng mục C1 của ui-dong-bo quy định thông báo chỉ có một nút, và nút đó đang là "Hoàn tác". Cách này phải bỏ "Hoàn tác", hoặc thêm nút thứ hai, trái với thiết kế đã duyệt.
2. **Có nút "Xong" trên thanh trên, hay chỉ dùng nút quay lại?** Đề xuất có "Xong", hiện khi đã ghi ít nhất một món, để người dùng biết món đã lưu và có lối thoát rõ ràng. Nút quay lại vẫn làm cùng việc.
3. **Đặt mục "Vừa ghi" ở đâu?**
   - Đề xuất: ở đầu danh sách, trên Gần đây, mỗi món một dòng.
   - Cách khác: một thanh thu gọn ở cuối màn, ví dụ "Đã ghi 3 món".
   - Thiết kế UX sẽ chốt.
4. **Món vừa ghi có lên đầu Gần đây không?** Gần đây được đọc lại sau mỗi lần ghi, nên món vừa ghi sẽ lên đầu. Đề xuất giữ như vậy: chạm lần nữa là ghi thêm một phần, ví dụ thêm một bát cơm.
