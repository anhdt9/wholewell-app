# Thiết kế UX: Sản phẩm đã lưu trữ

Trạng thái: Đã duyệt (11/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/archived-products.md](../specs/archived-products.md)

Ảnh mẫu dựng bằng chính thành phần giao diện của app:

![Bổ sung, danh sách đã lưu trữ, chi tiết, hộp thoại](archived-products/man-hinh.png)

![Lưu trữ hết, nền tối, máy hẹp 320 dp, chữ 200%](archived-products/kiem-co-chu.png)

## Khác đặc tả bản đầu (chủ dự án duyệt 11/12/2026, đã ghi vào đặc tả)

1. **Dòng phụ trong danh sách là "Uống lần cuối 28/11"**, không phải "Kho đã hết". Sản phẩm lưu trữ hầu như đều đã hết kho nên dòng nào cũng sẽ ghi giống nhau. Còn kho thì ghi thêm "còn 12 viên".
2. **Chi tiết có dòng "Đã uống 88 lần · Từ 01/09 đến 28/11".** Đặc tả có mục tiêu xem lại lịch sử đã uống nhưng chưa nói hiện ở đâu.
3. **Quét mã vạch của sản phẩm đã lưu trữ thì mở chính sản phẩm đó**, có nút "Dùng lại". Hiện nay app coi là sản phẩm mới: phải nhập lại từ đầu và thành hai sản phẩm trùng.
4. **"Dùng lại" là nút ghim đáy**, thay chỗ "Ghi lần uống", không nằm trong nhóm Quản lý. Đây là việc chính ở màn này.

## Luồng người dùng

```mermaid
flowchart LR
  BS[Tab Bổ sung] -->|dòng Đã lưu trữ| DS[Sản phẩm đã lưu trữ]
  DS -->|chạm sản phẩm| CT[Chi tiết, đã lưu trữ]
  Q[Quét mã vạch trùng] --> CT
  CT -->|Dùng lại| CT2[Chi tiết như thường]
  CT2 -->|Đặt lịch, thêm hộp| CT2
  CT3[Chi tiết như thường] -->|Lưu trữ sản phẩm| H[Hỏi trước] -->|Lưu trữ| BS
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Bổ sung (đã có) | Thêm dòng "Đã lưu trữ (n)" ở cuối danh sách sản phẩm | Thanh dưới | Sản phẩm đã lưu trữ |
| Sản phẩm đã lưu trữ (mới) | Liệt kê, xếp theo tên | Dòng "Đã lưu trữ (n)" | Chi tiết sản phẩm |
| Chi tiết sản phẩm (đã có) | Với sản phẩm đã lưu trữ: xem lại, dùng lại | Danh sách trên; quét mã vạch | Kho, sửa thông tin, sửa thành phần |
| Hỏi trước khi lưu trữ (đã có) | Đổi câu cuối | Chi tiết sản phẩm | Tab Bổ sung |

## Wireframe

### Tab Bổ sung

```
│  Kho                                   │
│ ┌────────────────────────────────────┐ │
│ │ Magie glycinate 200 mg           › │ │
│ │ Còn 64 viên · đến 12/02            │ │
│ └────────────────────────────────────┘ │
│ ┌────────────────────────────────────┐ │
│ │ [▣] Đã lưu trữ (3)               › │ │
│ └────────────────────────────────────┘ │
```

- Dòng chỉ có khi có ít nhất một sản phẩm đã lưu trữ. Nằm sau sản phẩm cuối, cách 12.
- Lưu trữ hết sản phẩm: màn trống ghi "Không có sản phẩm nào đang dùng.", nút "Thêm sản phẩm", dưới là nút chữ "Xem 3 sản phẩm đã lưu trữ". Chưa từng có sản phẩm nào thì màn trống như hiện nay.

### Sản phẩm đã lưu trữ

```
┌────────────────────────────────────────┐
│ ←   Sản phẩm đã lưu trữ                │
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ Dầu cá Omega-3 1.000 mg          › │ │
│ │ Uống lần cuối 12/09                │ │
│ │ ────────────────────────────────── │ │
│ │ Vitamin B tổng hợp               › │ │
│ │ Chưa uống lần nào · còn 90 viên    │ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

- Chạm cả dòng để mở chi tiết. Ngày của năm khác thì ghi cả năm.
- Dùng lại hết: "Không còn sản phẩm nào đã lưu trữ."

### Chi tiết sản phẩm đã lưu trữ

```
┌────────────────────────────────────────┐
│ ←   Sản phẩm                           │
├────────────────────────────────────────┤
│ Vitamin D3 1.000 IU  (Đã lưu trữ)      │
│ 1 khẩu phần = 1 viên                   │
│ ┌ [▣] Đã uống 88 lần                 ┐ │
│ └     Từ 01/09 đến 28/11             ┘ │
│  Kho                                   │
│ ┌ [▣] Kho đã hết                   › ┐ │
│ └     2 hộp · Chạm để xem / thêm hộp ┘ │
│ ┌ [▣] Thành phần mỗi khẩu phần (1) ⌄ ┐ │
│  Quản lý                               │
│ ┌ [▣] Sửa thông tin sản phẩm       › ┐ │
│ └ [▣] Sửa thành phần               › ┘ │
│ [              Dùng lại              ] │
└────────────────────────────────────────┘
```

- Giữ bố cục của màn chi tiết thường; bỏ nhóm "Lịch", dòng "Lưu trữ sản phẩm" và nút "Ghi lần uống".
- "Dùng lại": nút có vòng quay trong lúc lưu. Xong thì màn đổi ngay thành chi tiết thường (có "Đặt lịch", "Ghi lần uống"), kèm thông báo nhỏ "Đã đưa Vitamin D3 1.000 IU về danh sách". Lịch cũ không tự chạy lại.
- Quay lại thì về danh sách đã lưu trữ (bớt sản phẩm này); vào từ quét mã thì về tab Bổ sung.

### Quét mã vạch

- Mã trùng sản phẩm đang dùng: như hiện nay.
- Mã chỉ trùng sản phẩm đã lưu trữ: mở chi tiết của sản phẩm đó, kèm thông báo nhỏ "Sản phẩm này đã lưu trữ."

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tab Bổ sung | Hai kiểu màn trống ở trên | Vòng quay như hiện nay | "Không tải được danh sách sản phẩm.", Thử lại | — |
| Sản phẩm đã lưu trữ | "Không còn sản phẩm nào đã lưu trữ." | Vòng quay sau một thoáng | "Không tải được danh sách sản phẩm.", Thử lại | — |
| Chi tiết đã lưu trữ | — | Vòng quay trên "Dùng lại" | "Chưa lưu được. Thử lại", màn giữ nguyên | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tab Bổ sung, dòng cuối | "Đã lưu trữ ({n})" |
| Tab Bổ sung, đã lưu trữ hết | "Không có sản phẩm nào đang dùng."; "Thêm sản phẩm"; "Xem {n} sản phẩm đã lưu trữ" |
| Danh sách, tiêu đề | "Sản phẩm đã lưu trữ" |
| Danh sách, dòng phụ | "Uống lần cuối {ngày}"; "Chưa uống lần nào"; thêm " · còn {số} {đơn vị}" khi còn kho |
| Chi tiết, nhãn | "Đã lưu trữ" |
| Chi tiết, lịch sử | "Đã uống {n} lần", dòng phụ "Từ {ngày} đến {ngày}" (một ngày thì "Ngày {ngày}"); chưa uống: "Chưa uống lần nào" |
| Chi tiết, nút | "Dùng lại"; xong "Đã đưa {tên} về danh sách" |
| Quét mã | "Sản phẩm này đã lưu trữ." |
| Hỏi lưu trữ | "Lưu trữ sản phẩm?"; "Ẩn sản phẩm khỏi danh sách và dừng mọi lịch uống của nó từ hôm nay. Lịch sử đã uống vẫn được giữ. Xem lại hay dùng lại ở mục Đã lưu trữ, cuối tab Bổ sung."; "Lưu trữ" |

## Thành phần

Dùng lại `GroupCard`, `ListRow`, `IconBadge`, `ObjectHeader` (nhãn `StatusTag`), `BottomActions`, `EmptyState`, `DsDialog`. Không thêm thành phần mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn; không gợi ý mua
- [x] Ẩn số calo được tôn trọng (màn không có số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính: Đã lưu trữ → sản phẩm → Dùng lại
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (ảnh thứ hai)
- [x] Không quảng cáo ở màn cảnh báo
