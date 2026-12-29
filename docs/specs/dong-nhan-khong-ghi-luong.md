# Đặc tả: Báo chất mà nhãn không ghi lượng (sản phẩm từ thư viện nhãn)

Trạng thái: Đã duyệt (chủ dự án duyệt 29/12/2026, gồm cả nhóm C)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/dong-nhan-khong-ghi-luong.md](../design/dong-nhan-khong-ghi-luong.md)
Bổ sung cho: [dsld-library](dsld-library.md), [label-reading-accuracy](label-reading-accuracy.md) mục 5

## Mục tiêu

Khi thêm sản phẩm bằng mã vạch hay tìm tên, người dùng biết chất nào có trên nhãn mà app **không tính**, vì nhãn không ghi lượng. Hiện app bỏ các chất này mà không nói gì, nên người dùng có thể tưởng sản phẩm không có chất đó.

## Người dùng và tình huống

- Quét mã vạch một thanh đạm. Nhãn ghi "Calcium 8%", "Iron 4%", không có số mg. Hôm nay app chỉ hiện các chất khác, không nhắc canxi và sắt.
- Quét một hộp vitamin C dạng nhai. Nhãn ghi "Sodium <40 mg". Hôm nay app hiện dòng Natri với câu "Chưa có lượng. Bấm Sửa và nhập theo nhãn", và không cho lưu tới khi nhập một số hay xóa dòng. Nhãn không có số chính xác để nhập.

## Hiện trạng

Đo 29/12/2026 (nhóm A chỉ đếm vitamin và khoáng): chạy bộ ánh xạ của app trên cả thư viện (bản `2026.01.16-6`, 94.612 sản phẩm), rồi đối chiếu bản JSON gốc của NIH DSLD.

| Nhãn ghi | App hôm nay | Số chất | Sản phẩm |
|---|---|---|---|
| **A.** Chỉ có %, không có lượng ("Calcium 8%") | Bỏ, không báo | 4.779 | 994 |
| **B.** Như A, nhưng DSLD ghi `%` ở cột đơn vị | Bắt sửa hay xóa mới lưu được | tối đa 163 | 40 |
| **C.** Ít hơn một mức ("<1 g", "<40 mg") | Bắt sửa hay xóa mới lưu được | 1.088 | 1.047 |
| Đơn vị app không biết ("1667 mcg RE") | Đã hiện, bắt chọn đơn vị | 418 | 371 |

- A, B, C cộng lại là 2.012 sản phẩm, khoảng 2% thư viện.
- Nhóm A hay gặp nhất: canxi, sắt, phốt pho, vitamin A, vitamin C. Ở 374 sản phẩm có ít nhất một chất từ 25% trở lên, ở 115 sản phẩm có chất từ 100% trở lên.
- Nhóm C chủ yếu là chất xơ và đường bổ sung ghi "<1 g".
- Nhóm đơn vị lạ đã xử lý đúng, không đổi gì.
- Ngoài ra có 3.618 dòng vitamin, khoáng ghi 0%. Coi như sản phẩm không có chất đó: không báo, không đếm ở bảng trên.

## Ràng buộc

- **Không đổi % ra lượng.** Theo AGENTS.md, Daily Value chỉ dùng để bắt số đọc sai. Ngoài ra không biết nhãn tính % theo bảng nào: vitamin C 100% là 60 mg ở bảng cũ, 90 mg ở bảng hiện hành.
- Số % chỉ hiện đúng như in trên nhãn, để người dùng nhận ra dòng đó. App đã hiện số này ở câu "Số này đọc theo % in trên nhãn". Không giải thích % của mức nào, không so với mức khuyến nghị.
- "<1 g" không tính là 0 và không tính là 1.
- Không gợi ý lượng, không cảnh báo mới.

## Nguồn

- NIH DSLD (CC0), bản JSON 2026-01-16 đang dùng: `ingredientRows[].quantity[].dailyValueTargetGroup[].percent` và `operator`.
- Hai bảng Daily Value: 21 CFR 101.9(c)(8)(iv), (c)(9), đã có trong gói dữ liệu. Không thêm số mới.

## Thiết kế kỹ thuật

### Hành vi

1. Màn Xác nhận thành phần có thêm mục **"Nhãn không ghi lượng"**, sau danh sách thành phần. Mỗi chất một dòng: tên chất và chữ in trên nhãn ("8%", "<1 g").
2. Đầu mục có một câu nói rõ hậu quả: các chất này **không được tính vào tổng và cảnh báo**.
3. Mục này **không chặn lưu** và không tính vào số dòng phải xác nhận. Nhóm B, C chuyển từ danh sách thành phần sang đây, nên hết bị bắt sửa.
4. Mỗi dòng có nút "Thêm", mở bảng Thêm dòng đã chọn sẵn chất, ô lượng để trống. Dùng khi người dùng biết lượng từ nơi khác, vd. trang của nhà sản xuất. Xác nhận xong thì chất vào danh sách thành phần và rời mục này. Cách làm giống mục "Chưa nhận ra" của ảnh nhãn.

### Dòng nào vào mục

- Chất phải là vi chất app theo dõi, chất xơ hay đường bổ sung, và nhãn ghi % lớn hơn 0 hoặc ghi "<".
- Chất đã có dòng ghi lượng thì không báo. Axit folic và folate coi là một chất.
- Mỗi chất báo một lần. Nhãn nhiều cột khẩu phần thì theo đúng cột mà app lấy lượng; nhiều nhóm người thì theo % của người lớn.
- Dòng ghi 0% hay trống cả lượng lẫn %: không báo.

### Dữ liệu

- Thư viện đang đóng gói không có số % (bỏ 15/12/2026 vì app không đọc), nên không phân biệt được "Calcium 8%" với "Calcium 0%". `tools/build_dsld.py` thêm một bảng nhỏ `fact_percents(fact_id, percent)`, **chỉ chứa dòng trống lượng mà có % lớn hơn 0** (khoảng 6.200 dòng), giữ cả dấu "<". Không thêm lại cột % cho mọi dòng.
- Tăng `LIBRARY_VERSION`. Các bảng đang có không đổi nội dung.
- Không đổi lược đồ CSDL của người dùng.

### Mã

- `DsldFact` thêm `percent` (rỗng khi không có). Bản đọc SQLite và bản giả đọc thêm bảng mới.
- `DsldIngredientMapper.mapProduct` trả thêm danh sách chất nhãn không ghi lượng (mã chất, chữ in trên nhãn). `ConfirmIngredientsViewModel` giữ danh sách này, như `unrecognized`.

### Lỗi và biên

- 29 sản phẩm không còn dòng thành phần nào, chỉ có mục mới: vẫn phải thêm ít nhất một dòng mới lưu được, như hiện nay.
- Người dùng bấm "Thêm" rồi hủy: dòng ở lại mục.

## Tiêu chí đạt

- [x] DSLD 2226: mục có Canxi "8%", Sắt "4%"; không có vitamin A, vitamin C (nhãn ghi 0%).
- [x] DSLD 13128 (DSLD ghi `%` ở cột đơn vị): Canxi "35%", Phốt pho "20%", Sắt "6%", Magie "15%" nằm ở mục mới, không ở danh sách thành phần; vitamin A, C (không có số) không hiện.
- [x] DSLD 7434: Natri "<40 mg" ở mục mới; xác nhận vitamin C 500 mg là lưu được.
- [x] Chất đã có dòng ghi lượng thì không có trong mục.
- [x] "Thêm" mở bảng đã chọn sẵn chất, ô lượng trống; xác nhận thì chuyển sang danh sách, hủy thì ở lại.
- [x] Đường bổ sung "<1 g" không cộng vào tổng đường bổ sung.
- [x] Chạy lại cả thư viện: thành phần **có lượng** của mọi sản phẩm giống hệt trước khi sửa; số sản phẩm có mục mới khớp bảng Hiện trạng.
- [x] Dựng lại thư viện: các bảng cũ giống hệt; tệp nén tăng không quá 0,2 MB.
- [x] Màn không tràn ở cỡ chữ 200%; trình đọc màn hình đọc được tên chất, chữ trên nhãn và nút "Thêm".

## Kết quả khi làm (29/12/2026)

- Mục mới có ở 2.032 sản phẩm, 5.971 chất: 4.887 chất chỉ ghi %, 1.084 chất ghi "<". Nhiều hơn 2.012 ở bảng Hiện trạng vì có thêm chất xơ, đường bổ sung chỉ ghi %.
- Mọi dòng có lượng của 94.612 sản phẩm giống hệt trước khi sửa. Dòng thiếu lượng bắt người dùng sửa: từ 1.270 còn 6.
- Sản phẩm không còn dòng thành phần nào: 29, không phải 18, vì gồm cả sản phẩm chỉ có dòng "<".
- Thêm so với đề xuất: "Vitamin B6" mà nhãn không ghi gì trước đây thành dòng thiếu lượng (vì tên có số), nay bỏ như các chất khác.
- Thư viện `2026.01.16-7`: bảng `fact_percents` có 6.162 dòng, tệp nén tăng 0,03 MB.

## Ngoài phạm vi

- **Vi chất nằm trong hỗn hợp mà nhãn không ghi cả lượng lẫn %** (khoảng 2.280 dòng ở 1.130 sản phẩm, vd. "Choline Bitartrate" trong một hỗn hợp). Nhãn không cho biết có bao nhiêu, và app cũng chưa báo các thành phần khác của hỗn hợp.
- **Ước lượng từ %** (xem Ràng buộc).
- **Nhãn chụp ảnh:** giữ như cũ. Ở đó lượng trống thường do đọc ảnh sót, nên vẫn phải kiểm.
- **Sản phẩm đã lưu:** không tự đổi. Sau khi lưu, màn chi tiết sản phẩm cũng không nhắc lại các chất này, vì muốn vậy phải thêm bảng vào CSDL.

## Đã quyết

1. Nhóm C ("<1 g") gộp vào mục mới (29/12/2026). Nhãn cũng không ghi lượng chính xác, và việc này bỏ được bước bắt sửa ở 1.047 sản phẩm.
