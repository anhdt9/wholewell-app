# Đặc tả: Thu gọn thư viện nhãn DSLD đóng gói

Trạng thái: Đã duyệt (chủ dự án duyệt 15/12/2026: hướng A + B, bỏ `dv_percent`)

Đề xuất cho mục 3 của [rà soát Flutter 08/12/2026](../audit-flutter-review-2026-12-08.md) (phần "lọc DSLD chỉ giữ phần app dùng"). Phần giải nén theo khối, bớt RAM đã làm ở mục 152 của [status](../status.md). Chủ dự án chọn 15/12/2026: viết đề xuất trước, duyệt rồi mới làm.

## Mục tiêu

Bớt dung lượng app trên máy và kích thước APK mà **không mất thông tin nào app đang hiện hay đang dùng** khi quét mã vạch, tìm theo tên hay xem chi tiết sản phẩm.

## Người dùng và tình huống

Người dùng cài app lần đầu: lần chạy đầu, app giải nén thư viện DSLD thành tệp SQLite trên máy. Máy bộ nhớ trong ít (máy tầm thấp 32–64 GB) thấy app chiếm nhiều chỗ.

## Ràng buộc

- Chỉ lấy dữ liệu từ NIH DSLD (CC0), như hiện nay; không thêm nguồn.
- Giữ nguyên: mọi sản phẩm (On Market, mã vạch hợp lệ), mọi dòng thành phần, **dạng của từng chất** (cột `form`, ưu tiên cao nhất theo chủ dự án 13/12/2026), cách dùng gợi ý, thành phần khác, tìm theo tên (FTS5).
- Không đổi giao diện, không đổi kết quả ánh xạ thành phần (`DsldIngredientMapper`).

## Nguồn

NIH DSLD Bulk CSV và Bulk JSON 2026-01-16 (đang dùng, `tools/build_dsld.py`).

## Hiện trạng (đo 15/12/2026 trên bản đang đóng gói `2026.01.16-2`)

Số trong mục này và mục Thiết kế tính bằng MiB (1.048.576 byte).

| | Kích thước |
|---|---|
| Tệp trên máy sau lần chạy đầu | 112,9 MB (94.612 sản phẩm, 819.817 dòng thành phần) |
| `dsld_library.db.gz` trong APK | 24,1 MB |

Phần lớn nhất theo cột (dữ liệu thô, chưa tính chỉ mục):

| Bảng.cột | MB | App dùng? |
|---|---|---|
| `facts.dv_group` | 21,9 | Có: chọn dòng của người lớn khi nhãn ghi nhiều nhóm. Chỉ có 5 giá trị khác nhau, lặp ở mỗi dòng |
| `products.suggested_use` | 13,5 | Có: mục "Cách dùng gợi ý" ở Chi tiết sản phẩm |
| `facts.ingredient` | 10,8 | Có |
| `products.other_ingredients` | 8,3 | Có: mục "Thành phần khác" |
| `facts.category` | 7,0 | Có: bỏ dòng `blend` không có lượng. Chỉ 18 giá trị khác nhau |
| `facts.form` | 4,8 | Có (dạng trên nhãn) |
| `products.net_contents` | 1,7 | **Không**: đọc vào model nhưng không màn nào hiện. Từ 18/12/2026 lưu gọn lại thành `net_qty` + `net_unit_id` (bảng `net_units`, khoảng 0,26 MB nén) để điền sẵn số viên của hộp đầu ([ux-thao-tac](ux-thao-tac-2026-12-18.md), mục 6) |
| `facts.dv_percent` | 0,6 | **Không**: không chỗ nào trong app đọc |

## Thiết kế kỹ thuật

**Hướng đề xuất (A + B), không mất thông tin:**

- **A. Mã hóa hai cột lặp:** `facts.dv_group` và `facts.category` thành số nguyên, trỏ tới hai bảng nhỏ `dv_groups(id, name)`, `categories(id, name)`. `SqliteDsldRepository` ghép lại khi đọc (`JOIN`), nên `DsldFact.dvGroup`, `DsldFact.category` vẫn là chữ như cũ; phần ánh xạ không đổi.
- **B. Bỏ hai cột không dùng:** `products.net_contents`, `facts.dv_percent`. Bỏ luôn trường `netContents`, `dvPercent` trong model của `dsld_library`.
- `build_dsld.py` dựng thẳng theo lược đồ mới; tăng `LIBRARY_VERSION` (app thấy phiên bản mới trong manifest thì giải nén lại, như mỗi lần cập nhật thư viện).

Đo thử trên bản sao (cùng dữ liệu, `VACUUM`, gzip mức 9):

| Phương án | Trên máy | Trong APK |
|---|---|---|
| Hiện nay | 112,9 MB | 24,1 MB |
| A | 84,8 MB | 22,5 MB |
| B | 110,0 MB | 23,2 MB |
| **A + B (đề xuất)** | **82,1 MB (−31 MB, −27%)** | **21,6 MB (−2,5 MB)** |
| Thêm C: bỏ cả cách dùng gợi ý và thành phần khác | khoảng 58 MB | khoảng 18 MB |

**Không đề xuất C:** hai mục này đang hiện ở Chi tiết sản phẩm, bỏ là mất thông tin người dùng xem được.

**Không lọc bớt dòng thành phần** (thảo mộc, enzym, lợi khuẩn…): app vẫn giữ các dòng có lượng và đơn vị dưới dạng tên tự do, người dùng thấy trong danh sách thành phần.

## Kết quả (15/12/2026, thư viện `2026.01.16-3`)

- `python tools/build_dsld.py --forms-only` chuyển thư viện đang đóng gói sang lược đồ gọn (máy dev không còn CSV gốc; đường dựng từ CSV cũng ra lược đồ này) rồi điền lại cột dạng từ JSON: 94.612 sản phẩm, 819.817 dòng, 233.860 dòng có dạng, như trước.
- So toàn bộ với bản cũ: mọi cột app đọc của mọi sản phẩm và mọi dòng (ghép lại chữ của loại, nhóm giá trị hằng ngày) giống hệt, cùng mã dòng và thứ tự; tìm theo tên cho cùng kết quả. Vì dữ liệu đầu vào của `DsldIngredientMapper` không đổi, kết quả ánh xạ không đổi.
- Kích thước: tệp trên máy 118.337.536 → 85.417.984 byte (112,9 → 81,5 MiB, −28%); tệp nén trong APK 25.322.176 → 22.662.446 byte (24,1 → 21,6 MiB).
- Từ 26/12/2026 thư viện ghi thêm cấp của hàng, khẩu phần của từng lượng ([dsld-library](dsld-library.md), mục 1, 6; bản `2026.01.16-6`): tệp trên máy 88.014.848 byte (83,9 MiB), tệp nén 23.334.278 byte (22,3 MiB).

## Tiêu chí đạt

- `build_dsld.py` dựng lại từ CSV và JSON gốc: số sản phẩm, số dòng thành phần, số dòng có dạng bằng bản hiện nay.
- Mỗi sản phẩm cho ra cùng danh sách thành phần đã ánh xạ như bản hiện nay: test so trên một mẫu mã vạch, gồm nhãn nhiều nhóm giá trị hằng ngày và nhãn có dòng `blend`.
- Test của `dsld_library` và app (`library_isolates_test`, test quét, tìm) qua với lược đồ mới.
- Ghi số đo vào PR: dung lượng trên máy, kích thước APK prod arm64.

## Ngoài phạm vi

- Nén gz thư viện món (đã xét ở mục 152: APK đã nén còn 3,8 MB, không cần).
- Tải thư viện từ máy chủ (trái nguyên tắc gói dữ liệu đi kèm bản cài).
- Đổi giao diện Chi tiết sản phẩm.

## Câu hỏi còn mở

1. Duyệt hướng A + B? (đề xuất: có)
2. `dv_percent` của DSLD hiện không dùng. AGENTS.md cho dùng Daily Value **của FDA** để bắt số đọc sai trên nhãn, không dùng `dv_percent` của DSLD. Bỏ cột này nghĩa là sau này muốn dùng thì phải dựng lại thư viện. Đồng ý bỏ? (đề xuất: bỏ)
