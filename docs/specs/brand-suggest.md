# Đặc tả: Gợi ý tên hãng khi nhập tên sản phẩm

Trạng thái: Đã duyệt (chủ dự án 09/12/2026)  <!-- Nháp | Đã duyệt -->
Chủ dự án yêu cầu 09/12/2026.

## Mục tiêu

Khi người dùng tự thêm sản phẩm (chụp nhãn, hoặc thêm tay), ô "Tên sản phẩm" gợi ý tên hãng lấy từ thư viện DSLD.
- Ví dụ: gõ "SPORTS" thì xổ ra "Sports Research".
- Người dùng chọn hãng rồi gõ tiếp tên sản phẩm: "Sports Research Creatine Monohydrate".

Tên sản phẩm lấy từ thư viện DSLD đã có dạng "{hãng} {tên}" (vd. "SuperiorLabs Biotin"). Gợi ý này giúp sản phẩm tự thêm có tên cùng kiểu, ít gõ sai tên hãng.

## Ràng buộc

- Áp dụng quy tắc trong AGENTS.md.
- **Chỉ dữ liệu trên máy:** danh sách hãng lấy từ thư viện DSLD đi kèm bản cài (CC0). Không tra mạng, không gửi chữ người dùng gõ đi đâu.
- **Không gợi ý hay quảng cáo nhãn hàng:**
  - chỉ gợi ý khi người dùng đã gõ phần đầu tên hãng;
  - không có danh sách "hãng phổ biến";
  - không xếp hạng theo chất lượng.
  - Thứ tự gợi ý: khớp phần đầu trước, rồi theo bảng chữ cái.
- **Không đổi CSDL nhật ký:** sản phẩm vẫn chỉ có một trường tên; hãng ghép vào đầu tên. Không tách trường "hãng", vì tách sẽ phải chuyển đổi dữ liệu đã có.
- Không đổi gói dữ liệu, không đổi engine.

## Nguồn

- NIH DSLD (CC0): cột `brand_name` của bảng `products` trong `dsld_library.db`. Có 3.543 tên hãng khác nhau trên 94.612 sản phẩm.
- Một hãng có thể có vài cách viết, vd. "Sports Research" và "SportsResearch". App hiện cả hai, không gộp, vì nguồn không nói hai tên là một hãng.

## Thiết kế kỹ thuật

### Dữ liệu và interface

- `packages/dsld_library` có hàm mới `Future<List<String>> searchBrands(String prefix, {int limit = 6})`:
  - so khớp không phân biệt hoa thường, bỏ dấu tiếng Việt;
  - tên hãng **bắt đầu bằng** chuỗi đã gõ được xếp trước; sau đó tới tên có **một từ** bắt đầu bằng chuỗi đó (vd. gõ "research" ra "Sports Research");
  - trong mỗi nhóm, xếp theo bảng chữ cái.
  - Truy vấn `SELECT DISTINCT brand_name … LIKE` chạy trong isolate của thư viện, như các truy vấn hiện có. Không dựng lại tệp thư viện. Nếu đo trên máy thấy chậm hơn 100 ms thì mới thêm chỉ mục.
- Bản giả `FakeDsldLibraryRepository` có hàm tương ứng.
- `DsldRepository` (app) đưa hàm lên. ViewModel của màn "Sản phẩm mới" (`ProductInfoScreen`) gọi hàm này, đợi 250 ms sau lần gõ cuối mới tìm.

### Luồng xử lý

1. Người dùng gõ vào ô "Tên sản phẩm".
2. Gợi ý xổ ra khi ô có từ 2 ký tự và chưa có hãng nào được chọn ở đầu tên.
   - Dùng **từ đầu tiên trở đi** của chữ đã gõ để tìm, tối đa 3 từ. Ví dụ "sports res" vẫn ra "Sports Research".
3. Chọn một hãng: ô thành "{hãng} " (có dấu cách cuối), con trỏ ở cuối để gõ tiếp tên sản phẩm; danh sách đóng.
4. Danh sách không xổ lại khi:
   - đầu tên đã trùng đúng một hãng (đã chọn hoặc tự gõ đủ);
   - người dùng đóng danh sách: chạm ra ngoài, hoặc nhấn Back.
5. Thư viện DSLD chưa mở được, hoặc không có hãng khớp: không xổ gì, ô hoạt động như hiện nay.
6. Tên ghi từ ảnh nhãn (OCR, AI trên máy) được điền sẵn vào ô: vẫn gợi ý nếu phần đầu khớp một hãng.

### Thiết kế UX

Thiết kế UX làm ở bước 2, sau khi đặc tả này được duyệt. Hướng dự kiến:
- danh sách thả ngay dưới ô, tối đa 6 dòng;
- mỗi dòng là tên hãng, phần đã gõ in đậm;
- cuối danh sách có dòng nhỏ "Tên hãng từ thư viện DSLD".

## Tiêu chí đạt

- [ ] Gõ "sports" (thường), "SPORTS" (hoa) hay "spórts" (có dấu) đều ra "Sports Research" và "SportsResearch".
- [ ] Gõ "research" ra "Sports Research" sau các hãng bắt đầu bằng "Research".
- [ ] Chọn "Sports Research": ô thành "Sports Research ", con trỏ ở cuối; gõ "Creatine" ra "Sports Research Creatine"; danh sách không xổ lại.
- [ ] Gõ 1 ký tự, ô trống, hoặc đầu tên đã là một hãng: không xổ.
- [ ] Thư viện DSLD lỗi: không xổ, không báo lỗi, lưu sản phẩm vẫn được.
- [ ] Không có yêu cầu mạng nào (kiểm như `app_wide/privacy_rules_test`).
- [ ] Truy vấn trên S24 dưới 100 ms (đo bằng `tools/perf`).

## Điều chỉnh khi làm (10/12/2026)

- **Kết quả trả về** là `DsldBrandMatch` (tên hãng, vị trí phần khớp, trùng hẳn hay không) thay vì `List<String>`, để màn in đậm phần khớp mà không phải so lại chữ.
- **Cách tìm:** đọc danh sách hãng một lần (`SELECT DISTINCT brand_name`), giữ trong bộ nhớ của isolate rồi lọc khi gõ. Không dùng `LIKE` cho mỗi lần gõ, vì `LIKE` của SQLite không bỏ dấu và không khớp được đầu từ. Danh sách được đọc sẵn ngay sau khi mở thư viện (chạy nền, khoảng 0,2–0,5 giây một lần).
  - Đo trên máy tính với thư viện thật: mỗi lần gõ 0,6–0,9 ms; đọc danh sách lần đầu 240–440 ms.
  - Chưa đo trên S24, vì máy không nối adb.
- **Tên chỉ khác chữ hoa/thường, khoảng trắng hay dấu nháy** (vd. "NOW"/"Now", "Nature's Truth"/"Nature’s Truth") giữ một tên (85 nhóm trong dữ liệu). Tên khác chữ (vd. "Sports Research"/"SportsResearch") vẫn giữ cả hai như đặc tả.
- **"Đầu tên đã trùng hẳn một hãng":** không xổ khi người dùng đã gõ tiếp (có dấu cách sau tên hãng), hoặc khi không còn hãng nào dài hơn để gợi ý. Gõ "now" vẫn ra "NOW" và "NOW Foods", vì nếu ẩn ngay thì không bao giờ thấy "NOW Foods"; gõ "now " (có dấu cách) thì không xổ.
- **Với dữ liệu thật, gõ "research"** thì 6 dòng đã kín bởi 2 hãng bắt đầu bằng "Research" và các hãng xếp trước "Sports Research" theo bảng chữ cái, nên "Sports Research" không có trong danh sách. Quy tắc xếp đúng như tiêu chí (test dùng danh sách giả). Muốn ra "Sports Research" thì gõ "sports".

## Ngoài phạm vi

- Tách trường "hãng" riêng trong CSDL.
- Gợi ý **tên sản phẩm** của hãng đó: việc này đã có ở ô tìm "Thư viện sản phẩm (DSLD)".
- Gộp các cách viết khác nhau của cùng một hãng.
- Hãng không có trong DSLD: người dùng tự gõ như hiện nay.
