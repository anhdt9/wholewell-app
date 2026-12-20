# Thiết kế UX: Màn Kho, nhắc hạn dùng, lịch sử hộp

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/stock-overview-expiry.md](../specs/stock-overview-expiry.md)

## Luồng người dùng

Đổi 20/12/2026 (chủ dự án chọn "Lọc ngay trên Sản phẩm"): bỏ màn Kho riêng, vì nó liệt kê lại các sản phẩm đã có ở danh
sách Sản phẩm của tab Bổ sung. Các nhóm của màn Kho thành bộ lọc trên danh sách đó.

```mermaid
flowchart LR
  B[Tab Bổ sung] -- bộ lọc --> L[Danh sách Sản phẩm đã lọc]
  N1[Thông báo 'Có sản phẩm sắp hết'] --> L1[Tab Bổ sung, lọc Sắp hết]
  N2[Thông báo 'Có hộp tới tháng hết hạn'] --> L2[Tab Bổ sung, lọc Sắp hết hạn]
  L -- chạm sản phẩm khi lọc Sắp hết, Sắp hết hạn, Đã hết hạn --> Q[Quản lý hộp]
  L -- chạm sản phẩm khi lọc Tất cả, Dùng chung --> P[Chi tiết sản phẩm]
  P -- 'Hộp đã dùng hết' --> H[Hộp đã dùng hết]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Tab Bổ sung (đổi) | Bộ lọc trên danh sách Sản phẩm: Tất cả, Sắp hết, Sắp hết hạn, Đã hết hạn, Dùng chung; bỏ dòng "Kho" | Thanh tab, hai thông báo | Chi tiết sản phẩm, Quản lý hộp |
| Chi tiết sản phẩm (đổi) | Thêm dòng "Hộp đã dùng hết ({n})" trong mục hộp | Danh sách sản phẩm | Hộp đã dùng hết |
| Hộp đã dùng hết (mới) | Lịch sử hộp: ngày thêm, ngày dùng hết, số ngày dùng | Chi tiết sản phẩm | Quay lại |
| Thông báo hạn dùng (mới) | Nhắc lúc 9:00 ngày 1 của tháng hết hạn | Hệ thống | Tab Bổ sung, lọc Sắp hết hạn |

## Wireframe

### Tab Bổ sung: bộ lọc trên danh sách Sản phẩm

```
│ │ ☺ Kho dùng chung                  › │  ← chỉ khi bật kho dùng chung
│ │   3 người nhà                       │
│ Sản phẩm                              │
│ [Tất cả] (Sắp hết 2) (Sắp hết hạn 2)  │  ← PillChip, vuốt ngang; mục bằng 0 thì ẩn
│ (Đã hết hạn 1) (Dùng chung 5)    →    │
│ ┌───────────────────────────────────┐ │
│ │ Omega-3                 [Sắp hết] │ │
│ │ Còn 1 viên · đến 21/12 · HSD 01/27│ │
│ │ Mẹ 1 viên/ngày · Bạn 1 viên/ngày  │ │  ← chỉ sản phẩm có lịch của người nhà
│ │ ▬▬──────────────────────────────  │ │
│ └───────────────────────────────────┘ │
```

- **Nhãn bộ lọc:** "Tất cả", "Sắp hết ({n})", "Sắp hết hạn ({n})", "Đã hết hạn ({n})", "Dùng chung ({n})"; n là số
  sản phẩm. Mục bằng 0 thì ẩn; chỉ còn "Tất cả" thì ẩn cả hàng. Mục đang chọn về 0 (vd. vừa thêm hộp) thì về "Tất cả".
- **Nhóm như màn Kho cũ:** Sắp hết theo quy tắc sắp hết có sẵn (cả đã hết mà còn hộp), xếp theo ngày dự kiến hết; Sắp hết
  hạn là hộp còn số hạn tháng này hoặc tháng sau; Đã hết hạn là hộp còn số hạn trước tháng này; hai nhóm hạn xếp theo
  tháng hết hạn. Dùng chung là sản phẩm có lịch của ít nhất một người nhà, chỉ khi bật kho dùng chung.
- **Lọc Sắp hết hạn, Đã hết hạn:** thẻ thêm dòng hộp của nhóm đó: "1 hộp còn 40 viên · hạn 12/2026", kèm "40 viên sẽ quá
  hạn trước khi dùng tới" khi có (Sắp hết hạn).
- **Chạm thẻ:** lọc Sắp hết, Sắp hết hạn, Đã hết hạn thì mở thẳng Quản lý hộp (việc cần làm là thêm hay bỏ hộp, như màn
  Kho cũ); lọc Tất cả, Dùng chung thì mở Chi tiết sản phẩm.
- **Dòng ai dùng:** khi bật kho dùng chung, thẻ của sản phẩm có lịch của người nhà ghi ai dùng, bao nhiêu mỗi ngày (hay
  mỗi tuần khi các ngày khác nhau), chủ máy ghi "Bạn"; một dòng, dài thì cắt "…".
- **Thông báo:** "Có sản phẩm sắp hết" mở tab Bổ sung, lọc Sắp hết; "Có hộp tới tháng hết hạn" mở tab Bổ sung, lọc Sắp
  hết hạn (mục đó bằng 0 thì Tất cả).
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
- Chạm mở tab Bổ sung, lọc "Sắp hết hạn". Không có nút hành động trên thông báo.
- Cùng kênh thông báo với nhắc sắp hết.
- Ghi chú khi code (11/12/2026): công tắc "Hiện tên sản phẩm trên thông báo" đã bỏ (status mục 198) nên thông báo luôn có tên; nhiều hộp thì mỗi hộp một dòng "{tên} · hạn {MM/yyyy}" (kéo xuống thấy đủ), như thông báo sắp hết.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Kho | Chưa có sản phẩm nào: `EmptyState` "Chưa có sản phẩm nào trong kho." + nút "Thêm sản phẩm". Có sản phẩm nhưng chưa thêm hộp nào: chúng nằm ở "Đủ dùng" với "Chưa có hộp" | `DelayedProgress` | `ErrorState` "Chưa đọc được kho." + "Thử lại" | Không có cảnh báo đỏ; nhóm "Đã hết hạn" chỉ là tiêu đề nhóm |
| Hộp đã dùng hết | Không có (dòng lối vào chỉ hiện khi n > 0) | `DelayedProgress` | `ErrorState` "Chưa đọc được danh sách hộp." + "Thử lại" | Không có |
| Thông báo | Chưa cấp quyền thông báo: không nhắc, bộ lọc vẫn đủ | — | — | — |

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
