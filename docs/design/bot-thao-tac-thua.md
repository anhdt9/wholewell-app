# Thiết kế UX: Bớt lớp màn và thao tác thừa

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/bot-thao-tac-thua.md](../specs/bot-thao-tac-thua.md)
Rà soát gốc: [audit-thao-tac-thua-2026-12-19.md](../audit-thao-tac-thua-2026-12-19.md)

Thay mục C7 của [ui-dong-bo](ui-dong-bo.md) bằng hai cách tìm: tìm tại chỗ và màn tìm riêng (K7), theo đặc tả. Các phần khác của Ghi món giữ như [food-entry-shortcuts](food-entry-shortcuts.md) và [voice-input](voice-input.md).

## Luồng người dùng

### A. Ghi món

```mermaid
flowchart TD
  G[Ghi → Món ăn] --> E[Ghi món, ô trống: Vừa ghi, Gần đây, Món đã lưu]
  E -->|chạm ô| K[Bàn phím mở, danh sách không đổi]
  K -->|gõ chữ| R[Kết quả thay danh sách, cùng màn]
  E -->|micro| R
  R -->|chạm món thư viện| P[Chọn khẩu phần]
  P -->|Lưu| E2[Ô trống, món vào Vừa ghi, phản hồi sau khi ghi]
  P -->|đóng không lưu| R
  R -->|quay lại| E
  E -->|quay lại| X[Rời Ghi món]
```

Trước: Ghi món → chạm ô → màn tìm → chọn → Lưu → về Ghi món. Sau: không còn màn tìm ở giữa; hàng chọn bữa luôn thấy.

### B. Thêm buổi tập và Chọn hoạt động cho lịch tập

```mermaid
flowchart TD
  W[Thêm buổi tập] -->|gõ chữ ở ô tìm| F[Phần dưới thay bằng kết quả]
  F -->|chạm hoạt động| S[Chọn hoạt động, xóa chữ, danh sách trở lại]
  F -->|Thêm “chữ”| N[Thêm hoạt động, tên điền sẵn]
  F -->|quay lại| W
  S -->|Lưu| D[Đóng màn như hiện nay]
```

### C. Món nhà nấu

```mermaid
flowchart TD
  H[Món nhà nấu] -->|Thêm nguyên liệu| P[Tìm nguyên liệu]
  P -->|chạm kết quả| Q[Bảng nhập gam]
  Q -->|Thêm| P2[Ở lại Tìm nguyên liệu: chữ xóa, dòng Đã thêm n]
  P2 -->|chạm kết quả khác| Q
  P2 -->|Xong / ← / quay lại| H2[Món nhà nấu có đủ nguyên liệu]
  Q -->|Thêm nguyên liệu thứ 40| H2
```

### D. Bỏ lưu món

```mermaid
flowchart LR
  M[⋮ của món đã lưu] -->|Bỏ lưu| U[Món rời danh sách + thông báo có Hoàn tác]
  U -->|Hoàn tác| B[Món về đúng chỗ cũ]
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Ghi món (`/add-food`) | Ô tìm tại chỗ thay thanh mở màn tìm; bỏ màn tìm toàn màn | Bảng Ghi, Hôm nay | Chọn khẩu phần, Nhập theo nhãn, Món nhà nấu, Tạo món, quay lại |
| Thêm buổi tập | Ô tìm lọc tại chỗ thay thanh mở màn tìm | Bảng Ghi, Hôm nay, Lịch | Thêm hoạt động, đóng |
| Chọn hoạt động (lịch tập) | Như Thêm buổi tập, chế độ chỉ chọn | Lập lịch tập | Về màn lập lịch với hoạt động đã chọn |
| Tìm nguyên liệu | Ở lại sau mỗi lần Thêm; nút "Xong"; dòng "Đã thêm" | Món nhà nấu | Món nhà nấu |
| Ghi món, ⋮ của món đã lưu | Bỏ hộp thoại xác nhận, thêm Hoàn tác | Ghi món | Ghi món |

Màn tìm riêng giữ nguyên: Thêm sản phẩm (thư viện bổ sung), chọn vi chất ở Nhập theo nhãn và Ghi một lần.

## Wireframe

### Thành phần `InlineSearchField`

```
 ô trống                               có chữ
╭──────────────────────────────╮     ╭──────────────────────────────╮
│ 🔍  Tìm món              🎤  │     │ 🔍  ca kho             ✕  🎤 │
╰──────────────────────────────╯     ╰──────────────────────────────╯
```

- Cao 44 dp, bo tròn và màu nền như thanh tìm hiện nay, để người dùng nhận ra đó vẫn là ô tìm.
- Kính lúp chỉ để trang trí; chạm bất cứ đâu trong ô thì bật bàn phím.
- ✕ "Xóa tìm kiếm" chỉ hiện khi có chữ. Chạm ✕ thì xóa chữ, bàn phím giữ nguyên.
- Nút ở mép phải nằm trong ô, như [PR #317](https://github.com/anhdt9/wholewell-app/pull/317). Ghi món đặt micro ở đây; Thêm buổi tập và Tìm nguyên liệu để trống.
- Vùng chạm của ✕ và micro là 48 dp, phần thừa ra ngoài ô không làm ô cao thêm.

### Ghi món, ô trống (lúc mở màn)

```
┌──────────────────────────────┐
│ ←  Ghi món                   │
│ [Sáng] [Trưa✓] [Tối] [Phụ]   │  ← đứng yên
│ ╭──────────────────────────╮ │
│ │ 🔍 Tìm món           🎤  │ │  ← đứng yên
│ ╰──────────────────────────╯ │
├──────────────────────────────┤
│ Vừa ghi                      │  ↕ cuộn
│  Cơm trắng · 1 bát           │
│ Ghi lại bữa trưa hôm qua  ›  │
│ Nhập theo nhãn            ›  │
│ Tạo món nhà nấu           ›  │
│ Gần đây                      │
│  Phở bò                ⋮     │
│  Trứng luộc            ⋮     │
│ Món bạn đã lưu               │
│  Sữa chua nhà làm      ⋮     │
└──────────────────────────────┘
```

- Mở màn: chưa bật bàn phím (đã chốt) để thấy "Gần đây" và ghi bằng một chạm.
- Chạm ô: bàn phím mở, danh sách không đổi, không chuyển màn.
- Kéo danh sách: bàn phím đóng, chữ giữ nguyên.

### Ghi món, đang gõ: có kết quả

```
┌──────────────────────────────┐
│ ←  Ghi món                   │
│ [Sáng] [Trưa✓] [Tối] [Phụ]   │
│ ╭──────────────────────────╮ │
│ │ 🔍 ca kho          ✕  🎤 │ │
│ ╰──────────────────────────╯ │
├──────────────────────────────┤
│ Món nhà nấu                  │
│  Cá kho tộ (nhà)       ⋮     │
│  Cá kho tiêu                 │
│  Cá kho làng Vũ Đại          │
│  …                           │
│ Nhập theo nhãn            ›  │  ← điền sẵn "ca kho"
│ Tạo món nhà nấu           ›  │
├──────────────────────────────┤
│  q w e r t y u i o p         │
│   (bàn phím)                 │
└──────────────────────────────┘
```

- Thứ tự kết quả như màn tìm hiện nay: Món nhà nấu, món đã lưu, kết quả thư viện, rồi hai lối tạo món ở cuối. "Gần đây" và "Vừa ghi" không hiện trong lúc có chữ.
- Gõ chữ đầu tiên hoặc xóa hết chữ thì danh sách về đầu.
- Chạm món: mở Chọn khẩu phần như hiện nay. Lưu xong thì về Ghi món với ô trống, bàn phím đóng, món nằm trong "Vừa ghi", phản hồi sau khi ghi như hiện nay.

### Ghi món, không thấy món

```
├──────────────────────────────┤
│ Không thấy “xyzq”. Thử tên   │
│ khác hoặc nhập theo nhãn.    │
│ Nhập theo nhãn            ›  │
│ Tạo món nhà nấu           ›  │
└──────────────────────────────┘
```

### Ghi món, lỗi tìm

```
├──────────────────────────────┤
│ ⚠ Chưa đọc được một phần kết │
│   quả. Thử lại để tìm đủ.    │
│                   [Thử lại]  │
│  Cá kho tộ (nhà)             │
│  …                           │
└──────────────────────────────┘
```

- Thư viện món hỏng: thay danh sách bằng dòng "Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng." như hiện nay; món đã lưu và món nhà nấu vẫn tìm được.

### Ghi món, quay lại

| Trạng thái | ← trên thanh hoặc cử chỉ quay lại |
|---|---|
| Bàn phím mở | Cử chỉ của Android đóng bàn phím trước; ← trên thanh đi tiếp như hai dòng dưới |
| Ô có chữ | Xóa chữ, đóng bàn phím, danh sách cũ trở lại, ở lại Ghi món |
| Ô trống | Rời Ghi món như hiện nay |

### Ghi món, giọng nói

```
│ ╭──────────────────────────╮ │
│ │ 🔍 Đang nghe…        🎤● │ │  ← như voice-input
│ ╰──────────────────────────╯ │
        ↓ nghe xong
│ ╭──────────────────────────╮ │
│ │ 🔍 bún chả         ✕  🎤 │ │
│ ╰──────────────────────────╯ │
│ Bún chả Hà Nội               │
│ …                            │
```

- Chữ nghe được điền vào ô và tìm ngay tại chỗ, không bật bàn phím. Lỗi và quyền micro như [voice-input](voice-input.md).

### Thêm buổi tập, đang lọc

```
 trước khi gõ                          đang gõ "boi"
┌──────────────────────────────┐     ┌──────────────────────────────┐
│ ✕  Thêm buổi tập      [Lưu]  │     │ ✕  Thêm buổi tập      [Lưu]  │
│ Đi bộ: khoảng 120 kcal       │     │ Đi bộ: khoảng 120 kcal       │
│ [ 30 ] phút                  │     │ [ 30 ] phút                  │
│ ╭──────────────────────────╮ │     │ ╭──────────────────────────╮ │
│ │ 🔍 Tìm hoạt động         │ │     │ │ 🔍 boi              ✕    │ │
│ ╰──────────────────────────╯ │     │ ╰──────────────────────────╯ │
├──────────────────────────────┤     ├──────────────────────────────┤
│ Giờ            07:30      ›  │     │  Bơi, sải, vừa sức           │
│ Gần đây                      │     │  Bơi, ếch                    │
│  Đi bộ ✓                     │     │  Bơi, thong thả              │
│  Chạy bộ                     │     │  …                           │
│ Hoạt động của bạn            │     │ Thêm “boi”                ›  │
│  Cầu lông đôi                │     │                              │
│ Hoạt động khác               │     │ (bàn phím)                   │
│  …                           │     │                              │
└──────────────────────────────┘     └──────────────────────────────┘
```

- Dòng tóm tắt, ô phút và ô tìm đứng yên như phần ghim hiện nay. Lúc có chữ, phần dưới chỉ còn kết quả; ô Giờ và buổi theo lịch tạm ẩn.
- Chạm một kết quả: dòng tóm tắt đổi sang hoạt động đó, chữ bị xóa, bàn phím đóng, danh sách trở lại và cuộn về đầu để thấy ô Giờ.
- Cử chỉ quay lại khi có chữ: xóa chữ trước. ✕ trên thanh đóng màn; biểu mẫu đã sửa thì vẫn hỏi "Bỏ thay đổi?". Chữ trong ô tìm không tính là sửa.
- Chọn hoạt động cho lịch tập: cùng bố cục, không có dòng tóm tắt, ô phút, ô Giờ; chạm một kết quả là chọn và về màn lập lịch như hiện nay.

### Tìm nguyên liệu, sau khi đã thêm

```
┌──────────────────────────────┐
│ ←  Thêm nguyên liệu   [Xong] │
│ ╭──────────────────────────╮ │
│ │ 🔍 Tìm nguyên liệu       │ │
│ ╰──────────────────────────╯ │
├──────────────────────────────┤
│ ✓ Đã thêm 2: Thịt ba chỉ,    │
│   Trứng gà                   │
│  Nước mắm                    │
│  Đường trắng                 │
│  …                           │
├──────────────────────────────┤
│   (bàn phím)                 │
└──────────────────────────────┘
```

- Lần đầu vào màn: như hiện nay, không có dòng "Đã thêm", không có "Xong".
- Chạm kết quả: mở bảng nhập gam như hiện nay. "Thêm" trong bảng: thêm nguyên liệu vào món, đóng bảng, ở lại màn này; chữ bị xóa, bàn phím mở để gõ tiếp, dòng "Đã thêm" cập nhật, "Xong" hiện.
- Dòng "Đã thêm" liệt kê tên theo thứ tự thêm; dài quá thì cắt ở cuối dòng thứ hai bằng "…". Trình đọc màn hình đọc đủ tên. Dòng này không chạm được.
- "Xong", ← hay cử chỉ quay lại: về Món nhà nấu, giữ mọi nguyên liệu đã thêm, không hỏi lại (đã chốt).
- Thêm xong nguyên liệu thứ 40: tự về Món nhà nấu và báo "Tối đa 40 nguyên liệu.".

### Bỏ lưu món

```
 ⋮ → Bỏ lưu món này             ngay sau đó
┌──────────────────────────────┐     ┌──────────────────────────────┐
│ Món bạn đã lưu               │     │ Món bạn đã lưu               │
│  Sữa chua nhà làm      ⋮     │     │  Bánh flan             ⋮     │
│  Bánh flan             ⋮     │     │                              │
│                              │     │╭────────────────────────────╮│
│                              │     ││Đã bỏ lưu “Sữa chua nhà làm”.││
│                              │     ││                  Hoàn tác  ││
│                              │     │╰────────────────────────────╯│
└──────────────────────────────┘     └──────────────────────────────┘
```

- Không còn hộp thoại "Bỏ lưu “{tên}” khỏi danh sách?".
- Thông báo nhỏ như các chỗ đã có Hoàn tác (K6). Hoàn tác đưa món về đúng chỗ cũ trong danh sách.
- Làm ở cả danh sách ô trống và kết quả tìm của Ghi món, cho cả món tự nhập và món nhà nấu.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi món, ô trống | Chưa có món nào: các lối tạo món như hiện nay | Danh sách đang đọc: như hiện nay | Đọc danh sách lỗi: như hiện nay | Phản hồi và cảnh báo sau khi ghi như hiện nay |
| Ghi món, có chữ | "Không thấy “{chữ}”…" kèm hai lối tạo món | Kết quả cũ giữ đến khi kết quả mới tới; không có vòng xoay | Dải "Chưa đọc được một phần kết quả…" kèm "Thử lại"; thư viện hỏng như hiện nay | Không có |
| Thêm buổi tập, có chữ | Chỉ còn dòng "Thêm “{chữ}”" | Lọc ngay trên máy, không có trạng thái chờ | Như hiện nay | Không có |
| Tìm nguyên liệu | "Không thấy nguyên liệu nào khớp." như hiện nay; dòng "Đã thêm" vẫn ở trên | Như hiện nay | Đọc nguyên liệu lỗi: "Chưa đọc được món này. Thử lại" như hiện nay (thêm vào món chỉ ở bộ nhớ, lưu khi bấm Lưu ở Món nhà nấu) | Đủ 40: tự về, báo "Tối đa 40 nguyên liệu." |
| Bỏ lưu món | Bỏ món cuối cùng: nhóm "Món bạn đã lưu" ẩn như khi không có món | Món rời danh sách ngay | Bỏ lưu lỗi: "Chưa lưu được. Thử lại"; Hoàn tác lỗi: "Chưa hoàn tác được." như mọi nút Hoàn tác; danh sách theo CSDL | Không có |

### Chữ 200% và màn hẹp

- Ghi món, màn 320 dp, chữ 200%, bàn phím mở: thanh trên, hàng chọn bữa, ô tìm chiếm khoảng nửa phần còn lại; vẫn thấy ít nhất một dòng kết quả. Nếu không đủ chỗ, hàng chọn bữa và ô tìm cuộn cùng danh sách (cách Thêm buổi tập đang làm) để danh sách không bị che hết.
- Hàng chọn bữa xuống dòng như hiện nay khi chữ lớn.
- Dòng "Đã thêm" cắt ở dòng thứ hai bất kể cỡ chữ.

### Sáng và tối

Không thêm màu: ô tìm dùng màu thanh tìm hiện nay, dòng "Đã thêm" dùng màu chữ phụ và biểu tượng xác nhận có sẵn trong `AppIcons`.

## Nội dung chữ

| Vị trí | Chữ hiển thị | Ghi chú |
|---|---|---|
| Ô tìm Ghi món, gợi ý | Tìm món | Có sẵn `addFoodSearchHint` |
| Ô tìm Thêm buổi tập, Chọn hoạt động | Tìm hoạt động | Có sẵn `workoutSearch` |
| ✕ trong ô tìm | Xóa tìm kiếm | Có sẵn `searchClearTooltip` |
| Không thấy món | Không thấy “{chữ}”. Thử tên khác hoặc nhập theo nhãn. | Có sẵn |
| Lỗi tìm | Chưa đọc được một phần kết quả. Thử lại để tìm đủ. | Có sẵn |
| Không khớp hoạt động | Thêm “{chữ}” | Có sẵn `workoutAddNamed` |
| Tìm nguyên liệu, nút trên thanh | Xong | Có sẵn `addFoodDone` |
| Tìm nguyên liệu, dòng đã thêm | Đã thêm {n}: {tên 1}, {tên 2}, … | Mới |
| Đủ 40 nguyên liệu | Tối đa 40 nguyên liệu. | Có sẵn |
| Thông báo bỏ lưu | Đã bỏ lưu “{tên}”. | Mới |
| Nút trong thông báo | Hoàn tác | Có sẵn `undoAction` |
| Bỏ lưu lỗi | Chưa lưu được. Thử lại | Có sẵn `saveFailedSnack` |
| Hoàn tác lỗi | Chưa hoàn tác được. | Có sẵn `undoFailedSnack` |
| Hộp thoại bỏ lưu cũ | (bỏ) | Xóa `addFoodArchiveTitle`, `addFoodArchive` |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không thêm chữ về dinh dưỡng.
- [x] Ẩn số calo được tôn trọng: kết quả và phản hồi giữ nguyên cách ẩn hiện nay.
- [x] Tối đa 3 lần chạm cho thao tác chính: ghi một món tìm được còn chạm ô, gõ, chạm món, Lưu (bớt một lớp màn và lần quay về); thêm 6 nguyên liệu từ 18 xuống 14 lần chạm; bỏ lưu từ 3 xuống 2.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: xem mục Chữ 200%; ✕ và micro 48 dp; dùng màu có sẵn.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
