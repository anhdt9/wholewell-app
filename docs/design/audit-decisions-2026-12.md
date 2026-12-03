# Thiết kế UX: Nhắc sao lưu, xóa có Hoàn tác, giờ mặc định theo bữa

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/audit-decisions-2026-12.md](../specs/audit-decisions-2026-12.md)

## Luồng người dùng

```mermaid
flowchart TB
  subgraph T1[T1. Nhắc sao lưu]
    H[Hôm nay: thẻ nhắc sao lưu] -->|Sao lưu| B[Sao lưu và khôi phục]
    H -->|Để sau| H2[Ẩn thẻ 14 ngày]
    M[Tab Tôi: dòng Sao lưu] --> B
  end
  subgraph T2[T2. Xóa]
    D[Nhật ký: vuốt dòng] --> X[Mục biến mất · thông báo Đã xóa … · Hoàn tác]
    E[Màn Sửa: nút Xóa] -->|đóng màn| X
    X -->|Hoàn tác trong 3 giây| R[Mục hiện lại]
    X -->|hết 3 giây / app vào nền| DEL[Xóa thật]
  end
```

T6 không thêm màn hay bước. Chỉ đổi giờ mặc định khi ghi món.

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, thẻ nhắc sao lưu (mới) | Nhắc khi lâu chưa sao lưu | Màn chính | Sao lưu và khôi phục |
| Tab Tôi, dòng Sao lưu và khôi phục (đổi chữ) | Lần sao lưu gần nhất của cả tệp và Drive | Tab Tôi | Sao lưu và khôi phục |
| Nhật ký (đổi cách xóa) | Vuốt xóa cả bốn loại mục, có Hoàn tác | Tab Nhật ký | Như cũ |
| Sửa món, Sửa lần uống, Sửa nước, Sửa buổi tập (bỏ hộp xác nhận) | Xóa ngay, Hoàn tác ở màn trước | Nhật ký, Hôm nay, Lần uống hôm nay | Màn trước |

## Wireframe

### T1. Thẻ nhắc sao lưu ở cuối Hôm nay

```
┌────────────────────────────────┐
│  …các thẻ của Hôm nay…         │
│ ┌────────────────────────────┐ │
│ │ (☁)  Chưa sao lưu nhật ký  │ │  ← icon tròn 40 dp như thẻ Nước
│ │      Dữ liệu chỉ nằm trên  │ │
│ │      máy này. Sao lưu để   │ │
│ │      không mất khi đổi     │ │
│ │      hay mất máy.          │ │
│ │          Để sau  [Sao lưu] │ │  ← nút chữ · nút tông nhạt, cao 48 dp
│ └────────────────────────────┘ │
│  Lưu ý chung của app…          │
└────────────────────────────────┘
```

- **Đã có bản sao lưu cũ:** tiêu đề đổi thành "Đã {N} ngày chưa sao lưu".
- **"Sao lưu":** mở màn Sao lưu và khôi phục; thẻ còn đó tới khi sao lưu xong.
- **"Để sau":** thẻ biến mất ngay và ẩn 14 ngày.
- **Vị trí:** thẻ chỉ ở cuối trang, dưới các thẻ số liệu, để không đẩy cảnh báo hay số liệu xuống.
- **Chữ 200%:** hai nút xuống dòng, "Sao lưu" ở trên.

### T1. Dòng sao lưu ở tab Tôi

```
│ ☁  Sao lưu và khôi phục        › │
│    Lần gần nhất: 03/12 · Google Drive │
```

- **Nơi lưu:** "· Google Drive" hoặc "· Tệp".
- **Chưa sao lưu:** "Chưa sao lưu".
- **Khi cần nhắc** (cùng điều kiện với thẻ ở Hôm nay): dòng phụ dùng màu chữ cảnh báo. Màu không phải tín hiệu duy nhất, vì chữ đã nói rõ ngày hoặc "Chưa sao lưu".

### T2. Nhật ký: vuốt để xóa

```
┌────────────────────────────────┐
│ Bữa trưa                       │
│ ┌────────────────────────────┐ │
│ │ ◀ Xóa 🗑 │ Phở bò  12:10   │ │  ← vuốt sang trái: nền đỏ, icon thùng rác,
│ └────────────────────────────┘ │     chữ "Xóa"; thả là xóa, không hỏi
│ ...                            │
│ ┌────────────────────────────┐ │
│ │ Đã xóa Phở bò     Hoàn tác │ │  ← thông báo nhỏ, tự đóng sau 3 giây
│ └────────────────────────────┘ │
└────────────────────────────────┘
```

- **Áp dụng** cho cả bốn loại mục: món, lần uống, nước, buổi tập. Áp dụng ở cả hai cách xếp (theo bữa, theo giờ).
- **Tên trong thông báo:**
  - món: tên món;
  - lần uống: tên sản phẩm, hoặc tên lần ghi một lần;
  - nước: "{ml} ml nước";
  - buổi tập: tên hoạt động.
- **Hoàn tác:** mục hiện lại đúng chỗ cũ.
- **Xóa nhiều mục liền nhau:** mỗi lần vuốt có thông báo mới. Thông báo trước đóng, nên mục trước bị xóa thật.
- **Trình đọc màn hình:** mỗi dòng có thao tác "Xóa" trong menu thao tác. Thông báo không tự đóng khi trình đọc màn hình đang bật.

### T2. Nút Xóa ở màn Sửa

- Bấm Xóa (icon thùng rác trên thanh tiêu đề hoặc nút "Xóa" như hiện nay): không hỏi.
- Màn đóng, màn trước hiện thông báo "Đã xóa …", có Hoàn tác 3 giây.
- Bỏ các hộp thoại "Xóa … khỏi nhật ký?".

### T6. Giờ mặc định theo bữa

Không đổi màn. Giờ ghi là giờ của bữa đã chọn khi bữa đó đã qua hơn 90 phút. Món hiện ở Nhật ký và Sửa món với giờ đó, sửa được như hiện nay.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ nhắc sao lưu | Không hiện: đã sao lưu trong 14 ngày, nhật ký dưới 3 ngày, đang "Để sau", hay xem ngày cũ | Không có | Không có | Không có |
| Tab Tôi, dòng sao lưu | "Chưa sao lưu" | Không có | Không có | Chữ màu cảnh báo khi cần nhắc |
| Nhật ký, xóa | Xóa hết mục thì hiện câu trống như hiện nay | Mục đã ẩn, chờ 3 giây | "Chưa xóa được. Thử lại", mục hiện lại | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ nhắc, tiêu đề (chưa sao lưu lần nào) | Chưa sao lưu nhật ký |
| Thẻ nhắc, tiêu đề (đã có bản cũ) | Đã {N} ngày chưa sao lưu |
| Thẻ nhắc, nội dung | Dữ liệu chỉ nằm trên máy này. Sao lưu để không mất khi đổi hay mất máy. |
| Thẻ nhắc, nút | Để sau · Sao lưu |
| Tab Tôi, dòng phụ | Lần gần nhất: {ngày} · Google Drive / Lần gần nhất: {ngày} · Tệp / Chưa sao lưu |
| Nền khi vuốt | Xóa |
| Thông báo sau khi xóa | Đã xóa {tên} · Hoàn tác |
| Lỗi xóa | Chưa xóa được. Thử lại |
| Thao tác trợ năng | Xóa |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ:** thẻ nhắc nói về dữ liệu, không dọa. Không có số hay lời về liều.
- [x] **Ẩn số calo:** không liên quan.
- [x] **Số lần chạm:** xóa là 1 lần vuốt, Hoàn tác là 1 lần chạm, sao lưu từ thẻ nhắc là 1 lần chạm tới màn Sao lưu.
- [x] **Trợ năng:**
  - nút 48 dp;
  - có thao tác "Xóa" thay cho vuốt;
  - thông báo không tự đóng khi trình đọc màn hình bật;
  - màu cảnh báo không phải tín hiệu duy nhất;
  - chữ 200% không tràn.
- [x] **Quảng cáo:** không có.
