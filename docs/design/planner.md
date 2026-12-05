# Thiết kế UX: Lịch kế hoạch

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt; mỗi đợt duyệt riêng, đợt chưa duyệt ghi rõ ở mục của nó -->
Đặc tả: [docs/specs/planner.md](../specs/planner.md)

## Đợt 0. Kho đúng theo thực tế

Trạng thái đợt 0: Đã duyệt (chủ dự án 05/12/2026)

Ví dụ trong tài liệu: hôm nay thứ bảy 05/12, "Sản phẩm B" (1 khẩu phần = 1 viên), lịch 4 viên lúc 20:00.

### Luồng người dùng

```mermaid
flowchart LR
  A[Tab Bổ sung] --> B[Chi tiết sản phẩm]
  A -->|có lần chưa đánh dấu| U[Chưa đánh dấu]
  B -->|có lần chưa đánh dấu| U
  U -->|Đã uống / Bỏ qua| U
  U -->|Sửa| L[Ghi lần uống]
  B --> L
  G[Ghi → Bổ sung] --> C[Chọn sản phẩm]
  C -->|chạm dòng| L
  C -->|nút Ghi| S[Ghi nhanh]
  L -->|gần giờ lịch| M{Theo lịch hay uống thêm}
```

### Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Tab Bổ sung | Dòng ngày hết ở mỗi sản phẩm; thẻ "chưa đánh dấu" | Thanh dưới | Chi tiết sản phẩm, Chưa đánh dấu |
| Chi tiết sản phẩm | Dòng ngày hết ở "Kho"; dòng "chưa đánh dấu" ở "Lịch" | Tab Bổ sung | Hộp, Ghi lần uống, Chưa đánh dấu |
| Ghi lần uống, Sửa lần uống | Nhập theo viên; chọn "theo lịch" hay "uống thêm" | Như hiện nay | Như hiện nay |
| Đặt lịch, Sửa lịch | Nhập theo viên | Chi tiết sản phẩm | Như hiện nay |
| Chưa đánh dấu (mới) | Đánh dấu bù lần theo lịch 7 ngày trước | Tab Bổ sung, Chi tiết sản phẩm | Ghi lần uống |
| Chọn sản phẩm (ghi nhanh) | Thông báo nói rõ tính theo cách nào | Ghi → Bổ sung | Như hiện nay |

### Wireframe

#### Tab Bổ sung

```
┌──────────────────────────────────┐
│ Bổ sung                          │
├──────────────────────────────────┤
│ ┌ ⏱ Lần uống hôm nay         › ┐ │
│ │   ○ 20:00 Sản phẩm B         │ │
│ └──────────────────────────────┘ │
│ ┌ ◌ 2 lần chưa đánh dấu      › ┐ │
│ │   Trong 7 ngày trước hôm nay │ │
│ └──────────────────────────────┘ │
│ Kho                              │
│ Sản phẩm B          Còn 39 viên ›│
│ ▓▓▓▓▓▓░░░░░░░░░░░░░░             │
│ Đủ đến hết 13/12                 │
│ [HSD 06/2027]                    │
│                                  │
│                  [＋ Thêm sản phẩm]│
└──────────────────────────────────┘
```

- Thẻ "chưa đánh dấu" chỉ hiện khi có ít nhất một lần; chạm mở màn "Chưa đánh dấu" (mọi sản phẩm).
- Dòng ngày hết chỉ có ở sản phẩm có lịch. "Sắp hết" hiện khi ngày đủ uống cuối cách hôm nay không quá 7 ngày; thanh kho theo cùng số ngày. Sản phẩm không có lịch giữ như hiện nay.

#### Chi tiết sản phẩm

```
┌──────────────────────────────────┐
│ ← Chi tiết sản phẩm              │
├──────────────────────────────────┤
│ Sản phẩm B                       │
│ 1 khẩu phần = 1 viên             │
│ Kho                              │
│ ▣ Còn 39 viên · HSD 06/2027    › │
│   Đủ uống đến hết 13/12          │
│   Ngày 14/12 còn 3 viên          │
│   1 hộp · Chạm để xem / thêm hộp │
│ …                                │
│ Lịch                             │
│ ⏱ Mỗi ngày 4 viên lúc 20:00    › │
│ ◌ 2 lần chưa đánh dấu          › │
│   Trong 7 ngày trước hôm nay     │
│ ＋ Thêm lịch                    › │
│ …                                │
├──────────────────────────────────┤
│        [ Ghi lần uống ]          │
└──────────────────────────────────┘
```

- Dòng "chưa đánh dấu" ở đây mở màn "Chưa đánh dấu" chỉ của sản phẩm này.

#### Ghi lần uống (cũng là Sửa lần uống)

```
┌──────────────────────────────────┐
│ ✕ Ghi lần uống               Lưu │
├──────────────────────────────────┤
│ Sản phẩm B                       │
│ ⏱ Giờ uống                       │
│   19:30                          │
│ ┌ Lượng uống ──────────────────┐ │
│ │ 1                       viên │ │
│ └──────────────────────────────┘ │
│   1 khẩu phần · mỗi khẩu phần    │
│   1 viên                         │
│ Tính lần này là                  │
│ ○ Lần 20:00 theo lịch            │
│   Lịch 4 viên                    │
│ ● Lần uống thêm                  │
│   Lịch 20:00 vẫn chờ và vẫn nhắc │
└──────────────────────────────────┘
```

- Ô "Lượng uống" nhập theo đơn vị của sản phẩm, mặc định bằng một khẩu phần. Dòng dưới ô đổi theo số đang gõ.
- Nhóm "Tính lần này là" chỉ hiện khi giờ chọn cách một lần theo lịch chưa đánh dấu của sản phẩm không quá 2 giờ (có nhiều lần thì lấy lần gần nhất). Lịch của hôm trước ghi "Lần 23:00 hôm qua theo lịch".
- Chọn sẵn theo lượng: bằng lượng lịch thì "theo lịch", khác thì "uống thêm". Người dùng đã tự chọn thì giữ nguyên khi gõ lại lượng; đổi giờ sang lần theo lịch khác thì chọn sẵn lại.
- Sửa lần uống: chọn sẵn đúng cách đang lưu. Đổi giờ ra ngoài khung thì nhóm này ẩn, lưu là "uống thêm" và lịch trở lại chưa đánh dấu.
- Giữ nguyên thẻ báo trước vượt giới hạn, lỗi "Giờ này chưa tới.", hỏi hộp hết hạn.
- Ghi một lần không chọn sản phẩm (nhập chất): không đổi.
- Chữ bổ sung khi code (05/12/2026, chủ dự án xem ở PR), để dòng chữ đúng cả khi giờ lịch đã qua:
  - Dòng phụ của "Lần uống thêm" là "Lịch {giờ} vẫn chờ và vẫn nhắc" chỉ khi lần đó của hôm nay và chưa tới giờ; còn lại là "Lịch {giờ} vẫn chưa đánh dấu".
  - Khi sửa hoặc ghi bù một ngày cũ, lịch thuộc ngày liền trước ngày đang ghi hiện "Lần {giờ} hôm trước theo lịch" (nếu ngày đó không phải hôm qua).
  - Ô lượng đang trống hoặc sai: dòng dưới ô chỉ còn "Mỗi khẩu phần {n} {đơn vị}".
- Sửa kèm đợt 0 (05/12/2026, chủ dự án: "sửa cả 3 trong PR này luôn đi"), ba chỗ đã có từ trước, thấy khi thử:
  - Ghi lần uống mới cho ngày khác hôm nay thì bước chọn sản phẩm và biểu mẫu hiện "Ghi cho {thứ ngày}"; sang tab Bổ sung hay Tôi thì ngày đang xem về hôm nay ([rời tab rồi về hôm nay](tab-return-today.md)).
  - Nhật ký và Chi tiết chất ghi lượng uống theo đơn vị của sản phẩm thay cho "{khẩu phần} lần": "1 viên · 1 chất", "Sản phẩm B · 1 viên", "07:00 · 1 viên". Sản phẩm không còn trong kho thì "{x} khẩu phần"; ghi một lần (không chọn sản phẩm) thì không có lượng.
  - Bảng "Lịch này vượt giới hạn an toàn" khi lưu lịch chỉ gồm chất mà sản phẩm đang lưu góp vào ([nhắc giờ](schedule-reminders.md)).

#### Đặt lịch, Sửa lịch

```
┌──────────────────────────────────┐
│ ✕ Đặt lịch                   Lưu │
├──────────────────────────────────┤
│ Sản phẩm B                       │
│ ⏱ Giờ uống                       │
│   20:00                          │
│ [Sáng 07:00] [Trưa 12:00] […]    │
│ ┌ Lượng mỗi lần ───────────────┐ │
│ │ 4                       viên │ │
│ └──────────────────────────────┘ │
│   4 khẩu phần · mỗi khẩu phần    │
│   1 viên                         │
└──────────────────────────────────┘
```

#### Chưa đánh dấu (mới)

```
┌──────────────────────────────────┐
│ ← Chưa đánh dấu                  │
├──────────────────────────────────┤
│ Lần theo lịch trong 7 ngày trước │
│ hôm nay. Chưa đánh dấu thì không │
│ trừ kho.                         │
│ Hôm qua, thứ sáu 04/12           │
│ 20:00  Sản phẩm B · 4 viên       │
│   [⏭ Bỏ qua] [✎ Sửa] [✓ Đã uống] │
│ Thứ năm 03/12                    │
│ 20:00  Sản phẩm B · 4 viên       │
│   [⏭ Bỏ qua] [✎ Sửa] [✓ Đã uống] │
└──────────────────────────────────┘
```

- Mới nhất ở trên, nhóm theo ngày. Nút nằm dưới tên, xuống dòng khi chữ lớn; nút chữ có biểu tượng, không tô đặc vì lặp nhiều dòng.
- "Đã uống": ghi đúng ngày giờ và lượng của lịch, dòng rời danh sách, thông báo nhỏ "Đã ghi lần uống 20:00 theo lịch" kèm "Hoàn tác". Chỉ còn hộp hết hạn, kho thiếu, vượt giới hạn: xử lý như khi ghi hiện nay.
- "Bỏ qua": dòng rời danh sách, thông báo "Đã bỏ qua lần 20:00" kèm "Hoàn tác". Không trừ kho.
- "Sửa": mở "Ghi lần uống" điền sẵn đúng ngày, giờ, lượng, chọn "theo lịch"; lưu xong dòng rời danh sách. Tiêu đề dưới tên sản phẩm ghi thêm ngày đang ghi ("Ghi cho hôm qua, thứ sáu 04/12").

#### Ghi nhanh (bước chọn sản phẩm)

- Nút "Ghi" vẫn ghi một khẩu phần vào giờ hiện tại, một chạm.
- Gần giờ lịch thì áp dụng cùng quy tắc chọn sẵn và thông báo nói rõ: "Đã ghi Sản phẩm B, tính cho lần 20:00" hoặc "Đã ghi Sản phẩm B, uống thêm". Có "Hoàn tác" như hiện nay; muốn đổi cách tính thì sửa lần uống trong nhật ký.

### Dòng ngày hết

| Tình huống | Ở kho | Ở Chi tiết sản phẩm |
|---|---|---|
| Đủ vài ngày, còn lẻ | Đủ đến hết 13/12 | Đủ uống đến hết 13/12 / Ngày 14/12 còn 3 viên |
| Vừa khít | Đủ đến hết 14/12 | Đủ uống đến hết 14/12 |
| Chỉ đủ hôm nay | Đủ đến hết hôm nay | Đủ uống đến hết hôm nay (kèm "Ngày mai còn …" nếu lẻ) |
| Không đủ phần còn lại hôm nay | Không đủ cho hôm nay | Không đủ cho lịch hôm nay |
| Hộp quá hạn trước khi dùng hết | Đủ đến hết 31/12 | Đủ uống đến hết 31/12 / 20 viên sẽ quá hạn trước khi dùng tới |
| Lịch kết thúc trước khi hết hàng | Đủ tới khi hết lịch | Đủ uống tới khi lịch kết thúc |
| Quá 2 năm | Đủ hơn 2 năm | Đủ uống hơn 2 năm theo lịch |
| Hết kho, hoặc không có lịch | không hiện | không hiện |

Ngày khác năm hiện đủ "13/12/2027".

### Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Tab Bổ sung, Chi tiết | Không có lần chưa đánh dấu: ẩn thẻ và dòng | Như hiện nay | Như hiện nay | "Sắp hết" |
| Ghi lần uống | — | Nút lưu chờ như hiện nay | Lượng sai: "Nhập lượng lớn hơn 0." | Thẻ báo trước vượt giới hạn |
| Đặt lịch | — | Như hiện nay | "Lượng phải lớn hơn 0." | Như hiện nay |
| Chưa đánh dấu | "Không còn lần nào chưa đánh dấu." | Dòng đang ghi có vòng quay, nút của dòng tắt | "Chưa lưu được" như hiện nay, dòng ở lại | Bảng cảnh báo vượt giới hạn như khi ghi |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ, dòng chưa đánh dấu | {n} lần chưa đánh dấu / Trong 7 ngày trước hôm nay |
| Ô lượng khi ghi | Lượng uống |
| Ô lượng khi đặt lịch | Lượng mỗi lần |
| Dưới ô lượng | {x} khẩu phần · mỗi khẩu phần {n} {đơn vị}; ô trống hoặc sai: Mỗi khẩu phần {n} {đơn vị} |
| Nhóm chọn | Tính lần này là |
| Lựa chọn 1 | Lần {giờ} theo lịch (hoặc "… hôm qua theo lịch", "… hôm trước theo lịch") / Lịch {lượng} {đơn vị} |
| Lựa chọn 2 | Lần uống thêm / Lịch {giờ} vẫn chờ và vẫn nhắc, hoặc Lịch {giờ} vẫn chưa đánh dấu khi đã qua giờ |
| Bước chọn sản phẩm và dưới tên sản phẩm, khi ghi cho ngày khác hôm nay | Ghi cho {thứ ngày} |
| Nhật ký, dòng lần uống | {lượng} {đơn vị} · {n} chất (sản phẩm không còn: {x} khẩu phần · {n} chất; ghi một lần: {n} chất) |
| Chi tiết chất, đóng góp | {tên hoặc giờ} · {lượng} {đơn vị} |
| Màn mới | Chưa đánh dấu |
| Đầu màn mới | Lần theo lịch trong 7 ngày trước hôm nay. Chưa đánh dấu thì không trừ kho. |
| Nút | Bỏ qua · Sửa · Đã uống |
| Thông báo nhỏ | Đã ghi lần uống {giờ} theo lịch · Đã bỏ qua lần {giờ} · Hoàn tác |
| Ghi nhanh | Đã ghi {tên}, tính cho lần {giờ} · Đã ghi {tên}, uống thêm |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ nói số còn và ngày theo lịch, không khuyên mua hay uống.
- [x] Ẩn số calo: không màn nào ở đợt 0 hiện calo.
- [x] Tối đa 3 lần chạm: uống thêm (Ghi → Bổ sung → Ghi); đánh dấu bù (tab Bổ sung → thẻ → Đã uống).
- [x] Cỡ chữ 200%, vùng chạm 48 dp: lựa chọn là hai dòng radio, nút xuống dòng được; không dùng màu làm dấu hiệu duy nhất.
- [x] Không quảng cáo.

## Đợt 1. Thời gian biểu uống hằng ngày

Trạng thái đợt 1: Đã duyệt (chủ dự án 05/12/2026)

Ví dụ trong tài liệu: hôm nay thứ bảy 05/12; "Sản phẩm A", "Sản phẩm B", "Sản phẩm D" tính theo viên, "Sản phẩm C" theo gói.

### Luồng người dùng

```mermaid
flowchart LR
  A[Tab Bổ sung] -->|thẻ Thời gian biểu uống| T[Thời gian biểu uống]
  L[Lần uống hôm nay] -->|biểu tượng ở thanh trên| T
  T -->|＋ Thêm giờ| E[Thêm giờ uống]
  T -->|chạm một giờ| E2[Sửa giờ]
  T -->|Tạm dừng…| P[Bảng Tạm dừng]
  P2[Chi tiết sản phẩm] -->|Tạm dừng sản phẩm này| P
  T -->|chạm dòng đang tạm dừng| R[Bảng sản phẩm đang tạm dừng]
  P2 -->|chạm lịch đang tạm dừng| R
  E -->|Lưu, vượt giới hạn| W[Bảng Lịch này vượt giới hạn an toàn]
  W -->|Vẫn lưu| T
  E -->|Lưu| T
```

### Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Thời gian biểu uống (mới) | Lịch cả ngày, nhóm theo giờ; mục đang tạm dừng | Tab Bổ sung, Lần uống hôm nay | Thêm giờ, Sửa giờ, bảng Tạm dừng |
| Thêm giờ uống, Sửa giờ (mới) | Một giờ, tích nhiều sản phẩm, mỗi sản phẩm một lượng, lưu một lần | Thời gian biểu | Thời gian biểu |
| Bảng Tạm dừng (mới) | Cả lịch hoặc vài sản phẩm, đến ngày chọn | Thời gian biểu, Chi tiết sản phẩm | Màn vừa mở nó |
| Bảng sản phẩm đang tạm dừng (mới) | Uống lại ngay, đổi ngày, xóa lịch | Thời gian biểu, Chi tiết sản phẩm | Màn vừa mở nó |
| Tab Bổ sung | Thêm thẻ "Thời gian biểu uống" | Thanh dưới | Thời gian biểu |
| Lần uống hôm nay | Nút mở Thời gian biểu; màn trống đổi chữ | Như hiện nay | Thời gian biểu |
| Chi tiết sản phẩm | Mục "Lịch" hiện lịch tạm dừng; dòng "Tạm dừng sản phẩm này" | Tab Bổ sung | Hai bảng trên |

### Wireframe

#### Tab Bổ sung

```
┌──────────────────────────────────┐
│ Bổ sung                          │
├──────────────────────────────────┤
│ ┌ ⏱ Lần uống hôm nay         › ┐ │
│ │   ✓ 07:00 Sản phẩm A         │ │
│ │   ○ 23:00 Sản phẩm C         │ │
│ └──────────────────────────────┘ │
│ ┌ ▦ Thời gian biểu uống      › ┐ │
│ │   07:00 · 23:00              │ │
│ │   1 sản phẩm đang tạm dừng   │ │
│ └──────────────────────────────┘ │
│ Kho                              │
│ …                                │
└──────────────────────────────────┘
```

- Dòng phụ của thẻ: các giờ đang có lịch (nhiều thì cắt "…"); thêm dòng "{n} sản phẩm đang tạm dừng" khi có. Cả lịch tạm dừng: "Tạm dừng, uống lại từ thứ bảy 12/12". Chưa có lịch: "Chưa có lịch. Lập giờ uống cho cả ngày."

#### Lần uống hôm nay

- Thanh trên thêm nút biểu tượng "Thời gian biểu uống".
- Màn trống khi đã có sản phẩm: "Chưa có lịch uống." và nút "Lập thời gian biểu". Mọi lịch đang tạm dừng: "Lịch uống đang tạm dừng. Uống lại từ thứ bảy 12/12." và nút "Mở thời gian biểu". Chưa có sản phẩm: như hiện nay.

#### Thời gian biểu uống

```
┌──────────────────────────────────┐
│ ← Thời gian biểu uống            │
├──────────────────────────────────┤
│ ┌ ⚠ Lịch hôm nay vượt giới     › ┐│
│ │   hạn an toàn: Magie           ││
│ └────────────────────────────────┘│
│ Mỗi ngày                         │
│ ┌ 07:00                       ›  ┐│
│ │ Sản phẩm A · 1 viên            ││
│ │ Sản phẩm B · 2 viên            ││
│ └────────────────────────────────┘│
│ ┌ 22:00                          ┐│
│ │ Sản phẩm C · 1 gói             ││
│ │   Còn đến hết hôm nay          ││
│ └────────────────────────────────┘│
│ ┌ 23:00                       ›  ┐│
│ │ Sản phẩm C · 1 gói             ││
│ │   Từ ngày mai                  ││
│ └────────────────────────────────┘│
│ Đang tạm dừng                    │
│ ⏸ Sản phẩm D                   › │
│   23:00 · 1 viên                 │
│   Uống lại từ thứ bảy 12/12      │
│ ⏸ Tạm dừng…                    › │
│ ⓘ Lưu ý lịch …                   │
│                    [＋ Thêm giờ]  │
└──────────────────────────────────┘
```

- Mỗi giờ một thẻ; chạm thẻ mở "Sửa giờ". Giờ chỉ còn lịch "đến hết hôm nay" thì thẻ không bấm được, không có mũi tên.
- Thẻ cảnh báo trên cùng chỉ hiện khi tổng lịch hôm nay vượt giới hạn; chạm mở bảng chi tiết như bảng cảnh báo khi lưu, chỉ có nút "Đóng".
- Lưu ý theo 5 quy tắc lịch của lịch hôm nay nằm cuối danh sách, như ở Chi tiết sản phẩm.
- "Tạm dừng…" chỉ hiện khi có lịch đang chạy.

#### Thêm giờ uống, Sửa giờ

```
┌──────────────────────────────────┐
│ ✕ Sửa giờ 07:00              Lưu │
├──────────────────────────────────┤
│ ⏱ Giờ uống                       │
│   07:00                          │
│ [Sáng 07:00] [Trưa 12:00] [Tối …]│
│ Uống vào giờ này                 │
│ ☑ Sản phẩm A                     │
│   ┌ Lượng mỗi lần ─────────────┐ │
│   │ 1                     viên │ │
│   └────────────────────────────┘ │
│   1 khẩu phần · mỗi khẩu phần    │
│   1 viên                         │
│ ☑ Sản phẩm B                     │
│   ┌ Lượng mỗi lần ─────────────┐ │
│   │ 2                     viên │ │
│   └────────────────────────────┘ │
│   2 khẩu phần · …                │
│ ☐ Sản phẩm C                     │
│ ☐ Sản phẩm D                     │
│ ⓘ Lưu ý lịch …                   │
│ 🗑 Bỏ cả giờ này                  │
└──────────────────────────────────┘
```

- Danh sách là mọi sản phẩm trong kho; sản phẩm đang uống ở giờ này đứng trước và đã tích. Thứ tự cố định lúc mở, tích hay bỏ không làm dòng nhảy chỗ.
- Tích thì hiện ô lượng, điền sẵn một khẩu phần. Bỏ tích thì ô ẩn; tích lại giữ số đã gõ.
- Thêm giờ: giờ điền sẵn là bữa đầu tiên chưa có giờ nào trong thời gian biểu; chưa tích sản phẩm nào, "Lưu" tắt.
- Đổi giờ là đổi giờ cả nhóm. Giờ mới đã có sản phẩm: dòng dưới ô giờ "Giờ 08:00 đã có lịch; lưu thì gộp chung." Một sản phẩm sẽ có hai lần cùng giờ thì dưới ô lượng của nó ghi "Đã có lịch 2 viên lúc 08:00; lưu thì uống hai lần."
- Sản phẩm đang có hai lịch cùng giờ thì hiện hai dòng, mỗi dòng một lượng.
- Tích một sản phẩm đang tạm dừng thì dưới ô lượng ghi "Đang tạm dừng, uống lại từ thứ bảy 12/12. Lịch thêm ở đây uống từ hôm nay."
- "Bỏ cả giờ này" chỉ có khi sửa; hỏi lại trước khi bỏ. Sửa giờ mà bỏ tích hết rồi "Lưu" cũng hỏi như vậy.
- Lưu: lịch không đổi thì giữ nguyên; thêm, đổi, bỏ được lưu cùng một lần, lỗi thì không lịch nào đổi. Lịch hôm nay đã đánh dấu thì thay đổi của nó áp dụng từ ngày mai (như hiện nay), thông báo nhỏ nói rõ.
- Lần đầu đặt lịch: xác nhận "Giờ trong ngày" trước, và mời bật nhắc giờ sau khi lưu, như khi đặt từ Chi tiết sản phẩm.
- Đóng khi đã đổi: hỏi "Bỏ thay đổi?".

#### Bảng "Lịch này vượt giới hạn an toàn"

- Dùng bảng hiện có ("Sửa lịch", "Vẫn lưu"), chỉ gồm chất mà sản phẩm đang tích ở giờ này góp vào.
- Xét tổng lịch của ngày áp dụng, ngày mai và từng ngày có sản phẩm tạm dừng uống lại, để lịch mới cộng với lịch sắp chạy lại không vượt mà không báo.

#### Bảng Tạm dừng

```
┌──────────────────────────────────┐
│ Tạm dừng lịch uống               │
│ Trong thời gian này không có lần │
│ uống, không nhắc, không tính vào │
│ ngày đủ uống.                    │
│ 📅 Uống lại từ                    │
│    thứ bảy 12/12               › │
│ ☐ Cả lịch uống                   │
│ ☑ Sản phẩm D                     │
│ ☐ Sản phẩm A                     │
│ Lần hôm nay đã đánh dấu giữ      │
│ nguyên.                          │
│ [          Tạm dừng            ] │
└──────────────────────────────────┘
```

- Mở từ Thời gian biểu thì chưa tích gì; từ Chi tiết sản phẩm thì tích sẵn sản phẩm đó. Tích "Cả lịch uống" là chọn hết.
- Tạm dừng một sản phẩm là dừng mọi giờ của nó.
- "Uống lại từ" mặc định sau 7 ngày; chọn được từ ngày mai. Nút "Tạm dừng" tắt khi chưa tích gì. Dòng này đứng trên danh sách vì bảng mở nửa màn: danh sách dài đẩy nó ra ngoài tầm nhìn (thử trên S24 05/12/2026), mà nút "Tạm dừng" luôn hiện.
- Đến ngày đó lịch tự chạy lại, kể cả khi không mở app.

#### Bảng sản phẩm đang tạm dừng

```
┌──────────────────────────────────┐
│ Sản phẩm D                       │
│ Tạm dừng, uống lại từ thứ bảy    │
│ 12/12                            │
│ ▶ Uống lại từ hôm nay            │
│ 📅 Đổi ngày uống lại              │
│ 🗑 Xóa lịch                       │
└──────────────────────────────────┘
```

- "Uống lại từ hôm nay" vượt giới hạn thì hiện bảng cảnh báo trước, nút "Vẫn uống lại".
- "Xóa lịch" hỏi lại; kho và lần uống đã ghi giữ nguyên.

#### Chi tiết sản phẩm, mục "Lịch"

```
│ Lịch                             │
│ ⏸ Mỗi ngày 1 viên lúc 23:00    › │
│   Tạm dừng, uống lại từ thứ bảy  │
│   12/12                          │
│ ＋ Thêm lịch                    › │
│ ⏸ Tạm dừng sản phẩm này        › │
```

- "Tạm dừng sản phẩm này" chỉ hiện khi sản phẩm có lịch đang chạy.
- Lịch đổi áp dụng từ ngày mai vẫn ghi "Từ ngày mai" như hiện nay; chỉ lịch có quãng nghỉ mới ghi "Tạm dừng".

### Thêm so với đặc tả (duyệt thiết kế là duyệt cả)

- "Uống lại từ hôm nay" và "Đổi ngày uống lại" cho sản phẩm đang tạm dừng.
- Cảnh báo giới hạn xét cả ngày sản phẩm tạm dừng uống lại.

Không đổi lược đồ: "tạm dừng" là lịch cũ kết thúc và lịch mới bắt đầu sau một quãng nghỉ.

### Thêm khi code (chưa có trong bản đã duyệt, chủ dự án xem ở PR)

- Uống lại mà lần hôm nay ở giờ đó đã đánh dấu: lịch chạy lại từ ngày mai, thông báo nhỏ "Đã cho uống lại từ ngày mai vì lần hôm nay đã đánh dấu".
- Hỏi trước khi xóa lịch đang tạm dừng: "Xóa lịch của {tên}?" / "Kho và lần uống đã ghi giữ nguyên."
- Thêm sản phẩm vào đúng giờ mà nó còn lịch "đến hết hôm nay": lịch mới bắt đầu từ ngày mai.
- Bỏ cả giờ có lần hôm nay đã đánh dấu: thông báo nhỏ "Đã lưu. {n} thay đổi áp dụng từ ngày mai vì hôm nay đã đánh dấu."

### Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thời gian biểu | Có sản phẩm: "Chưa có lịch uống." + "Thêm giờ". Kho trống: "Chưa có sản phẩm nào trong kho." + "Thêm sản phẩm" | Vòng quay khi đang đọc | "Không tải được lịch." + "Thử lại" | Thẻ vượt giới hạn |
| Thêm giờ, Sửa giờ | Chưa tích: "Lưu" tắt | "Lưu" quay, ô khóa | "Lượng phải lớn hơn 0." dưới ô; lưu lỗi: hộp "Chưa lưu được" như hiện nay | Bảng vượt giới hạn; lưu ý lịch |
| Bảng Tạm dừng, bảng đang tạm dừng | — | Nút quay, các dòng khóa | Hộp "Chưa lưu được" như hiện nay | "Uống lại từ hôm nay": bảng vượt giới hạn |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ ở tab Bổ sung, tiêu đề màn, nút ở Lần uống hôm nay | Thời gian biểu uống |
| Dòng phụ của thẻ | {các giờ} · {n} sản phẩm đang tạm dừng · Tạm dừng, uống lại từ {ngày} · Chưa có lịch. Lập giờ uống cho cả ngày. |
| Màn trống ở Lần uống hôm nay | Chưa có lịch uống. / Lập thời gian biểu · Lịch uống đang tạm dừng. Uống lại từ {ngày}. / Mở thời gian biểu |
| Thẻ cảnh báo | Lịch hôm nay vượt giới hạn an toàn: {tên chất} |
| Nhóm | Mỗi ngày · Đang tạm dừng |
| Dòng sản phẩm | {tên} · {lượng} {đơn vị} · Còn đến hết hôm nay · Từ ngày mai · Uống lại từ {ngày} |
| Nút | Thêm giờ · Tạm dừng… |
| Màn một giờ | Thêm giờ uống · Sửa giờ {giờ} · Giờ uống · Uống vào giờ này · Lượng mỗi lần · Bỏ cả giờ này |
| Báo gộp giờ | Giờ {giờ} đã có lịch; lưu thì gộp chung. · Đã có lịch {lượng} {đơn vị} lúc {giờ}; lưu thì uống hai lần. |
| Báo sản phẩm đang tạm dừng | Đang tạm dừng, uống lại từ {ngày}. Lịch thêm ở đây uống từ hôm nay. |
| Hỏi bỏ giờ | Bỏ cả giờ {giờ}? / {n} lịch uống kết thúc. Lần uống đã ghi vẫn giữ. / Bỏ cả giờ |
| Thông báo nhỏ | Đã lưu giờ {giờ} · Đã lưu. {n} thay đổi áp dụng từ ngày mai vì hôm nay đã đánh dấu. · Đã bỏ giờ {giờ} · Đã tạm dừng, uống lại từ {ngày} · Đã cho uống lại từ hôm nay |
| Bảng Tạm dừng | Tạm dừng lịch uống / Trong thời gian này không có lần uống, không nhắc, không tính vào ngày đủ uống. / Cả lịch uống / Uống lại từ / Lần hôm nay đã đánh dấu giữ nguyên. / Tạm dừng |
| Bảng đang tạm dừng | Tạm dừng, uống lại từ {ngày} / Uống lại từ hôm nay / Đổi ngày uống lại / Xóa lịch / Vẫn uống lại |
| Chi tiết sản phẩm | Tạm dừng sản phẩm này |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ xếp giờ theo lựa chọn của người dùng, không gợi ý liều hay giờ nên uống ngoài 5 quy tắc có nguồn.
- [x] Ẩn số calo: không màn nào ở đợt 1 hiện calo.
- [x] Thao tác chính (đánh dấu đã uống) không đổi; lập lịch không phải ghi nhật ký.
- [x] Cỡ chữ 200%, vùng chạm 48 dp: sản phẩm là ô tích cả dòng, ô lượng nằm dưới tên; trạng thái tạm dừng có chữ và biểu tượng, không chỉ màu.
- [x] Không quảng cáo.

## Đợt 2. Uống một lần trong hôm nay và nhắc

Trạng thái đợt 2: Đã duyệt (chủ dự án 06/12/2026)

Ví dụ trong tài liệu: hôm nay thứ bảy 05/12, bây giờ 19:40; "Sản phẩm A" 1 khẩu phần = 1 viên, lịch hằng ngày 08:00. Không đổi cấu trúc dữ liệu: lịch một lần là lịch hiệu lực đúng một ngày.

### Luồng người dùng

```mermaid
flowchart LR
  G[Ghi lần uống] -->|giờ đã qua| LOG[Ghi vào nhật ký, như hiện nay]
  G -->|giờ chưa tới, hôm nay| R[Đặt nhắc]
  R --> T[Lần uống hôm nay]
  T -.->|đúng giờ| N[Thông báo Đến giờ uống]
  N -->|Đã uống| LOG
  N -->|Nhắc sau 30 phút| N2[Thông báo hiện lại sau 30 phút]
  N -->|Mở app| T
  K[Kho sắp hết] -.->|9 giờ sáng| NS[Thông báo Có sản phẩm sắp hết]
  NS --> B[Tab Bổ sung]
  ME[Tôi → Nhắc giờ] --> SW[Công tắc Báo sắp hết]
```

### Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Ghi lần uống | Chọn giờ chưa tới trong hôm nay: thay lỗi bằng lời báo, nút "Lưu" thành "Đặt nhắc" | Như hiện nay | Màn vừa mở nó |
| Lần uống hôm nay | Dòng của lịch một lần ghi "Chỉ hôm nay" | Như hiện nay | Như hiện nay |
| Thời gian biểu uống | Nhóm mới "Chỉ hôm nay", đứng dưới "Mỗi ngày" | Như hiện nay | Như hiện nay |
| Chi tiết sản phẩm, mục Lịch | Dòng "Chỉ hôm nay: …" | Như hiện nay | Như hiện nay |
| Thông báo Đến giờ uống | Thêm nút "Nhắc sau 30 phút" | Chuông nhắc | Thông báo "Sẽ nhắc lại", hoặc như hiện nay |
| Thông báo "Sẽ nhắc lại lúc …" (mới) | Cho biết đã hoãn, không bấm được | Nút "Nhắc sau 30 phút" | Tự mất sau 5 giây |
| Thông báo "Có sản phẩm sắp hết" (mới) | Báo chung, không nêu tên | 9 giờ sáng | Tab Bổ sung |
| Tôi → Nhắc giờ | Công tắc "Báo khi sản phẩm sắp hết" | Tôi | Tôi |

### Wireframe

#### Ghi lần uống, chọn giờ chưa tới

```
┌──────────────────────────────────┐
│ ✕ Ghi lần uống          Đặt nhắc │
├──────────────────────────────────┤
│ Sản phẩm A                       │
│ ⏱ Giờ                  21:30   › │
│ Chưa tới giờ này. Lưu thì app    │
│ nhắc bạn lúc 21:30 hôm nay;      │
│ chưa ghi vào nhật ký, kho hay    │
│ lượng chất đã nạp.               │
│ ┌ Lượng uống ──────────────────┐ │
│ │ 1                       viên │ │
│ └──────────────────────────────┘ │
│ 1 khẩu phần · mỗi khẩu phần 1 viên│
└──────────────────────────────────┘
```

- Chỉ áp dụng khi **ghi mới cho hôm nay một sản phẩm trong kho**. Ghi cho ngày khác, ghi một lần (nhập tay), sửa lần đã ghi, ghi bù: giữ lỗi "Giờ này chưa tới." như hiện nay (lần đã ghi là thực tế, không đặt trước được).
- Giờ đã qua: không đổi gì. Giờ chưa tới: lời báo hiện dưới ô giờ (màu thường, không phải màu lỗi), nút "Lưu" đổi thành "Đặt nhắc"; lựa chọn "theo lịch / uống thêm" ẩn.
- Thẻ báo trước vượt giới hạn giữ như hiện nay: tính phần đã ghi hôm nay cộng lần này.
- "Đặt nhắc": tạo lịch hiệu lực đúng hôm nay. **Không ghi nhật ký, không trừ kho, không vào lượng chất đã nạp.** Đúng giờ có thông báo như mọi lịch; đánh dấu "Đã uống" thì mới ghi và trừ kho. Hôm sau lịch tự hết.
- Xong: đóng màn, thông báo nhỏ "Đã đặt nhắc lúc 21:30" kèm "Hoàn tác" (3 giây, bỏ lịch vừa đặt).
- Chưa bật nhắc giờ: sau khi lưu mời bật (màn xin đồng ý như khi đặt lịch từ Chi tiết sản phẩm). Không bật vẫn lưu, thông báo nhỏ đổi thành "Đã đặt lúc 21:30. Nhắc giờ đang tắt nên sẽ không có thông báo."
- Muốn bỏ nhắc sau đó: "Bỏ qua" ở Lần uống hôm nay (đã có sẵn).

#### Nơi hiện lịch một lần

```
Lần uống hôm nay                 Thời gian biểu uống
┌──────────────────────────┐     ┌──────────────────────────┐
│ ✓ 08:00 Sản phẩm A       │     │ Mỗi ngày                 │
│ ○ 21:30 Sản phẩm A · 1   │     │ ┌ 08:00               › ┐│
│     viên                 │     │ │ Sản phẩm A · 1 viên    ││
│     Chỉ hôm nay          │     │ └────────────────────────┘│
└──────────────────────────┘     │ Chỉ hôm nay              │
                                 │ ┌ 21:30                  ┐│
Chi tiết sản phẩm, mục Lịch      │ │ Sản phẩm A · 1 viên    ││
┌──────────────────────────┐     │ └────────────────────────┘│
│ Lịch                     │     └──────────────────────────┘
│ ⏱ Mỗi ngày 1 viên lúc  › │
│   08:00                  │
│ 🔔 Chỉ hôm nay: 1 viên   │
│   lúc 21:30              │
│ ＋ Thêm lịch            › │
└──────────────────────────┘
```

- Lịch một lần = lịch bắt đầu hôm nay và hết hiệu lực hết hôm nay. Ở Thời gian biểu và Chi tiết sản phẩm nó **không nằm trong "Mỗi ngày"**, không bấm sửa được (đổi giờ: bỏ rồi đặt lại).
- Lịch hằng ngày vừa thêm hôm nay rồi bỏ cùng ngày cũng chỉ còn hôm nay, nên cũng ghi "Chỉ hôm nay": đúng thực tế.
- Thẻ "Thời gian biểu uống" ở tab Bổ sung chỉ kể các giờ hằng ngày.

#### Thông báo nhắc giờ có "Nhắc sau 30 phút"

```
Đến giờ                                  Bấm "Nhắc sau 30 phút"
┌────────────────────────────────┐      ┌────────────────────────────────┐
│ Đến giờ uống · 21:30           │      │ Sẽ nhắc lại lúc 22:00          │
│ Sản phẩm A  (nếu bật hiện tên) │      └────────────────────────────────┘
│ [Đã uống] [Nhắc sau 30 phút]   │       tự mất sau 5 giây, không kêu
│ [Mở app]                       │
└────────────────────────────────┘
Lúc 22:00, nếu chưa đánh dấu: hiện lại đúng thông báo trên (kêu như lần đầu).
```

- Nút ở mọi thông báo nhắc giờ, kể cả lịch một lần. Bấm: thông báo đổi thành "Sẽ nhắc lại lúc {giờ}", 5 giây sau mất (giống "Đã ghi lần uống"). Không cần mở khóa máy: nút không ghi gì.
- Đến lúc nhắc lại: lịch đã uống hoặc bỏ qua (từ app hay từ thông báo khác) thì không hiện; lịch đã bị sửa, bỏ thì theo lịch mới.
- Nhắc lại tối đa tới **2 giờ sau giờ lịch** (cùng khung 2 giờ của Lần uống hôm nay). Lần nhắc lại nào mà lần kế tiếp sẽ quá khung đó thì không có nút "Nhắc sau 30 phút". Qua khung, thông báo không hiện lại; ở app vẫn đánh dấu bù được.
- Đổi giờ máy hay khởi động lại máy giữa chừng: vẫn nhắc lại nếu chưa quá khung. Máy chưa cho nhắc đúng giờ: có thể trễ vài phút như các nhắc giờ khác.

#### Thông báo sắp hết

```
┌────────────────────────────────┐
│ Có sản phẩm sắp hết            │
│ Mở app để xem kho.             │
└────────────────────────────────┘
```

- "Sắp hết" là định nghĩa đã có ở tab Bổ sung: theo lịch, còn đủ trọn lịch từ 7 ngày trở xuống, hoặc không đủ cho hôm nay. Chỉ sản phẩm có lịch lặp.
- Hiện lúc **9 giờ sáng** ngày sản phẩm bắt đầu sắp hết; đã sắp hết khi app tính thì 9 giờ sáng gần nhất tới. Mỗi sản phẩm một lần mỗi đợt sắp hết (thêm hộp làm hết "Sắp hết" thì lần sau lại báo được). Nhiều sản phẩm cùng lúc: một thông báo. Không nêu tên sản phẩm. Chạm: mở tab Bổ sung.
- Ngày tính theo lịch và số còn ở lần dùng app gần nhất; mỗi lần ghi, sửa, mở app thì tính lại và đặt lại. Nếu bạn bỏ nhiều lần uống mà không mở app, thông báo có thể tới sớm hơn thực tế; mở app xem số thật.
- Tắt khi: nhắc giờ đang tắt, chưa có quyền thông báo, hoặc tắt công tắc riêng.

#### Tôi → Nhắc giờ

```
┌──────────────────────────────────┐
│ ← Nhắc giờ                       │
│ Thông báo nhắc giờ        [ ●  ] │
│ Hiện tên sản phẩm trên           │
│ thông báo                 [  ○ ] │
│ Báo khi sản phẩm sắp hết  [ ●  ] │
│ Một thông báo chung lúc 9 giờ    │
│ sáng, không nêu tên sản phẩm.    │
└──────────────────────────────────┘
```

- Công tắc chỉ hiện khi đã bật nhắc giờ; mặc định bật. Văn bản đồng ý nhắc giờ không đổi (thông báo chung, không có dữ liệu mới).

### Thêm so với đặc tả (duyệt thiết kế là duyệt cả)

- "Hoàn tác" sau "Đặt nhắc"; thông báo "Sẽ nhắc lại lúc …" 5 giây sau "Nhắc sau 30 phút".
- Nhắc lại giới hạn trong 2 giờ sau giờ lịch; có nút ở thông báo của mọi lịch (không riêng lịch một lần).
- Nhóm "Chỉ hôm nay" ở Thời gian biểu và dòng cùng tên ở Chi tiết sản phẩm, Lần uống hôm nay.
- Ngày hết: lịch một lần chỉ tính vào hôm nay như mọi lần chưa đánh dấu (đã uống hay bỏ qua thì không trừ nữa), không tính từ ngày mai. Sản phẩm chỉ có lịch một lần vẫn theo mức dùng trung bình 14 ngày như khi chưa có lịch, không hiện "Đủ tới khi hết lịch".
- Thông báo sắp hết: 9 giờ sáng, một lần mỗi đợt, tính từ lần dùng app gần nhất, công tắc riêng ở Nhắc giờ.

### Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi lần uống, giờ chưa tới | — | "Đặt nhắc" quay như "Lưu" | "Chưa lưu được" như hiện nay; lượng sai: "Nhập lượng lớn hơn 0." | Thẻ báo trước vượt giới hạn |
| Thời gian biểu, Chi tiết sản phẩm | Không có lịch một lần: không có nhóm, không có dòng | Như hiện nay | Như hiện nay | Như hiện nay |
| Thông báo nhắc giờ | — | — | Hoãn không đặt được (máy chặn báo thức): thông báo giữ nguyên, không đổi | — |
| Nhắc giờ, công tắc sắp hết | Nhắc giờ tắt: không có công tắc | Công tắc khóa trong lúc ghi | "Chưa lưu được" như hiện nay | — |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút lưu khi giờ chưa tới | Đặt nhắc |
| Lời báo dưới ô giờ | Chưa tới giờ này. Lưu thì app nhắc bạn lúc {giờ} hôm nay; chưa ghi vào nhật ký, kho hay lượng chất đã nạp. |
| Thông báo nhỏ | Đã đặt nhắc lúc {giờ} · Đã đặt lúc {giờ}. Nhắc giờ đang tắt nên sẽ không có thông báo. · Hoàn tác |
| Nhóm, nhãn dòng | Chỉ hôm nay |
| Dòng ở Chi tiết sản phẩm | Chỉ hôm nay: {lượng} {đơn vị} lúc {giờ} |
| Nút trên thông báo | Đã uống · Nhắc sau 30 phút · Mở app |
| Thông báo hoãn | Sẽ nhắc lại lúc {giờ} |
| Thông báo sắp hết | Có sản phẩm sắp hết / Mở app để xem kho. |
| Kênh thông báo (cài đặt máy) | Kho sắp hết · Thông báo chung khi có sản phẩm sắp hết |
| Công tắc | Báo khi sản phẩm sắp hết / Một thông báo chung lúc 9 giờ sáng, không nêu tên sản phẩm. |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ nhắc việc người dùng tự đặt và nói kho sắp hết, không khuyên uống hay mua; thông báo không nêu tên chất, tên sản phẩm chỉ hiện khi người dùng đã bật.
- [x] Ẩn số calo: không màn nào ở đợt 2 hiện calo.
- [x] Tối đa 3 lần chạm: "Đặt nhắc" nằm trong màn Ghi lần uống đã có, không thêm chạm nào so với ghi một lần uống có chọn giờ; hoãn: 1 chạm trên thông báo.
- [x] Cỡ chữ 200%, vùng chạm 48 dp: lời báo xuống dòng được, nút thông báo do hệ điều hành vẽ; trạng thái "Chỉ hôm nay" có chữ, không chỉ màu hay biểu tượng.
- [x] Không quảng cáo, kể cả trong thông báo.

## Đợt 3. Lịch uống theo thứ, một lần ngày khác, không giờ cố định, dời

Trạng thái đợt 3: Nháp (chờ chủ dự án duyệt)

Ví dụ trong tài liệu: hôm nay thứ hai 07/12, "Sản phẩm A" 1 viên, "Sản phẩm B" 2 viên.

Kèm mục 118 của [docs/status.md](../status.md), phương án A (chủ dự án chọn 06/12/2026): chuyển dòng "Sửa thành phần" ở Chi tiết sản phẩm xuống mục Quản lý (xem cuối tài liệu này).

### Luồng người dùng

```mermaid
flowchart LR
  P[Chi tiết sản phẩm: Đặt lịch, chạm một dòng lịch] --> E[Đặt lịch, Sửa lịch]
  T[Thời gian biểu: Thêm giờ, chạm một thẻ] --> S[Thêm giờ uống, Sửa giờ]
  E -->|Lưu, vượt giới hạn| W[Bảng Lịch này vượt giới hạn an toàn, có ghi ngày]
  S -->|Lưu, vượt giới hạn| W
  L[Lần uống hôm nay] -->|Dời…| D[Bảng Dời lần uống]
  D --> L
  L -->|Đã uống, lịch không giờ| L2[Ghi theo giờ hiện tại]
```

### Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Đặt lịch, Sửa lịch (một sản phẩm) | Thêm khối "Lặp lại" (Mỗi ngày, Theo thứ, Một lần), ngày bắt đầu và kết thúc, "Không có giờ cố định" | Chi tiết sản phẩm | Chi tiết sản phẩm |
| Thêm giờ uống, Sửa giờ (nhiều sản phẩm) | Thêm khối "Lặp lại" như trên; lượng từng sản phẩm như cũ | Thời gian biểu | Thời gian biểu |
| Thời gian biểu uống | Thêm nhóm "Theo thứ", "Không giờ cố định", "Sắp tới" | Như cũ | Như cũ |
| Lần uống hôm nay | Chỉ hiện lịch có hiệu lực hôm nay theo thứ; nhóm "Không giờ cố định"; nút "Dời…" | Như cũ | Như cũ |
| Bảng Dời lần uống (mới) | Đổi ngày giờ của riêng một lần | Lần uống hôm nay | Lần uống hôm nay |
| Bảng Lịch này vượt giới hạn an toàn | Ghi các thứ hay ngày bị vượt | Hai màn đặt lịch | Như cũ |
| Hôm nay, thẻ lần uống | Còn lịch không giờ thì có thẻ riêng | Như cũ | Lần uống hôm nay |
| Chi tiết sản phẩm | Dòng lịch ghi kiểu lặp; "Sửa thành phần" xuống Quản lý | Như cũ | Như cũ |
| Thông báo nhắc giờ | Chỉ nhắc vào ngày có lịch; lịch không giờ nhắc lúc giờ đã chọn nếu chưa uống | Chuông | Như cũ |

### Wireframe

#### Đặt lịch, Sửa lịch (một sản phẩm)

```
┌──────────────────────────────────┐
│ ✕ Đặt lịch                   Lưu │
├──────────────────────────────────┤
│ Sản phẩm A                       │
│ Lặp lại                          │
│ ( Mỗi ngày )(Theo thứ)(Một lần)  │
│ [T2][T3][T4][T5][T6][T7][CN]     │  ← chỉ khi Theo thứ
│ 📅 Ngày        thứ ba 08/12    › │  ← chỉ khi Một lần
│ 📅 Bắt đầu     hôm nay         › │  ← Mỗi ngày, Theo thứ; chỉ khi thêm
│ 📅 Kết thúc    Không có        › │  ← Mỗi ngày, Theo thứ
│ ⏱ Giờ uống     07:00           › │
│ [Sáng 07:00][Trưa 12:00][Tối …]  │
│ ☐ Không có giờ cố định           │
│ Lượng mỗi lần ┌────────── viên ┐ │
│               │ 1              │ │
│ ⓘ Lưu ý lịch …                   │
│ 🗑 Xóa lịch này                   │  ← chỉ khi sửa
└──────────────────────────────────┘
```

- Chọn **Theo thứ**: hiện 7 ô chọn nhiều, phải có ít nhất một. Chọn đủ 7 thứ thì thành "Mỗi ngày". Tóm tắt ở mọi nơi: "Thứ 2, 4, 6" · "Thứ 7, Chủ nhật" · "Mỗi ngày".
- Chọn **Một lần**: chọn ngày từ hôm nay trở đi (tối đa 1 năm). Ngày hôm nay mà giờ đã qua: "Giờ này đã qua. Chọn giờ sau hoặc ngày khác." Không có Bắt đầu, Kết thúc.
- **Bắt đầu** mặc định hôm nay, chọn được ngày sau. **Kết thúc** (không bắt buộc) là "đến hết ngày", không trước ngày bắt đầu; tới ngày đó lịch tự hết, không nhắc nữa. Khi sửa lịch đang chạy thì không có Bắt đầu: thay đổi áp dụng từ hôm nay (từ ngày mai nếu hôm nay đã đánh dấu), như hiện nay; lịch cũ giữ cho các ngày trước.
- Tích **Không có giờ cố định**: ẩn ô giờ và các nút bữa; hiện thêm "Nhắc nếu chưa uống lúc {giờ}" (tắt mặc định, bật thì chọn giờ). Lịch này nằm trong danh sách của ngày, đánh dấu lúc nào cũng được.
- Lịch chưa tới ngày bắt đầu (Sắp tới) sửa thẳng, không giữ bản cũ.
- Đóng khi đã đổi: hỏi "Bỏ thay đổi?". Lưu: cảnh báo giới hạn như đợt 1.

#### Thêm giờ uống, Sửa giờ (nhiều sản phẩm)

- Phía trên danh sách sản phẩm có cùng khối "Lặp lại", "Kết thúc", "Không có giờ cố định" như trên. Các sản phẩm đã tích dùng chung kiểu lặp và giờ; mỗi sản phẩm một lượng như đợt 1.
- Một giờ ở Thời gian biểu là các lịch **cùng kiểu lặp, cùng thứ, cùng giờ, cùng ngày bắt đầu và kết thúc**. Sửa giờ đổi cả nhóm; bỏ tích một sản phẩm thì chỉ lịch đó kết thúc.
- Đang có lịch "Mỗi ngày" lúc 07:00 và đặt thêm "Theo thứ 2, 4, 6" lúc 07:00: hai nhóm riêng, không gộp; dòng báo "Giờ 07:00 đã có lịch; lưu thì gộp chung." chỉ khi cùng kiểu lặp.

#### Thời gian biểu uống

```
│ Mỗi ngày                         │
│ ┌ 08:00                       ›  ┐│
│ │ Sản phẩm A · 1 viên            ││
│ └────────────────────────────────┘│
│ Theo thứ                         │
│ ┌ 07:00                       ›  ┐│
│ │ Thứ 2, 4, 6                    ││
│ │ Sản phẩm B · 2 viên            ││
│ └────────────────────────────────┘│
│ Không giờ cố định                │
│ ┌ Trong ngày                  ›  ┐│
│ │ Mỗi ngày                       ││
│ │ Sản phẩm C · 1 gói             ││
│ │ Nhắc lúc 20:00 nếu chưa uống   ││
│ └────────────────────────────────┘│
│ Chỉ hôm nay                      │
│ Sắp tới                          │
│ ┌ thứ ba 08/12 · 09:00        ›  ┐│
│ │ Sản phẩm A · 1 viên            ││
│ └────────────────────────────────┘│
│ Đang tạm dừng                    │
```

- Thứ tự nhóm: Mỗi ngày, Theo thứ, Không giờ cố định, Chỉ hôm nay, Sắp tới, Đang tạm dừng. Nhóm không có lịch thì không hiện.
- Thẻ lịch có ngày kết thúc ghi thêm dòng nhỏ "Đến hết 31/12". "Chỉ hôm nay" như đợt 2.
- "Thêm giờ" mở màn Thêm giờ uống với "Lặp lại" mặc định Mỗi ngày.
- Thẻ cảnh báo trên cùng và lưu ý theo lịch xét **hôm nay**, đúng thứ: lịch không có hôm nay thì không tính.
- Lịch Theo thứ và Không giờ cố định tạm dừng được như lịch hằng ngày; uống lại giữ nguyên thứ, giờ và ngày kết thúc.

#### Lần uống hôm nay

```
┌──────────────────────────────────┐
│ ← Lần uống hôm nay           ▦   │
│ Trong ngày                       │
│ ○ Sản phẩm C · 1 gói             │
│   Nhắc lúc 20:00 nếu chưa uống   │
│   [Đã uống] [Bỏ qua]             │
│ 07:00                            │
│ ○ Sản phẩm B · 2 viên            │
│   [Đã uống] [Bỏ qua] [Dời…]      │
└──────────────────────────────────┘
```

- Chỉ hiện lần của lịch có hiệu lực hôm nay và trúng thứ hôm nay. Nhóm "Trong ngày" (lịch không giờ) đứng đầu danh sách, không dính khung giờ: lúc nào cũng "Đã uống" được, ghi theo giờ bấm; sửa giờ qua "Sửa" như các lần khác.
- "Dời…" có ở lần có giờ chưa đánh dấu của hôm nay (kể cả đã quá giờ); lần đã đánh dấu thì không.
- Lần đã dời: dòng mờ "Đã dời sang thứ ba 08/12 lúc 09:00" kèm "Hủy dời".

#### Bảng Dời lần uống

```
┌──────────────────────────────────┐
│ Dời lần 07:00                    │
│ Sản phẩm B · 2 viên              │
│ (●) Hôm nay, giờ khác            │
│ ( ) Ngày khác                    │
│ 📅 Ngày        thứ ba 08/12    › │  ← chỉ khi Ngày khác
│ ⏱ Giờ          09:00           › │
│ Chỉ lần này đổi; lịch giữ nguyên.│
│ [             Dời              ] │
└──────────────────────────────────┘
```

- "Hôm nay, giờ khác": giờ phải chưa tới. "Ngày khác": từ ngày mai tới 1 năm. Giờ mặc định là giờ cũ của lần đó.
- Lưu: lần gốc ghi "Đã dời sang …" (không ghi nhật ký, không trừ kho); ở ngày giờ mới có một lần một lần với đúng lượng; hôm nay thì hiện "Chỉ hôm nay", ngày khác hiện ở "Sắp tới". Thông báo nhỏ "Đã dời sang thứ ba 08/12 lúc 09:00" kèm "Hoàn tác". Lịch lặp giữ nguyên các ngày sau.
- Cảnh báo giới hạn xét ngày mới: lần dời vào ngày đã có lịch khác có thể vượt, hiện bảng "Lịch này vượt giới hạn an toàn" với nút "Vẫn dời".
- "Hủy dời": trả lần gốc về chưa đánh dấu, bỏ lần một lần vừa tạo; chỉ khi lần gốc còn là hôm nay hay chưa qua và lần mới chưa đánh dấu.

#### Bảng "Lịch này vượt giới hạn an toàn" có ghi ngày

```
│ ⚠ Magie theo lịch: 426 mg/ngày   │
│   Vào: thứ 2, thứ 4              │
│   Giới hạn: 350/ngày · Vượt: 76  │
```

- Xét từng thứ có lịch trong hiệu lực mới (và ngày của lịch Sắp tới), gom các ngày cùng kết quả vào một dòng "Vào: …". Lịch mọi ngày thì không có dòng "Vào".

#### Hôm nay, thẻ lần uống

- Còn lần có giờ chưa đánh dấu: thẻ như hiện nay. Chỉ còn lịch không giờ chưa đánh dấu: thẻ "Lần uống trong ngày / {n} sản phẩm chưa uống", chạm mở Lần uống hôm nay, không có nút "Uống sớm?".

#### Chi tiết sản phẩm: mục Lịch và mục 118 (phương án A)

```
│ Thành phần mỗi khẩu phần (19)    │
│ Vitamin B1 …            0,57 mg  │
│ …                                │   ← chỉ xem, không còn dòng sửa
│ Lịch                             │
│ ⏱ Thứ 2, 4, 6: 2 viên lúc 07:00 ›│
│ ⏱ Trong ngày: 1 gói            › │
│ ⏱ thứ ba 08/12: 1 viên lúc 09:00›│
│ ＋ Thêm lịch                    › │
│ Quản lý                          │
│ ✎ Sửa thông tin sản phẩm       › │
│ ✎ Sửa thành phần               › │   ← chuyển từ giữa màn xuống đây
│ 🗄 Lưu trữ sản phẩm               │
```

- Dòng lịch ghi kiểu lặp: "Mỗi ngày", "Thứ 2, 4, 6", "Trong ngày" (không giờ), "{thứ ngày}" (một lần ngày sau), "Chỉ hôm nay"; lịch có ngày kết thúc thêm "Đến hết 31/12". Chạm sửa được mọi dòng chưa kết thúc.
- "Sửa thành phần" mở đúng màn hiện có; không đổi gì khác. Mục 118 phương án B (gộp hai màn) vẫn để sau.

### Thêm so với đặc tả (duyệt thiết kế là duyệt cả)

- Cách lưu "Dời": lần gốc ghi đã dời và tạo một lịch một lần mới ở ngày giờ đích; "Hủy dời" bỏ lịch đó. Thêm một cột đánh dấu nơi dời tới ở bảng lần theo lịch.
- Đổi lược đồ (nâng từ bản 5): `schedules` thêm `weekdays` (mặt nạ 7 thứ, dữ liệu cũ là cả 7), `anytime` (không giờ cố định), `remind` (có nhắc giờ hay không; dữ liệu cũ là có). Lịch Một lần là lịch hiệu lực đúng một ngày như đợt 2, nay bắt đầu ở ngày sắp tới được.
- "Không giờ cố định" mặc định không nhắc; bật thì nhắc đúng giờ chọn nếu chưa đánh dấu, thông báo giống các lần nhắc khác.
- Lịch Sắp tới sửa thẳng không giữ bản cũ; lịch đang chạy sửa như hiện nay.
- "Dời" chỉ cho lần của hôm nay; Dời lần ngày khác và dời hàng loạt để sau.
- Chọn đủ 7 thứ tự thành "Mỗi ngày".

### Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Đặt lịch, Sửa lịch, Thêm giờ, Sửa giờ | Theo thứ chưa chọn thứ: "Chọn ít nhất một thứ." và "Lưu" tắt | "Lưu" quay | "Lượng phải lớn hơn 0."; ngày kết thúc trước ngày bắt đầu: "Ngày kết thúc phải sau ngày bắt đầu."; lưu lỗi: "Chưa lưu được" như hiện nay | Bảng vượt giới hạn có ngày |
| Thời gian biểu | Như đợt 1 | Như đợt 1 | Như đợt 1 | Thẻ vượt giới hạn hôm nay |
| Lần uống hôm nay | Hôm nay không có lịch (không trúng thứ): "Hôm nay không có lần uống theo lịch." | Nút quay | "Chưa lưu được. Thử lại" như hiện nay | — |
| Bảng Dời | — | "Dời" quay | "Giờ này đã qua." (hôm nay); lưu lỗi: "Chưa lưu được" | Bảng vượt giới hạn, nút "Vẫn dời" |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Khối lặp lại | Lặp lại · Mỗi ngày · Theo thứ · Một lần |
| Ô thứ | T2 · T3 · T4 · T5 · T6 · T7 · CN |
| Tóm tắt thứ | Thứ 2, 4, 6 · Thứ 7, Chủ nhật · Mỗi ngày |
| Ô ngày | Ngày · Bắt đầu · Kết thúc · Không có · Đến hết {ngày} |
| Không giờ cố định | Không có giờ cố định · Nhắc nếu chưa uống lúc {giờ} · Nhắc lúc {giờ} nếu chưa uống |
| Nhóm ở Thời gian biểu | Mỗi ngày · Theo thứ · Không giờ cố định · Chỉ hôm nay · Sắp tới · Đang tạm dừng |
| Thẻ không giờ | Trong ngày |
| Lần uống hôm nay | Trong ngày · Dời… · Đã dời sang {thứ ngày} lúc {giờ} · Hủy dời · Hôm nay không có lần uống theo lịch. |
| Bảng Dời | Dời lần {giờ} · Hôm nay, giờ khác · Ngày khác · Ngày · Giờ · Chỉ lần này đổi; lịch giữ nguyên. · Dời · Vẫn dời |
| Thông báo nhỏ | Đã dời sang {thứ ngày} lúc {giờ} · Hoàn tác |
| Lỗi | Chọn ít nhất một thứ. · Ngày kết thúc phải sau ngày bắt đầu. · Giờ này đã qua. Chọn giờ sau hoặc ngày khác. |
| Bảng vượt giới hạn | Vào: {các thứ hoặc ngày} |
| Thẻ ở Hôm nay | Lần uống trong ngày / {n} sản phẩm chưa uống |
| Chi tiết sản phẩm | Dòng lịch: {kiểu lặp}: {lượng} {đơn vị} lúc {giờ} · Trong ngày: {lượng} {đơn vị} · Đến hết {ngày}; mục Quản lý: Sửa thông tin sản phẩm · Sửa thành phần · Lưu trữ sản phẩm |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ xếp lịch theo lựa chọn của người dùng, không gợi ý ngày hay giờ uống; "Dời" không phán xét.
- [x] Ẩn số calo: không màn nào ở đợt 3 hiện calo.
- [x] Thao tác chính (đánh dấu đã uống) không đổi; lập lịch không phải ghi nhật ký; lịch không giờ vẫn một chạm.
- [x] Cỡ chữ 200%, vùng chạm 48 dp: 7 ô thứ xếp hàng khi đủ chỗ, không thì xuống dòng; ô thứ có chữ, không chỉ màu; trạng thái dời và hết hạn có chữ.
- [x] Không quảng cáo.
