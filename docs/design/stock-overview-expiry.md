# Thiết kế UX: Màn Kho, nhắc hạn dùng, lịch sử hộp

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/stock-overview-expiry.md](../specs/stock-overview-expiry.md)

## Luồng người dùng

```mermaid
flowchart LR
  B[Tab Bổ sung] -- 'Kho' --> K[Màn Kho]
  N1[Thông báo 'Có sản phẩm sắp hết'] --> K
  N2[Thông báo 'Có hộp tới tháng hết hạn'] --> K
  K -- chạm sản phẩm --> P[Chi tiết sản phẩm]
  P -- 'Hộp đã dùng hết' --> H[Hộp đã dùng hết]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Bổ sung (đổi) | Thêm dòng "Kho" trên danh sách sản phẩm | Thanh tab | Màn Kho |
| Kho (mới) | Cả kho một lần: sắp hết, sắp hết hạn, đã hết hạn, đủ dùng | Tab Bổ sung, hai thông báo | Chi tiết sản phẩm |
| Chi tiết sản phẩm (đổi) | Thêm dòng "Hộp đã dùng hết ({n})" trong mục hộp | Danh sách sản phẩm, Kho | Hộp đã dùng hết |
| Hộp đã dùng hết (mới) | Lịch sử hộp: ngày thêm, ngày dùng hết, số ngày dùng | Chi tiết sản phẩm | Quay lại |
| Thông báo hạn dùng (mới) | Nhắc lúc 9:00 ngày 1 của tháng hết hạn | Hệ thống | Màn Kho |

## Wireframe

### Tab Bổ sung: lối vào

```
│ Bổ sung                               │
│ │ Kho · 2 sắp hết · 1 sắp hết hạn   › │  ← ListRow; phần sau dấu · chỉ khi có
│ Sản phẩm                              │
│ │ Viên tổng hợp       Còn 24 viên   › │
│ │ …                                    │
```

### Màn Kho

```
┌───────────────────────────────────────┐
│ ‹  Kho                                │
├───────────────────────────────────────┤
│ Sắp hết (2)                           │  ← SectionHeader
│ │ Magie glycinate                   › │
│ │ Còn 6 viên · đủ tới 13/12           │  ← ListRow 2 dòng
│ │ Kẽm                               › │
│ │ Còn 1 viên · không đủ cho hôm nay   │
│                                       │
│ Sắp hết hạn (1)                       │
│ │ Omega-3                           › │
│ │ 1 hộp còn 40 viên · hạn 12/2026     │
│ │ 40 viên sẽ quá hạn trước khi dùng   │  ← chỉ khi expiringUnits > 0
│ │ tới                                 │
│                                       │
│ Đã hết hạn (1)                        │
│ │ Vitamin C                         › │
│ │ 1 hộp còn 12 viên · hạn 10/2026     │
│                                       │
│ Đủ dùng (3)                           │
│ │ Canxi D3                          › │
│ │ Còn 80 viên · đủ tới 28/2/2027      │
│ │ Viên tổng hợp                     › │
│ │ Còn 55 viên · đủ tới khi hết lịch   │
│ │ B-complex                         › │
│ │ Còn 30 viên · chưa có lịch          │
└───────────────────────────────────────┘
```

- Nhóm trống thì không hiện tiêu đề nhóm.
- Một sản phẩm có thể nằm ở hai nhóm (ví dụ vừa sắp hết vừa có hộp đã hết hạn): hiện ở cả hai, mỗi chỗ ghi đúng lý do của nhóm đó.
- "Sắp hết" và "Đủ dùng" sắp theo ngày dự kiến hết (gần nhất trước). "Sắp hết hạn", "Đã hết hạn" sắp theo tháng hết hạn.
- Chữ "đủ tới", "không đủ cho hôm nay", "đủ tới khi hết lịch" dùng lại chuỗi dự báo có sẵn (`forecast_text.dart`).
- Không có nút mua, không link cửa hàng.

### Chi tiết sản phẩm: mục hộp

```
│ Kho                                   │
│ Còn 46 viên · đủ tới 2/1/2027         │
│ │ Hộp hạn 03/2027 · còn 46 viên     › │
│ │ Thêm hộp                          + │
│ │ Hộp đã dùng hết (3)               › │  ← dòng mới, chỉ khi n > 0
```

### Hộp đã dùng hết

```
┌───────────────────────────────────────┐
│ ‹  Hộp đã dùng hết                    │
├───────────────────────────────────────┤
│ Canxi D3                              │  ← ObjectHeader nhỏ
│ │ Thêm 1/10/2026 · dùng hết 28/11     │
│ │ 58 ngày · hạn 06/2027               │
│ │ Thêm 2/8/2026 · dùng hết 30/9       │
│ │ 59 ngày · hạn 01/2027               │
│ │ Thêm 5/6/2026 · chưa rõ ngày dùng   │  ← hộp cũ không có ngày dùng hết
│ │ hết · hạn 11/2026                   │
└───────────────────────────────────────┘
```

- Mới nhất ở trên. Dòng chỉ để xem; vuốt hay nhấn giữ không có thao tác (xóa hộp vẫn ở chỗ quản lý hộp như hiện nay).

### Thông báo hạn dùng

```
┌───────────────────────────────────────┐
│ WholeWell · 09:00                     │
│ Có hộp tới tháng hết hạn              │
│ Mở app để xem kho.                    │
└───────────────────────────────────────┘
```

- Khi bật "Hiện tên sản phẩm trên thông báo": dòng hai là "{tên sản phẩm} · hạn {MM/yyyy}" (nhiều hộp: "{tên 1}, {tên 2} và {n} hộp khác").
- Chạm mở màn Kho. Không có nút hành động trên thông báo.
- Cùng kênh thông báo với nhắc sắp hết.
- Ghi chú khi code (11/12/2026): công tắc "Hiện tên sản phẩm trên thông báo" đã bỏ (status mục 198) nên thông báo luôn có tên; nhiều hộp thì mỗi hộp một dòng "{tên} · hạn {MM/yyyy}" (kéo xuống thấy đủ), như thông báo sắp hết.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Kho | Chưa có sản phẩm nào: `EmptyState` "Chưa có sản phẩm nào trong kho." + nút "Thêm sản phẩm". Có sản phẩm nhưng chưa thêm hộp nào: chúng nằm ở "Đủ dùng" với "Chưa có hộp" | `DelayedProgress` | `ErrorState` "Chưa đọc được kho." + "Thử lại" | Không có cảnh báo đỏ; nhóm "Đã hết hạn" chỉ là tiêu đề nhóm |
| Hộp đã dùng hết | Không có (dòng lối vào chỉ hiện khi n > 0) | `DelayedProgress` | `ErrorState` "Chưa đọc được danh sách hộp." + "Thử lại" | Không có |
| Thông báo | Chưa cấp quyền thông báo: không nhắc, màn Kho vẫn đủ | — | — | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Lối vào ở tab Bổ sung | Kho · {n} sắp hết · {m} sắp hết hạn |
| Tiêu đề màn | Kho |
| Nhóm | Sắp hết ({n}) · Sắp hết hạn ({n}) · Đã hết hạn ({n}) · Đủ dùng ({n}) |
| Dòng sản phẩm, dòng hai | Còn {số} {đơn vị} · {dự báo} (dự báo: chuỗi có sẵn) |
| Dòng hộp sắp hết hạn | {k} hộp còn {số} {đơn vị} · hạn {MM/yyyy} |
| Quá hạn trước khi dùng | {số} {đơn vị} sẽ quá hạn trước khi dùng tới |
| Chưa có lịch | chưa có lịch |
| Chưa có hộp | Chưa có hộp |
| Chi tiết sản phẩm, dòng mới | Hộp đã dùng hết ({n}) |
| Tiêu đề màn lịch sử | Hộp đã dùng hết |
| Dòng lịch sử | Thêm {d/m/yyyy} · dùng hết {d/m} · {n} ngày · hạn {MM/yyyy} |
| Không rõ ngày dùng hết | chưa rõ ngày dùng hết |
| Thông báo, tiêu đề | Có hộp tới tháng hết hạn |
| Thông báo, nội dung | Mở app để xem kho. |
| Thông báo khi hiện tên | {tên sản phẩm} · hạn {MM/yyyy} |
| Trống | Chưa có sản phẩm nào trong kho. · Thêm sản phẩm |
| Lỗi | Chưa đọc được kho. · Chưa đọc được danh sách hộp. · Thử lại |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không gợi ý mua, không tên cửa hàng.
- [x] Ẩn số calo được tôn trọng: không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: Bổ sung → Kho (1 chạm).
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: dòng hai dòng chữ xuống dòng tự do; mỗi dòng là `ListRow`.
- [x] Thông báo màn khóa chỉ nội dung chung khi tắt "Hiện tên sản phẩm"; không tên chất, không liều.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
