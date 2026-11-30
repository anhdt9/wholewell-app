# Thiết kế UX: Đợt sửa lỗi giao diện 1

Trạng thái: Đã duyệt (chủ dự án duyệt 30/11/2026; mục 5, 6 duyệt sau cùng ngày)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/ui-fixes-batch-1.md](../specs/ui-fixes-batch-1.md)

Sửa phần tương ứng của [mvp-overview.md](mvp-overview.md). Mục "Lưu ý không phải cờ vượt" ở đó ghi lưu ý quy tắc 1, 3, 4 hiện ở "Đặt lịch uống, sản phẩm liên quan, Lần uống hôm nay và Hôm nay". Sau thay đổi, lưu ý không còn hiện ở Lần uống hôm nay.

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay / Bổ sung] --> LU[Lần uống hôm nay: chỉ giờ, sản phẩm, trạng thái]
  H --> LN[Thẻ Lưu ý lịch ở Hôm nay]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, Chi tiết chất (đổi thanh) | Xem lượng vi chất từ thực phẩm và bổ sung | Tab Hôm nay; chạm dòng vi chất | Chi tiết chất |
| Hôm nay (đổi thẻ Đường bổ sung) | Xem tổng đường bổ sung trong ngày | Tab Hôm nay | – |
| Sửa thành phần, Chi tiết sản phẩm (thêm đường bổ sung) | Khai đường bổ sung của sản phẩm bổ sung | Chi tiết sản phẩm; Thêm sản phẩm | Màn trước |
| Lần uống hôm nay (đổi) | Đánh dấu từng lần uống | Hôm nay; Bổ sung; thông báo | Màn trước, Chi tiết sản phẩm |

## Wireframe

### Lần uống hôm nay

```
Trước                                  Sau
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ← Lần uống hôm nay           │   │ ← Lần uống hôm nay           │
│ 07:00 ✓ Sản phẩm thử 1 ·  1  │   │ 07:00 ✓ Sản phẩm thử 1 ·  1  │
│         viên  Đã uống 07:00 ›│   │         viên  Đã uống 07:00 ›│
│ 07:15 ✓ Sản phẩm thử 5 ·  1  │   │ 07:15 ✓ Sản phẩm thử 5 ·  1  │
│         viên  Đã uống 07:15 ›│   │         viên  Đã uống 07:15 ›│
│   ⓘ Canxi có thể làm giảm …  │   │ 07:30 ✓ Sản phẩm thử 9 ·  1  │
│   ⓘ Canxi có thể làm giảm …  │   │         viên  Đã uống 07:30 ›│
│   ⓘ Canxi có thể làm giảm …  │   │ …                            │
│   ⓘ Sắt từ 25 mg trở lên …   │   └──────────────────────────────┘
│ 07:30 ✓ Sản phẩm thử 9 · …   │
└──────────────────────────────┘
```

- Bỏ mọi khối lưu ý dưới từng giờ.
- Phần còn lại không đổi: giờ, trạng thái, sản phẩm, nút đánh dấu, chạm để mở Chi tiết sản phẩm.

### Thanh thực phẩm/bổ sung (Hôm nay, Chi tiết chất)

```
Trước (Vitamin C 2277/90 mg: thực phẩm 277, bổ sung 2000)
 ▕██▏█ ▕▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▕   khe hở và vạch mốc trông như nhau
Sau
   ╷
 ██████▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒   ▓ thực phẩm ▒ bổ sung, liền nhau
   ╵                                     vạch mốc nhô lên/xuống 3 px
```

- **Thực phẩm và bổ sung liền nhau,** chỉ đổi màu.
- **Vạch mốc mức khuyến nghị** chỉ có khi tổng vượt mức khuyến nghị; cao hơn thanh 3 px mỗi bên.
  - Màu tương phản với nền thẻ và hai màu đoạn.
  - Vượt giới hạn an toàn: vạch màu hổ phách, thanh có viền hổ phách như hiện tại.
- **Thước đo và số bên phải** giữ nguyên.

### Thẻ Đường bổ sung (Hôm nay)

```
Trước                                  Sau
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ Đường bổ sung                │   │ Đường bổ sung                │
│ 3,46 g hôm nay · ~0%         │   │ 3,46 g hôm nay               │
│ Chưa tính đường bổ sung của  │   │ Chưa tính đường bổ sung của  │
│ 1 món (nhãn không ghi riêng).│   │ 1 món (nhãn không ghi riêng).│
└──────────────────────────────┘   └──────────────────────────────┘
```

- **Bỏ phần trăm năng lượng,** chỉ còn tổng gam trong ngày.
- **Dòng gom các bữa vượt 10 g mỗi bữa** và màu thẻ cảnh báo: giữ nguyên.

### Đường bổ sung trong sản phẩm bổ sung

```
Sửa thành phần (chọn chất)             Chi tiết sản phẩm
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ Chất                       ▾ │   │ Thành phần mỗi khẩu phần (3) │
│  Vitamin C                   │   │ Vitamin C   nhãn 60 mg  60 mg│
│  …                           │   │ Kẽm         nhãn 5 mg    5 mg│
│  Đường bổ sung               │   │ Đường bổ sung        3 g     │
│  Chất khác (không tính giới  │   └──────────────────────────────┘
│  hạn)                        │
│ Lượng mỗi khẩu phần [ 3 ] g  │   Hôm nay
└──────────────────────────────┘   ┌──────────────────────────────┐
                                   │ Đường bổ sung                │
                                   │ 9,46 g hôm nay               │  ← món ăn 3,46 g + bổ sung 6 g
                                   └──────────────────────────────┘
```

- **Danh sách chọn chất** thêm "Đường bổ sung", ngay trên "Chất khác". Chọn xong thì đơn vị cố định là g, không có ô dạng.
- **Đọc nhãn, DSLD:** dòng "Added Sugars" tự điền thành "Đường bổ sung"; người dùng vẫn xác nhận từng dòng.
- **Thẻ Đường bổ sung** ở Hôm nay cộng cả bổ sung. Dòng "Vượt 10 g mỗi bữa" vẫn chỉ xét món ăn theo bữa.

### Thanh vi chất vượt giới hạn: màu (mục 5)

```
Kẽm                     146/11 mg · 1326%   ← chữ đỏ, đậm
     │
 ┏━━━┿━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓   ← viền đỏ
 ┗━━━┿━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
     │  ← vạch mốc mức khuyến nghị: luôn trắng
Kali (ước tính)        9439/3400 mg · 278%   ← không vượt giới hạn: chữ thường
          │
 ━━━━━━━━━┿━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━   ← không viền
          │  ← vạch trắng
```

- **Đỏ rực** (`DsColors.danger`: sáng #C62828, tối #FF5449) cho viền và chữ số của chất vượt giới hạn an toàn.
- **Vạch mốc luôn trắng.** Ở chế độ sáng, vạch có viền mảnh màu `onSurface` để phần nhô ra vẫn thấy trên nền thẻ trắng.
- **Thẻ và nhãn cảnh báo** khác vẫn dùng tông hổ phách như hiện tại.

### Thẻ "Vượt giới hạn an toàn" (mục 6)

```
Trước (6 dòng, hổ phách)              Sau (1 dòng, đỏ)
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ⚠ Vượt giới hạn an toàn      │   │ ⚠ Vượt giới hạn an toàn      │
│ Sắt: 139 / 45 mg, tính mọi … │   │ Kẽm: 146 / 40 mg ·           │
│ Kẽm: 101 / 40 mg, tính mọi … │   │   Vượt 106 (265%)          › │
│ Selen: 819 / 400 µg, …       │   │ Xem lại liều bổ sung; hỏi bác│
│ Canxi: 3643 / 2500 mg, …     │   │ sĩ hoặc dược sĩ nếu đang dùng│
│ Phốt pho: 4796 / 4000 mg, …  │   │ theo đơn.                    │
│ Mangan: 12,9 / 11 mg, …      │   └──────────────────────────────┘
│ Xem lại liều bổ sung; …      │   (ví dụ: lần uống có kẽm 19:15 là
└──────────────────────────────┘    mục làm kẽm vượt muộn nhất)

Magie (giới hạn chỉ tính bổ sung):
│ Magie: 457 / 350 mg, chỉ tính từ thuốc, thực phẩm bổ sung · Vượt 107 (31%) › │
```

- **Một dòng:** chất vừa bị đánh dấu vượt giới hạn gần nhất trong ngày. Các chất vượt khác thấy ở danh sách vi chất (thanh và chữ đỏ).
- **Phạm vi:** "tính mọi nguồn" là mặc định nên không ghi. Phạm vi khác (chỉ bổ sung, chỉ dạng tổng hợp) vẫn ghi.
- **Màu thẻ:** nền và viền như các thẻ khác; chữ và biểu tượng màu đỏ `DsColors.danger`.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Lần uống hôm nay | Như hiện tại | Như hiện tại | Như hiện tại | Không có lưu ý lịch |
| Thanh vi chất | Chưa có lượng: thanh rỗng như hiện tại | – | – | Vượt giới hạn: viền và vạch hổ phách |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ Đường bổ sung | {x} g hôm nay |
| Chọn chất, dòng thành phần | Đường bổ sung |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (không liên quan)
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi)
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (không đổi)
- [x] Không quảng cáo ở màn cảnh báo
