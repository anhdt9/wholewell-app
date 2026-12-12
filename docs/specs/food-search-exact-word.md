# Đặc tả: Tìm món ưu tiên khớp trọn từ và đúng dấu

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: không cần (không đổi màn, chỉ đổi thứ tự kết quả tìm)
Thứ tự MVP: phát hiện ở [status.md](../status.md) mục 217, sau [tên tiếng Việt cho thư viện món](food-names-vi.md)

## Mục tiêu

Gõ một từ tiếng Việt ngắn ("ổi", "ớt", "bơ", "sả", "lê") thì món đúng nằm trong vài kết quả đầu. Hiện app chỉ tìm theo đầu từ (tiền tố) và bỏ dấu. Vì vậy "ổi" khớp "oil", "ớt" khớp "other", và "bơ" lẫn với "bò". Các món có tên tiếng Anh dài bị xếp lên trước món đúng.

## Người dùng và tình huống

- Người dùng gõ nhanh một từ vào ô tìm ở Ghi → Món ăn, hoặc khi chọn nguyên liệu cho món nhà nấu.
- Người dùng gõ có dấu (bàn phím tiếng Việt) hoặc không dấu. Cả hai cách đều phải dùng được như hiện nay.

## Ràng buộc

- Tìm hoàn toàn trên máy, trong thư viện món chỉ đọc đi kèm bản cài.
- Không đổi số liệu món, không đổi engine, CSDL nhật ký hay màn hình.
- Vẫn thoát ký tự đặc biệt như hiện nay (`buildSafeFts5MatchQuery`), không để chuỗi gõ vào thành cú pháp FTS5.
- Truy vấn vẫn nhanh: trung bình dưới 20 ms như đặc tả thư viện món (hiện khoảng 0,4 ms).

## Nguồn

Không có con số hay quy tắc dinh dưỡng mới. Đây là cách xếp hạng tìm kiếm của app.

## Thiết kế kỹ thuật

### Dữ liệu (thư viện món)

- `tools/build_food_library.py` thêm bảng chỉ mục thứ hai `foods_fts_vi(name_vi, aliases_vi)`, `content='foods'`, `tokenize='unicode61 remove_diacritics 0'`. Bảng này giữ dấu, nên "bơ" và "bò" là hai từ khác nhau. Không đổi bảng `foods_fts` hiện có.
- Thư viện tăng `library_version`. Bảng món, khẩu phần, chất giống hệt bản trước (so như PR tên tiếng Việt).

### Cách tìm (`SqliteFoodLibraryRepository.search`, `packages/food_library`)

Chuỗi rỗng: không đổi. Chuỗi có chữ: tìm theo ba tầng, rồi ghép kết quả theo thứ tự tầng, bỏ món đã có ở tầng trên, cắt ở `limit`.

1. **Khớp trọn từ, đúng dấu.** Chỉ chạy khi chuỗi gõ có chữ mang dấu tiếng Việt. Mỗi từ gõ (chữ thường) phải khớp trọn một từ trong `foods_fts_vi` (không thêm `*`).
2. **Khớp trọn từ, không dấu.** Mỗi từ không dấu phải khớp trọn một từ trong `foods_fts` (không thêm `*`).
3. **Khớp đầu từ, không dấu.** Như hiện nay (`"từ"*`).

- Trong mỗi tầng giữ cách sắp xếp hiện nay: món Việt soạn sẵn trước, rồi điểm `bm25`, rồi tên ngắn trước.
- Lúc đang gõ dở ("thit b"), tầng 1 và 2 thường không có gì, tầng 3 cho kết quả như hiện nay.
- Dart không có hàm chuẩn hóa Unicode sẵn. Tầng 1 dùng chuỗi gõ như bàn phím gửi vào: bàn phím tiếng Việt trên Android, iOS gửi chữ dựng sẵn (NFC). Nếu chuỗi có dấu tổ hợp rời (hiếm), tầng 1 có thể không khớp. Khi đó tầng 2 và 3 vẫn chạy, kết quả không tệ hơn hiện nay.
- `FakeFoodLibraryRepository` (bản giả để test app) không đổi.

### Kiểm tra

- `tools/check_food_library.py` (CI) dùng đúng ba tầng như app, thay cho câu SQL một tầng hiện nay. Bộ truy vấn `vi_search_cases.json` thêm các từ ngắn: "ổi", "ớt", "bơ", "na", "sả", "lê", "mận", "dứa", "su su", "bí đỏ", "ba chỉ", "cá mú", "mì ý". Mỗi truy vấn phải có món mong đợi trong 5 kết quả đầu, kể cả 371 truy vấn đang có.
- Test `packages/food_library`:
  - "bơ" ra quả bơ và không xếp món bò lên trước.
  - "ổi" ra quả ổi.
  - Chuỗi đặc biệt vẫn an toàn.
  - Test "tính calo sau khi cắt N dòng" so với cách tìm mới thay cho câu SQL cũ.
- `tools/check_vietnamese_foods.py` đo lại thời gian (ba câu truy vấn mỗi lần tìm).

### Lỗi và biên

- Thư viện cũ không có `foods_fts_vi`: không xảy ra, vì thư viện đi kèm bản cài cùng code. Thiếu bảng thì mở thư viện báo lỗi toàn vẹn như mọi lỗi thư viện khác.
- Từ gõ trùng với từ phổ biến ("ca" khớp mọi "cá") thì tầng 2 nhiều kết quả. Thứ tự trong tầng giữ như hiện nay.

## Tiêu chí đạt

- [ ] 13 truy vấn từ ngắn nêu trên đều có món đúng trong 5 kết quả đầu.
- [ ] 371 truy vấn đang có vẫn đạt.
- [ ] "bơ" (có dấu): món bò không đứng trước quả bơ. "bo" (không dấu) vẫn ra cả hai.
- [ ] Chuỗi rỗng, chuỗi ký tự đặc biệt, chuỗi đang gõ dở cho kết quả như hiện nay.
- [ ] Số liệu món, khẩu phần không đổi so với thư viện trước.
- [ ] Truy vấn trung bình dưới 20 ms.

## Ngoài phạm vi

- Sửa lỗi gõ sai chính tả, tìm gần đúng, từ đồng nghĩa ngoài tên gọi khác đã có.
- Đổi giao diện ô tìm, thêm bộ lọc.
- Đổi thứ tự "món Việt soạn sẵn trước".
- Tìm trong thư viện bổ sung DSLD.

## Câu hỏi còn mở

Không có.
