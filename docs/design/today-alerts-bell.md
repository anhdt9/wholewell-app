# Thiết kế UX: Chuông cảnh báo hôm nay và thanh chọn ngày ở giữa

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/today-alerts-bell.md](../specs/today-alerts-bell.md)

## Luồng người dùng

```mermaid
flowchart LR
  A[Tab Hôm nay / Nhật ký, hôm nay] -- chạm chuông --> B[Bảng: Vượt giới hạn + Lưu ý lịch]
  B -- chạm › ở một chất --> C[Chi tiết chất]
  B -- vuốt xuống / chạm ngoài / Quay lại --> A
  A -- lùi ngày --> D[Ngày cũ: » thay chỗ chuông]
  D -- chạm » --> A
  A -- không có cảnh báo, lưu ý --> E[Không chuông]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Thanh trên cùng (Hôm nay, Nhật ký) | Bỏ chữ tiêu đề; thanh chọn ngày ở giữa; ô ngoài cùng bên phải: chuông (hôm nay) hoặc » (ngày khác) |
| Bảng cảnh báo hôm nay (mới) | Hai phần: Vượt giới hạn an toàn, Lưu ý lịch hôm nay |

## Wireframe

### Thanh trên cùng

```
Hôm nay, có cảnh báo:
┌────────────────────────────────────────┐
│       ( ‹   Hôm nay, 1/12   › )    🔔④ │  ← chuông 48 dp, huy hiệu đỏ khi có chất vượt
└────────────────────────────────────────┘

Hôm nay, chỉ có lưu ý:                🔔②   ← huy hiệu hổ phách
Hôm nay, không có gì (hoặc chỉ có lưu ý đã "Đã hiểu"):
                                            ← không có chuông (chỗ vẫn chừa)

Ngày cũ:
┌────────────────────────────────────────┐
│       ( ‹    28/11/2026     › )     »  │  ← » "Về hôm nay" dùng chỗ chuông; thanh không xê dịch
└────────────────────────────────────────┘
```

- Nút » (chủ dự án duyệt 05/12/2026) chỉ hiện khi ngày đang xem không phải hôm nay, là nút biểu tượng nền tonal của M3 (để không lạc xa nút ›); chạm thì về hôm nay. Nó thay thao tác nhấn giữ ›, nên › có lại bong bóng "Ngày sau".

### Bảng cảnh báo hôm nay (kéo từ dưới lên)

```
┌────────────────────────────────────────┐
│                 ───                    │
│ Cảnh báo hôm nay                       │  ← titleMedium
│                                        │
│ ⚠ Vượt giới hạn an toàn (2)            │  ← đỏ, chữ nhỏ đậm
│ ┌────────────────────────────────────┐ │  ← nền/viền hổ phách như thẻ ở Hôm nay
│ │ Kẽm                        80 mg  ›│ │  ← lượng đỏ đậm
│ │ Giới hạn 40 mg · vượt 40 mg (100%) │ │  ← cụm "vượt" đỏ
│ │ ─────────────────────────────────  │ │
│ │ Sắt                        60 mg  ›│ │
│ │ Giới hạn 45 mg · vượt 15 mg (33%)  │ │
│ │ Chỉ tính từ thuốc, thực phẩm bổ sung│ │  ← chỉ khi phạm vi khác "mọi nguồn"
│ └────────────────────────────────────┘ │
│ Xem lại liều bổ sung; hỏi bác sĩ hoặc  │  ← xám, chữ nhỏ, một lần cho cả phần
│ dược sĩ nếu đang dùng theo đơn.        │
│                                        │
│ ⓘ Lưu ý lịch hôm nay (2)               │  ← màu chữ thường
│ ┌────────────────────────────────────┐ │  ← nền như thẻ Lưu ý lịch
│ │ Canxi có thể làm giảm hấp thu sắt  │ │
│ │ (chưa chắc chắn); có thể xếp hai   │ │
│ │ loại vào giờ khác nhau.            │ │
│ │ Lịch lúc 07:15 · 19:00             │ │  ← xám
│ │ ─────────────────────────────────  │ │
│ │ …                                  │ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

- Bảng cao tối đa 85% màn, cuộn được. Vuốt xuống, chạm ra ngoài hoặc bấm Quay lại để đóng.
- Dữ liệu tự cập nhật khi bảng đang mở.
- Mỗi chất vượt là một dòng chạm được (vùng chạm ≥ 48 dp): mở Chi tiết chất và đóng bảng.
- Lưu ý lịch hiện đủ, không có nút "Đã hiểu" trong bảng.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chuông | Không có cảnh báo và lưu ý: không hiện chuông | — | — | Huy hiệu đỏ (có chất vượt) / hổ phách (chỉ lưu ý) |
| Nút » | Xem hôm nay: không hiện (ô dành cho chuông) | — | — | — |
| Phần Vượt giới hạn | "Không có chất nào vượt giới hạn an toàn." (xám, không khung) | — | — | Danh sách chất vượt |
| Phần Lưu ý lịch | Ẩn cả mục (rà soát UX 04/12/2026) | — | — | Danh sách lưu ý |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nhãn trợ năng chuông | Cảnh báo hôm nay: {a} chất vượt giới hạn, {b} lưu ý lịch, {c} mục chưa đọc (hoặc "đã đọc hết"). {a}, {b} tính mọi mục đang có, cả đã đọc (sửa 05/12/2026) |
| Nút » (bong bóng và nhãn trợ năng) | Về hôm nay |
| Tiêu đề bảng | Cảnh báo hôm nay |
| Phần 1 | Vượt giới hạn an toàn ({n}) |
| Phần 1 trống | Không có chất nào vượt giới hạn an toàn. |
| Phần 1 trống, có món chưa tách axit folic (27/12/2026, [kiem-toan-dinh-duong-quyet-dinh](kiem-toan-dinh-duong-quyet-dinh.md)) | Chưa thấy chất nào vượt giới hạn an toàn. |
| Dưới phần 1, có món chưa tách axit folic | Chưa tính được axit folic thêm vào {n} món. |
| Phần 2 | Lưu ý lịch hôm nay ({n}) |
| Dòng chất, dòng lưu ý, lời khuyên | Dùng lại chuỗi đang có ở thẻ vượt giới hạn và thẻ Lưu ý lịch |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không có calo)
- [x] Tối đa 3 lần chạm cho thao tác chính: xem mọi cảnh báo 1 chạm
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [x] Không quảng cáo ở màn cảnh báo
