# Thiết kế UX: Món nhà nấu ghép từ nguyên liệu

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/home-recipes.md](../specs/home-recipes.md)

## Luồng người dùng

```mermaid
flowchart LR
  G[Ghi món] -- 'Tạo món nhà nấu' --> E[Tạo món nhà nấu]
  E -- 'Thêm nguyên liệu' --> S[Tìm nguyên liệu trong thư viện]
  S -- chọn, nhập gam --> E
  E -- Lưu --> G2[Ghi món, chọn sẵn món vừa tạo]
  G -- tìm 'canh' --> R[Kết quả: nhóm Món nhà nấu ở đầu]
  R -- chọn --> A[Ghi món: số phần hoặc gam, bữa, giờ]
  G -- '⋮ Sửa món' trên dòng món nhà nấu --> E2[Sửa món nhà nấu]
  G -- '⋮ Bỏ lưu món này' --> G
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Ghi món (đổi) | Món nhà nấu nằm trong "Món bạn đã lưu" (cùng món tự nhập) và đứng đầu kết quả tìm; dòng "Tạo món nhà nấu"; menu ⋮ của dòng có "Sửa món" và "Bỏ lưu món này" | Ghi → Món ăn | Tạo / Sửa món nhà nấu, Ghi món của món đã chọn |
| Tạo / Sửa món nhà nấu (mới) | Tên, nguyên liệu và gam, số phần, xem trước một phần | Ghi món | Tìm nguyên liệu |
| Tìm nguyên liệu (mới, dựa trên ô tìm của Ghi món) | Chọn thực phẩm trong thư viện, nhập gam | Tạo món | Tạo món |

## Wireframe

### Tạo món nhà nấu

```
┌───────────────────────────────────────┐
│ ✕  Tạo món nhà nấu              [Lưu] │  ← FullScreenDialogScaffold
├───────────────────────────────────────┤
│ Tên món                               │
│ [ Canh chua nhà mình              ]   │
│                                       │
│ Nguyên liệu (5)                       │  ← SectionHeader
│ │ Cá lóc, sống           300 g    ⋮ │  ← ListRow; chạm sửa gam; ⋮: Xóa
│ │ Cà chua, sống          150 g    ⋮ │
│ │ Dứa, sống              100 g    ⋮ │
│ │ Giá đỗ, sống           100 g    ⋮ │
│ │ Dầu đậu nành            10 g    ⋮ │
│ │ + Thêm nguyên liệu                │
│ Tổng 660 g nguyên liệu sống           │  ← chữ phụ
│                                       │
│ Chia mấy phần                         │
│ [ − ]   4   [ + ]                     │  ← ô số, bước 1, cho số lẻ 0,5 khi nhập tay
│                                       │
│ Một phần (165 g) · ước tính           │  ← SectionHeader + EstimateChip
│ │ Năng lượng            118 kcal      │  ← ẩn khi tắt "Hiện số calo"
│ │ Đạm                   15 g          │
│ │ Béo                   4 g           │
│ │ Bột đường             6 g           │
│ Số tính từ nguyên liệu sống trong thư │
│ viện, chưa tính thay đổi khi nấu.     │  ← SectionNote
└───────────────────────────────────────┘
```

- **Lưu** bật khi có tên, ít nhất 1 nguyên liệu và số phần > 0. Không làm mờ các ô khác trong lúc lưu.
- **Thứ tự nguyên liệu** theo thứ tự thêm; đổi chỗ bằng mục **Chuyển lên**, **Chuyển xuống** trong menu ⋮ của dòng (dòng đầu không có Chuyển lên, dòng cuối không có Chuyển xuống). Chọn menu thay cho nhấn giữ kéo: dùng được với trình đọc màn hình, không cần thành phần kéo thả mới (18/12/2026).
- **Xem trước** cập nhật ngay khi đổi gam hoặc số phần.
- **Đóng khi có thay đổi chưa lưu:** hỏi bỏ thay đổi (`UnsavedChangesScope` có sẵn).

### Tạo món có nguyên liệu thiếu số (thêm 25/12/2026, D10)

```
│ Nguyên liệu (2)                       │
│ │ Cơm trắng              100 g    ⋮ │
│ │ Dầu đậu phộng           10 g    ⋮ │
│ │ Chưa có số năng lượng, đạm, carb  │  ← dòng phụ, chỉ khi nguồn thiếu số
│ …                                     │
│ Một phần (110 g) · ước tính           │
│ │ Năng lượng    ít nhất 129 kcal      │
│ │ Đạm             ít nhất 2,67 g      │
│ │ Béo                      9,62 g     │
│ │ Carb             ít nhất 28 g       │
│ Có nguyên liệu chưa đủ số, nên số     │  ← SectionNote, trước ghi chú cách tính
│ thật có thể cao hơn.                  │
```

- "ít nhất" chỉ đứng trước số còn thiếu. Không nguyên liệu nào có số thì ghi "chưa rõ" như món nhập theo nhãn.
- **Khẩu phần, Sửa món:** "Ít nhất 129 kcal" thay cho "Khoảng 129 kcal"; Khẩu phần có thêm câu "Có nguyên liệu chưa đủ số…".
- **Nhật ký, Đã ghi hôm nay, Vừa ghi:** "ít nhất 129 kcal".
- **Gần đây, Ghi lại bữa:** số ở cuối dòng, "ít nhất" nằm riêng một hàng phía trên để không bóp tên món. Bữa có một món chưa rõ hết (kể cả món nhập theo nhãn bỏ trống năng lượng) thì tổng của bữa cũng ghi "ít nhất".
- **Ẩn số calo:** không nhắc năng lượng ở bất kỳ chỗ nào; chỉ thiếu năng lượng thì không có dòng phụ, không có câu giải thích.
- **Chữ từ 130%:** số xuống dưới tên (màn Tạo món, Gần đây, Ghi lại bữa), như dòng Nhật ký.
- Không dùng màu cảnh báo: đây là thiếu số liệu của nguồn, không phải lỗi của người dùng.

### Thêm nguyên liệu

```
┌───────────────────────────────────────┐
│ ‹  [ Tìm nguyên liệu             ]    │  ← SearchViewBar, tìm không dấu như Ghi món
├───────────────────────────────────────┤
│ │ Cá lóc, sống                      › │
│ │ Cá lóc, nấu chín                  › │
│ │ …                                  │
└───────────────────────────────────────┘
          ↓ chọn
┌───────────────────────────────────────┐
│ Cá lóc, sống                          │  ← bảng dưới (sheet)
│ Lượng  [ 300 ] g                      │
│ Hoặc theo khẩu phần: [1 khúc (120 g)▾]│  ← khẩu phần của thư viện, đổi ra gam
│               [ Thêm ]                │
└───────────────────────────────────────┘
```

- Kết quả chỉ gồm thực phẩm của thư viện (USDA và công thức mẫu); không gồm món nhập theo nhãn và món nhà nấu khác.
- Công thức mẫu (`recipe:`) dùng làm nguyên liệu được; món nhà nấu khi đó vẫn là ước tính.

### Ghi món: kết quả tìm và ghi món nhà nấu

```
│ [ canh                            ]   │
│ Món nhà nấu                           │  ← nhóm đầu, chỉ khi khớp
│ │ Canh chua nhà mình                │
│ │ 4 phần · ước tính             ⋮ › │  ← ⋮: Sửa món · Bỏ lưu món này
│ Thư viện                              │
│ │ Canh chua cá · ước tính           › │
│ │ …                                  │
│ │ + Tạo món nhà nấu                   │  ← cuối danh sách, cũng có khi chưa gõ
```

```
│ Canh chua nhà mình · ước tính         │
│ Lượng  [ 1 ]  [phần ▾]                │  ← đơn vị: phần · g
│ 1 phần = 165 g nguyên liệu sống       │  ← chữ phụ
│ Bữa [Trưa ▾]  Giờ [12:15]             │
│ [thẻ báo trước vượt giới hạn nếu có]  │
│ [            Lưu            ]         │
```

- Giống màn ghi món thư viện hiện nay, chỉ khác đơn vị "phần".
- **Chưa gõ tìm:** món nhà nấu hiện trong mục "Món bạn đã lưu" có sẵn, trước món tự nhập, cùng kiểu dòng như trên.
- **Bỏ lưu món này:** hỏi "Bỏ lưu “{tên}” khỏi danh sách?" (chuỗi có sẵn của món tự nhập); món ẩn khỏi tìm kiếm và danh sách, lần ghi cũ giữ nguyên. Giống cách món tự nhập đang làm.
- "Ghi lại bữa" và "ghi nhiều món một bữa" dùng được món nhà nấu như món thường.

### Món nhà nấu có nguyên liệu không còn trong thư viện

```
│ Canh chua nhà mình · ước tính         │
│ ┌───────────────────────────────────┐ │
│ │ ⚠ Có nguyên liệu không còn trong  │ │  ← NoticeCard tone cảnh báo
│ │ thư viện: Giá đỗ, sống.           │ │
│ │ Sửa món để ghi tiếp.     [Sửa món]│ │
│ └───────────────────────────────────┘ │
│ [ Lưu ] (tắt)                          │
```

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tạo món | Chưa có nguyên liệu: dòng "+ Thêm nguyên liệu" và chữ "Thêm ít nhất một nguyên liệu."; phần "Một phần" ẩn | Lưu: nút Lưu có `ButtonSpinner`, các ô khác giữ nguyên | "Chưa lưu được. Thử lại." (thanh báo); hết dung lượng: chuỗi có sẵn | Nguyên liệu không còn trong thư viện (khi sửa) |
| Thêm nguyên liệu | Không tìm thấy: "Không thấy nguyên liệu nào khớp." | Tìm: như ô tìm của Ghi món | Thư viện không mở được: chuỗi lỗi có sẵn của Ghi món | — |
| Ghi món nhà nấu | — | Như Ghi món | Như Ghi món | Thẻ báo trước vượt giới hạn; thẻ nguyên liệu không còn |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Lối tạo | Tạo món nhà nấu |
| Tiêu đề màn | Tạo món nhà nấu · Sửa món nhà nấu |
| Ô tên | Tên món |
| Lỗi tên trống | Nhập tên món. |
| Tiêu đề nguyên liệu | Nguyên liệu ({n}) |
| Dòng nguyên liệu | {tên}   {gam} g |
| Thêm | + Thêm nguyên liệu |
| Chưa có nguyên liệu | Thêm ít nhất một nguyên liệu. |
| Tổng gam | Tổng {g} g nguyên liệu sống |
| Số phần | Chia mấy phần |
| Lỗi số phần | Số phần từ 0,5 đến 50. |
| Lỗi gam | Lượng từ 1 đến 10.000 g. |
| Lỗi quá nhiều nguyên liệu | Tối đa 40 nguyên liệu. |
| Xem trước | Một phần ({g} g) · ước tính |
| Ghi chú cách tính | Số tính từ nguyên liệu sống trong thư viện, chưa tính thay đổi khi nấu. |
| Dòng phụ của nguyên liệu thiếu số | Chưa có số {năng lượng, đạm, béo, carb} |
| Số mới chỉ là phần đã biết | ít nhất {129 kcal} · đầu câu: Ít nhất {129} kcal |
| Giải thích "ít nhất" | Có nguyên liệu chưa đủ số, nên số thật có thể cao hơn. |
| Ô tìm nguyên liệu | Tìm nguyên liệu |
| Không thấy | Không thấy nguyên liệu nào khớp. |
| Bảng thêm | Lượng · Hoặc theo khẩu phần · Thêm |
| Ghi món, nhóm | Món nhà nấu · Thư viện |
| Ghi món, đơn vị | phần · g |
| Ghi món, chữ phụ | 1 phần = {g} g nguyên liệu sống |
| Nguyên liệu không còn | Có nguyên liệu không còn trong thư viện: {tên}. Sửa món để ghi tiếp. · Sửa món |
| Dòng món nhà nấu | {tên} · {n} phần · ước tính |
| Menu dòng | Sửa món · Bỏ lưu món này (chuỗi có sẵn) |
| Hỏi bỏ lưu | Bỏ lưu “{tên}” khỏi danh sách? (chuỗi có sẵn) |
| Hỏi bỏ thay đổi | Dùng chuỗi có sẵn của `UnsavedChangesScope` |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: luôn ghi "ước tính"; nói rõ chưa tính thay đổi khi nấu; không gợi ý món.
- [x] Ẩn số calo được tôn trọng: dòng năng lượng trong xem trước ẩn khi tắt "Hiện số calo".
- [x] Tối đa 3 lần chạm cho thao tác chính: ghi món nhà nấu đã lưu là Ghi → Món ăn → chọn món → Lưu, như món thư viện (món hay dùng có ở "Gần đây" nên bớt bước tìm).
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: nút − + 32 dp; dòng nguyên liệu xuống dòng tên khi dài, gam luôn ở cuối dòng.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
