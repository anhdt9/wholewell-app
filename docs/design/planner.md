# Thiết kế UX: Lịch kế hoạch

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt; mỗi đợt duyệt riêng, đợt chưa duyệt ghi rõ ở mục của nó -->
Đặc tả: [docs/specs/planner.md](../specs/planner.md)

> **Đổi 11/12/2026 (chủ dự án quyết):** bỏ công tắc "Hiện tên sản phẩm trên thông báo". Thông báo nhắc uống bổ sung luôn kèm tên sản phẩm (không tên chất, không liều lượng), thông báo "Có sản phẩm sắp hết" luôn nêu tên và số còn lại. Giá trị cũ của công tắc (`reminder_show_details`) vẫn lưu trong CSDL và bản sao lưu nhưng app không đọc nữa. Phần dưới giữ để tra lịch sử.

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
│ │ ──────────────────────────── │ │
│ │ ◌ 2 lần chưa đánh dấu      › │ │  ← cùng thẻ lịch uống (chủ dự án 21/12/2026), nền và biểu tượng hổ phách để dễ thấy (02/01/2027)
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
│   1 hộp · Chạm để xem / thêm hộp │
│ …                                │
│ Lịch                             │
│ ⏱ Mỗi ngày 4 viên lúc 20:00    › │
│ ◌ 2 lần chưa đánh dấu          › │  ← nền và biểu tượng hổ phách (02/01/2027)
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
- Lịch không giờ cố định (bổ sung 17/12/2026): nhóm này hiện ở mọi giờ trong ngày, chữ "trong ngày" thế chỗ giờ: "Lần trong ngày theo lịch", "Lịch trong ngày vẫn chưa đánh dấu", ghi nhanh báo "Đã ghi {tên}, tính cho lần trong ngày".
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
| Đủ vài ngày, còn lẻ | Đủ đến hết 13/12 | Đủ uống đến hết 13/12 (số lẻ của ngày 14/12 không hiện, chủ dự án bỏ 20/12/2026) |
| Vừa khít | Đủ đến hết 14/12 | Đủ uống đến hết 14/12 |
| Chỉ đủ hôm nay | Đủ đến hết hôm nay | Đủ uống đến hết hôm nay |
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
- Lịch đổi áp dụng từ ngày mai vẫn ghi "Từ ngày mai" như hiện nay; chỉ lịch có quãng nghỉ mới ghi "Tạm dừng". Lịch mới đặt cho ngày sau ghi "Bắt đầu từ {ngày}" ([schedule-start-later](schedule-start-later.md), 17/12/2026).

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
| Thẻ cảnh báo (chỉ ở đầu Lần uống hôm nay, 06/12/2026; Thời gian biểu không có thẻ này) | Lịch hôm nay vượt giới hạn an toàn; cách bày theo [ul-card-unify](ul-card-unify.md) (16/12/2026): mỗi chất một dòng "{chất} · {lượng}" và "Giới hạn {ul} {đơn vị}/ngày · vượt {mức} {đơn vị} ({%}%)"; chạm một chất mở bảng đầy đủ |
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
| Nhắc giờ, công tắc sắp hết | Nhắc giờ tắt: không có công tắc | Đang ghi: chạm thêm thì bỏ qua, công tắc không mờ đi (chủ dự án báo nháy 10/12/2026) | "Chưa lưu được" như hiện nay | — |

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
| Thông báo sắp hết | Có sản phẩm sắp hết / mỗi sản phẩm một dòng "{tên}: còn {số} {đơn vị}" (số dự kiến sáng ngày báo; chủ dự án yêu cầu 08/12/2026); tắt "Hiện tên sản phẩm trên thông báo" thì "Mở app để xem kho." |
| Kênh thông báo (cài đặt máy) | Kho sắp hết · Thông báo chung khi có sản phẩm sắp hết |
| Công tắc | Báo khi sản phẩm sắp hết / Một thông báo chung lúc 9 giờ sáng, không nêu tên sản phẩm. |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ nhắc việc người dùng tự đặt và nói kho sắp hết, không khuyên uống hay mua; thông báo không nêu tên chất, tên sản phẩm chỉ hiện khi người dùng đã bật.
- [x] Ẩn số calo: không màn nào ở đợt 2 hiện calo.
- [x] Tối đa 3 lần chạm: "Đặt nhắc" nằm trong màn Ghi lần uống đã có, không thêm chạm nào so với ghi một lần uống có chọn giờ; hoãn: 1 chạm trên thông báo.
- [x] Cỡ chữ 200%, vùng chạm 48 dp: lời báo xuống dòng được, nút thông báo do hệ điều hành vẽ; trạng thái "Chỉ hôm nay" có chữ, không chỉ màu hay biểu tượng.
- [x] Không quảng cáo, kể cả trong thông báo.

## Đợt 3. Lịch uống theo thứ, ngày kết thúc, không giờ cố định

Trạng thái đợt 3: Đã duyệt (chủ dự án 06/12/2026)

Ví dụ trong tài liệu: hôm nay thứ hai 07/12, "Sản phẩm A" 1 viên, "Sản phẩm B" 2 viên, "Sản phẩm C" 1 gói.

Bản thu gọn (chủ dự án chọn 06/12/2026). **Đã bỏ, không làm ở đợt nào:** "Dời" một lần, lịch "Một lần" ở ngày khác. (Mở rộng màn "Thêm giờ" cho kiểu lặp Theo thứ: ban đầu bỏ, chủ dự án yêu cầu làm lại 07/12/2026, xem [thiết kế](slot-weekly.md).) Kèm mục 118 của [docs/status.md](../status.md), phương án A: chuyển "Sửa thành phần" xuống mục Quản lý.

### Luồng người dùng

```mermaid
flowchart LR
  P[Chi tiết sản phẩm: Đặt lịch, chạm một dòng lịch] --> E[Đặt lịch, Sửa lịch]
  T[Thời gian biểu: chạm một dòng sản phẩm ở Theo thứ hay Không giờ cố định] --> E
  E -->|Lưu, vượt giới hạn| W[Bảng Lịch này vượt giới hạn an toàn, có ghi thứ]
  W -->|Vẫn lưu| P
  L[Lần uống hôm nay] -->|Đã uống, lịch không giờ| L2[Ghi theo giờ hiện tại]
```

### Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Đặt lịch, Sửa lịch | Thêm "Lặp lại" (Mỗi ngày, Theo thứ), ngày bắt đầu và kết thúc, "Không có giờ cố định" | Chi tiết sản phẩm, Thời gian biểu | Màn vừa mở nó |
| Thời gian biểu uống | Thêm nhóm "Theo thứ", "Không giờ cố định"; dòng lịch có ngày kết thúc ghi "Đến hết …" | Như cũ | Như cũ |
| Lần uống hôm nay | Chỉ hiện lịch có hiệu lực hôm nay, trúng thứ; nhóm "Trong ngày" cho lịch không giờ | Như cũ | Như cũ |
| Bảng Lịch này vượt giới hạn an toàn | Ghi các thứ bị vượt | Màn đặt lịch | Như cũ |
| Hôm nay, thẻ lần uống | Chỉ còn lịch không giờ chưa uống thì có thẻ riêng | Như cũ | Lần uống hôm nay |
| Chi tiết sản phẩm | Dòng lịch ghi kiểu lặp; "Sửa thành phần" xuống Quản lý | Như cũ | Như cũ |
| Thông báo nhắc giờ | Chỉ nhắc vào ngày trúng thứ; lịch không giờ nhắc ở giờ đã chọn nếu chưa uống | Chuông | Như cũ |

### Wireframe

#### Đặt lịch, Sửa lịch

```
┌──────────────────────────────────┐
│ ✕ Đặt lịch                   Lưu │
├──────────────────────────────────┤
│ Sản phẩm A                       │
│ Lặp lại                          │
│ ( Mỗi ngày )( Theo thứ )         │
│ [T2][T3][T4][T5][T6][T7][CN]     │  ← chỉ khi Theo thứ
│ 📅 Bắt đầu     hôm nay         › │  ← chỉ khi thêm
│ 📅 Kết thúc    Không có        › │
│ ⏱ Giờ uống     07:00           › │
│ [Sáng 07:00][Trưa 12:00][Tối …]  │
│ ☐ Không có giờ cố định           │
│ Lượng mỗi lần ┌────────── viên ┐ │
│               │ 1              │ │
│ ⓘ Lưu ý lịch …                   │
│ 🗑 Xóa lịch này                   │  ← chỉ khi sửa
└──────────────────────────────────┘
```

- **Theo thứ:** 7 ô chọn nhiều, phải chọn ít nhất một; chọn đủ 7 thì thành "Mỗi ngày". Tóm tắt ở mọi nơi: "Thứ 2, 4, 6" · "Thứ 7, Chủ nhật" · "Mỗi ngày".
- **Bắt đầu** mặc định hôm nay, chọn được ngày sau. **Kết thúc** (không bắt buộc) là "đến hết ngày", không trước ngày bắt đầu; tới ngày đó lịch tự hết, không nhắc nữa. Khi sửa lịch đang chạy thì không có Bắt đầu: thay đổi áp dụng từ hôm nay (từ ngày mai nếu hôm nay đã đánh dấu), như hiện nay; lịch cũ giữ cho các ngày trước.
- Tích **Không có giờ cố định**: ẩn ô giờ và các nút bữa; hiện thêm công tắc "Nhắc nếu chưa uống lúc {giờ}" (tắt mặc định; bật thì chọn giờ). Lịch này nằm trong danh sách của ngày, đánh dấu lúc nào cũng được.
- Đóng khi đã đổi: hỏi "Bỏ thay đổi?". Lưu: cảnh báo giới hạn như đợt 1.
- Màn "Thêm giờ", "Sửa giờ" (đợt 1) chỉ làm việc với lịch có giờ, không có ngày kết thúc. Từ 07/12/2026 có thêm khối "Lặp lại" (Mỗi ngày, Theo thứ) như màn này, xem [thiết kế](slot-weekly.md); "Không giờ cố định" và ngày kết thúc vẫn sửa ở màn Đặt lịch của sản phẩm.

#### Thời gian biểu uống

```
│ Mỗi ngày                         │
│ ┌ 08:00                       ›  ┐│
│ │ Sản phẩm A · 1 viên            ││
│ └────────────────────────────────┘│
│ Theo thứ                         │
│ ┌ 07:00 · Thứ 2, 4, 6            ┐│
│ │ Sản phẩm B · 2 viên          › ││
│ │ Đến hết 31/12                  ││
│ └────────────────────────────────┘│
│ Không giờ cố định                │
│ ┌ Trong ngày · Mỗi ngày          ┐│
│ │ Sản phẩm C · 1 gói           › ││
│ │ Nhắc lúc 20:00 nếu chưa uống   ││
│ └────────────────────────────────┘│
│ Chỉ hôm nay                      │
│ Đang tạm dừng                    │
```

- Thứ tự nhóm: Mỗi ngày, Theo thứ, Không giờ cố định, Chỉ hôm nay, Đang tạm dừng. Nhóm không có lịch thì không hiện.
- Nhóm "Mỗi ngày" như đợt 1 (thẻ mỗi giờ chạm mở Sửa giờ). Ở hai nhóm mới, **chạm một dòng sản phẩm** mở Sửa lịch của lịch đó (mỗi dòng một lịch). (Từ 07/12/2026 thẻ Theo thứ đổi: chạm cả thẻ mở Sửa giờ, cùng bố cục thẻ Mỗi ngày; chỉ nhóm Không giờ cố định còn chạm từng dòng, xem [thiết kế](slot-weekly.md).) Lịch hằng ngày có ngày kết thúc cũng nằm ở "Mỗi ngày" nhưng sửa từ dòng, ghi "Đến hết {ngày}".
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
│   [Đã uống] [Bỏ qua]             │
└──────────────────────────────────┘
```

- Chỉ hiện lần của lịch có hiệu lực hôm nay và trúng thứ hôm nay. Nhóm "Trong ngày" (lịch không giờ) đứng đầu danh sách, không dính khung giờ: lúc nào cũng "Đã uống" được, ghi theo giờ bấm; sửa giờ qua "Sửa" như các lần khác.

#### Bảng "Lịch này vượt giới hạn an toàn" có ghi thứ

```
│ ⚠ Magie theo lịch: 426 mg/ngày   │
│   Vào: thứ 2, thứ 4              │
│   Giới hạn: 350/ngày · Vượt: 76  │
```

- Xét từng thứ có lịch trong hiệu lực mới, gom các thứ cùng kết quả vào một dòng "Vào: …". Lịch mọi ngày thì không có dòng "Vào".

#### Hôm nay, thẻ lần uống

- Còn lần có giờ chưa đánh dấu: thẻ như hiện nay. Chỉ còn lịch không giờ chưa đánh dấu: thẻ "Lần uống trong ngày / {n} sản phẩm chưa uống", chạm mở Lần uống hôm nay, không có nút "Uống sớm?".

#### Chi tiết sản phẩm: mục Lịch và mục 118 (phương án A)

Cập nhật 06/12/2026 (chủ dự án): mục Lịch nằm trên Kho, và "Thành phần mỗi khẩu phần" thu gọn được như hai mục nhãn; thứ tự đầy đủ ở [ui-dong-bo](ui-dong-bo.md), mục Sản phẩm. Khung dưới đây chỉ minh họa mục Lịch và Quản lý.

```
│ Thành phần mỗi khẩu phần (19)    │
│ Vitamin B1 …            0,57 mg  │
│ …                                │   ← chỉ xem, không còn dòng sửa
│ Lịch                             │
│ ⏱ Mỗi ngày 1 viên lúc 07:00    › │
│ ⏱ Thứ 2, 4, 6: 2 viên lúc 07:00› │
│   Đến hết 31/12                  │
│ ⏱ Trong ngày: 1 gói            › │
│ ＋ Thêm lịch                    › │
│ Quản lý                          │
│ ✎ Sửa thông tin sản phẩm       › │
│ ✎ Sửa thành phần               › │   ← chuyển từ giữa màn xuống đây
│ 🗄 Lưu trữ sản phẩm               │
```

- Dòng lịch ghi kiểu lặp: "Mỗi ngày", "Thứ 2, 4, 6", "Trong ngày" (không giờ), "Chỉ hôm nay"; lịch có ngày kết thúc thêm dòng "Đến hết {ngày}". Chạm sửa được mọi dòng chưa kết thúc.
- "Sửa thành phần" mở đúng màn hiện có; không đổi gì khác. Mục 118 phương án B (gộp hai màn) không làm ở đợt này; đã gộp thành "Sửa sản phẩm" ngày 01/01/2027 ([dung-nhu-nhan](dung-nhu-nhan.md)).

### Thêm so với đặc tả (duyệt thiết kế là duyệt cả)

- Đổi lược đồ (nâng từ bản 5): `schedules` thêm `weekdays` (mặt nạ 7 thứ, dữ liệu cũ là cả 7), `anytime` (không giờ cố định), `remind` (có nhắc giờ hay không; dữ liệu cũ là có). Cột thêm có giá trị mặc định nên lịch và bản sao lưu cũ giữ nguyên nghĩa.
- "Không giờ cố định" mặc định không nhắc; bật thì nhắc đúng giờ chọn nếu chưa đánh dấu, thông báo giống các lần nhắc khác.
- Màn Thêm giờ (nhiều sản phẩm) giữ lịch hằng ngày; kiểu lặp chỉ chọn ở màn đặt lịch từng sản phẩm.
- Chọn đủ 7 thứ tự thành "Mỗi ngày".

### Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Đặt lịch, Sửa lịch | Theo thứ chưa chọn thứ: "Chọn ít nhất một thứ." và "Lưu" tắt | "Lưu" quay | "Lượng phải lớn hơn 0."; kết thúc trước bắt đầu: "Ngày kết thúc phải sau ngày bắt đầu."; theo thứ mà khoảng ngày không có thứ nào đã chọn (dưới ô Kết thúc, không lưu): "Không có {thứ} trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.", chọn nhiều thứ thì "Không có thứ nào đã chọn trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc." (rà soát luồng 21/12/2026, mục 5); lưu lỗi: "Chưa lưu được" như hiện nay | Bảng vượt giới hạn có thứ |
| Thời gian biểu | Như đợt 1 | Như đợt 1 | Như đợt 1 | Thẻ vượt giới hạn hôm nay |
| Lần uống hôm nay | Hôm nay có lịch nhưng không trúng thứ nào: "Hôm nay không có lần uống theo lịch." | Nút quay | "Chưa lưu được. Thử lại" như hiện nay | — |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Khối lặp lại | Lặp lại · Mỗi ngày · Theo thứ |
| Ô thứ | T2 · T3 · T4 · T5 · T6 · T7 · CN |
| Tóm tắt thứ | Thứ 2, 4, 6 · Thứ 7, Chủ nhật · Mỗi ngày |
| Ô ngày | Bắt đầu · Kết thúc · Không có · Đến hết {ngày} |
| Không giờ cố định | Không có giờ cố định · Nhắc nếu chưa uống lúc {giờ} · Nhắc lúc {giờ} nếu chưa uống |
| Nhóm ở Thời gian biểu | Mỗi ngày · Theo thứ · Không giờ cố định · Chỉ hôm nay · Đang tạm dừng |
| Thẻ không giờ | Trong ngày |
| Lần uống hôm nay | Trong ngày · Hôm nay không có lần uống theo lịch. |
| Lỗi | Chọn ít nhất một thứ. · Ngày kết thúc phải sau ngày bắt đầu. · Không có {thứ} trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc. · Không có thứ nào đã chọn trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc. |
| Bảng vượt giới hạn | Vào: {các thứ} |
| Thẻ ở Hôm nay | Lần uống trong ngày / {n} sản phẩm chưa uống |
| Chi tiết sản phẩm | Dòng lịch: {kiểu lặp}: {lượng} {đơn vị} lúc {giờ} · Trong ngày: {lượng} {đơn vị} · Đến hết {ngày}; mục Quản lý: Sửa thông tin sản phẩm · Sửa thành phần · Lưu trữ sản phẩm |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ xếp lịch theo lựa chọn của người dùng, không gợi ý ngày hay giờ uống.
- [x] Ẩn số calo: không màn nào ở đợt 3 hiện calo.
- [x] Thao tác chính (đánh dấu đã uống) không đổi; lập lịch không phải ghi nhật ký; lịch không giờ vẫn một chạm.
- [x] Cỡ chữ 200%, vùng chạm 48 dp: 7 ô thứ xếp hàng khi đủ chỗ, không thì xuống dòng; ô thứ có chữ, không chỉ màu.
- [x] Không quảng cáo.

## Đợt 4. Lịch tập

Trạng thái đợt 4: Đã duyệt (chủ dự án 15/12/2026)

Ví dụ trong tài liệu: hôm nay thứ hai 14/12, 17:30. Lịch "Gym" thứ 2, 4, 6 lúc 18:00 gồm "Đạp xe tại chỗ, vừa sức" 20 phút và "Tập tạ, vừa sức" 40 phút, có nhắc. Tên hoạt động chỉ để minh họa, lấy từ danh sách hoạt động hiện có.

### Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay: thẻ Buổi tập theo lịch] -->|Đã tập| G[(Ghi đúng dự kiến, Hoàn tác)]
  H -->|⋮ Ghi khác dự kiến| K[Bảng Ghi buổi tập]
  H -->|⋮ Bỏ qua| B[(Bỏ qua, Hoàn tác)]
  H -->|chạm thẻ| L[Lịch tập]
  V[Vận động: dòng Lịch tập] --> L
  N[Tôi → Nhắc giờ: dòng Lịch tập] --> L
  TB[Thông báo Đến giờ tập] -->|chạm| L
  L -->|Thêm lịch tập| E[Thêm lịch tập]
  L -->|chạm một lịch| E2[Sửa lịch tập]
  L -->|Hôm nay, Chưa đánh dấu: Đã tập, Bỏ qua, ⋮| G
  E -->|Thêm hoạt động| P[Chọn hoạt động]
  E -->|Lưu, bật nhắc mà Nhắc giờ chưa bật| R[Mời bật nhắc giờ]
  W[Thêm buổi tập: chọn giờ chưa tới] -->|Đặt lịch| L1[(Lịch một lần hôm nay)]
  W -->|có buổi theo lịch cùng hoạt động| C{Thay cho buổi theo lịch / Ghi thêm}
```

### Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Lịch tập (mới) | Buổi hôm nay, buổi chưa đánh dấu 7 ngày trước, các lịch, tổng theo lịch tuần này | Thẻ ở Hôm nay; Vận động; Tôi → Nhắc giờ; chạm thông báo | Thêm, Sửa lịch tập; bảng Ghi buổi tập; Sửa buổi tập |
| Thêm lịch tập, Sửa lịch tập (mới, toàn màn) | Tên, hoạt động và số phút, lặp lại, ngày, giờ, nhắc | Lịch tập | Lịch tập; Chọn hoạt động; mời bật nhắc giờ |
| Chọn hoạt động (mới, dùng lại danh sách của Thêm buổi tập) | Tìm và chọn một hoạt động, không có ô thời lượng và giờ | Thêm, Sửa lịch tập | Màn vừa mở nó |
| Bảng "Ghi buổi tập" (mới, bảng dưới) | Ghi khác dự kiến: bỏ bớt hoạt động, sửa số phút, giờ | Thẻ ở Hôm nay, Lịch tập (⋮) | Màn vừa mở nó |
| Hôm nay (đổi) | Thẻ "Buổi tập theo lịch" khi hôm nay còn buổi chưa đánh dấu | Tab Hôm nay | Lịch tập |
| Hiển thị (đổi) | Công tắc "Buổi tập theo lịch" trong nhóm "Thẻ ở màn Hôm nay" (bật sẵn) | Tôi | — |
| Thêm buổi tập (đổi) | Giờ chưa tới: đặt lịch một lần; có buổi theo lịch cùng hoạt động: chọn thay hay ghi thêm | Nút Ghi | Hôm nay |
| Sửa buổi tập (đổi) | Dòng "Thuộc buổi {tên} {giờ} theo lịch" khi buổi ghi từ lịch | Nhật ký, Vận động, Lịch tập | Như cũ |
| Vận động (đổi) | Dòng "Lịch tập" dưới phần tuần này | Thẻ Vận động tuần này | Lịch tập |
| Nhắc giờ (đổi) | Dòng "Lịch tập" ở nhóm Nhắc | Tôi | Lịch tập |
| Thông báo "Đến giờ tập" (mới) | Nhắc đúng giờ, chạm mở Lịch tập | Hệ thống | Lịch tập |

### Wireframe

#### Lịch tập

```
┌──────────────────────────────────┐
│ ←  Lịch tập                      │
├──────────────────────────────────┤
│ Hôm nay                          │
│ ┌ 18:00 · Gym                    ┐│
│ │ Đạp xe tại chỗ… · 20 phút      ││
│ │ Tập tạ, vừa sức · 40 phút      ││
│ │ [Đã tập]                     ⋮ ││  ⋮: Ghi khác dự kiến…, Bỏ qua
│ └────────────────────────────────┘│
│ Chưa đánh dấu                    │
│ ┌ Thứ 6 11/12 · 18:00 · Gym      ┐│
│ │ 2 hoạt động · 60 phút          ││
│ │ [Đã tập]                     ⋮ ││
│ └────────────────────────────────┘│
│ Các lịch                         │
│ ┌ Gym                          › ┐│
│ │ Thứ 2, 4, 6 · 18:00 · 🔔       ││
│ │ 2 hoạt động · 60 phút          ││
│ ├ Đi bộ buổi tối               › ┤│
│ │ Mỗi ngày · 20:30               ││
│ │ 1 hoạt động · 30 phút          ││
│ │ Đến hết 31/12                  ││
│ └────────────────────────────────┘│
│ Theo lịch tuần này (dự kiến)     │
│ 390 phút vận động vừa (tương     │
│ đương) · Tập tăng cơ 3 ngày      │
│ Khuyến nghị cho người lớn: 150–  │
│ 300 phút mỗi tuần, tập tăng cơ từ│
│ 2 ngày. Số ở màn Vận động chỉ    │
│ tính buổi đã ghi.                │
│          ╭ ＋ Thêm lịch tập ╮    │  nút nổi
└──────────────────────────────────┘
```

- **Hôm nay:** mọi buổi của hôm nay theo giờ, kể cả buổi một lần. Buổi chưa đánh dấu có nút "Tập sớm?" (nút viền, khi chưa tới giờ buổi tập hôm nay) hoặc "Đã tập" (khi đã tới giờ) và menu ⋮ ("Ghi khác dự kiến…", "Bỏ qua"). Buổi đã tập ghi "Đã tập lúc {giờ} · {n} hoạt động · {phút} phút"; chạm mở danh sách buổi đã ghi của lần đó (chạm một buổi mở Sửa buổi tập). Buổi đã bỏ qua ghi "Đã bỏ qua", có nút "Đánh dấu lại" (trở về chưa đánh dấu).
- **Chưa đánh dấu:** buổi của 7 ngày trước chưa đánh dấu, mới nhất trước, mỗi buổi một thẻ như trên. "Đã tập" ghi đúng ngày giờ của lịch. Không có buổi nào thì không hiện nhóm.
- **Các lịch:** mỗi lịch một dòng: tên (trống thì "Buổi tập"), kiểu lặp và giờ (cách ghi như lịch uống: "Mỗi ngày", "Thứ 2, 4, 6", "Chỉ hôm nay"), biểu tượng chuông khi có nhắc, số hoạt động và tổng phút, "Đến hết {ngày}" nếu có. Chạm mở Sửa lịch tập. Lịch đã hết hạn không hiện.
- **Theo lịch tuần này:** từ thứ hai tới chủ nhật của tuần này, cộng mọi buổi theo lịch (cả ngày đã qua, không xét đã tập hay chưa) bằng cách tính của màn Vận động (`activitySummary`): phút vận động vừa quy đổi và số ngày tập tăng cơ, đặt cạnh khuyến nghị. Chỉ để biết: không thanh tiến độ, không màu, không khen chê. Hoạt động người dùng tự thêm mà chưa rõ mức gắng sức thì không vào tổng, ghi thêm "Chưa tính {n} hoạt động chưa rõ mức gắng sức".

#### Thêm lịch tập, Sửa lịch tập

```
┌──────────────────────────────────┐
│ ✕ Thêm lịch tập              Lưu │
├──────────────────────────────────┤
│ ┌ Tên (tùy chọn) ───────────────┐│
│ │ Gym                           ││
│ └───────────────────────────────┘│
│ Hoạt động                        │
│ Đạp xe tại chỗ, vừa sức          │
│ ┌──────── phút ┐            ✕    │
│ │ 20           │                 │
│ └──────────────┘                 │
│ Tập tạ, vừa sức                  │
│ ┌──────── phút ┐            ✕    │
│ │ 40           │                 │
│ └──────────────┘                 │
│ ＋ Thêm hoạt động              ›  │
│ Lặp lại                          │
│ ( Mỗi ngày )( Theo thứ )         │
│ [T2][T3][T4][T5][T6][T7][CN]     │  ← chỉ khi Theo thứ
│ 📅 Bắt đầu     hôm nay         › │  ← chỉ khi thêm
│ 📅 Kết thúc    Không có        › │
│ ⏱ Giờ          18:00           › │
│ 🔔 Nhắc giờ              [ ─● ]  │
│ 🗑 Xóa lịch này                   │  ← chỉ khi sửa
└──────────────────────────────────┘
```

- **Hoạt động:** ít nhất một, tối đa 10; mỗi dòng một hoạt động và số phút (1–600). "Thêm hoạt động" mở Chọn hoạt động; chọn xong thêm dòng mới, con trỏ vào ô phút. Một hoạt động có thể nằm hai lần (vd. khởi động và thả lỏng cùng là đi bộ).
- **Lặp lại, Bắt đầu, Kết thúc:** cùng khối và luật với Đặt lịch uống ở đợt 3 (chọn đủ 7 thứ thành "Mỗi ngày", kết thúc là "đến hết ngày", không trước ngày bắt đầu).
- **Giờ:** bắt buộc (lịch tập không có kiểu "không giờ cố định"; đặc tả không có).
- **Nhắc giờ:** bật sẵn. Bật mà Nhắc giờ của app chưa bật thì sau khi lưu mở màn mời bật như lịch uống; không bật vẫn lưu.
- **Sửa:** thay đổi áp dụng từ hôm nay; buổi hôm nay đã đánh dấu thì từ ngày mai. Nếu từ ngày mai tới ngày kết thúc không còn buổi nào thì lần sửa chỉ kết thúc lịch sau hôm nay, không tạo lịch rỗng. Buổi đã ghi và buổi của các ngày trước (kể cả trong "Chưa đánh dấu") giữ theo lịch cũ.
- **Xóa lịch này:** hỏi "Xóa lịch tập này?" ("Các buổi đã ghi vẫn ở nhật ký."); xóa xong về Lịch tập, thông báo nhỏ "Đã xóa lịch" + "Hoàn tác". Lịch kết thúc từ hôm nay (buổi hôm nay chưa đánh dấu cũng mất); buổi đã ghi giữ nguyên.
- Đóng khi đã đổi: hỏi "Bỏ thay đổi?".

#### Chọn hoạt động

Cùng danh sách và ô tìm của "Thêm buổi tập" (Gần đây, Hoạt động của bạn, Hoạt động khác, "Thêm “{tên}”" khi không có), bỏ ô thời lượng, ô giờ và dòng calo của hoạt động đang chọn. Chạm một hoạt động là chọn và quay lại.

#### Bảng "Ghi buổi tập" (Ghi khác dự kiến)

```
┌──────────────────────────────────┐
│ Ghi buổi tập · Gym 18:00         │
│ ☑ Đạp xe tại chỗ, vừa sức        │
│   ┌──────── phút ┐               │
│   │ 20           │               │
│   └──────────────┘               │
│ ☑ Tập tạ, vừa sức                │
│   ┌──────── phút ┐               │
│   │ 25           │               │
│   └──────────────┘               │
│ ⏱ Giờ          18:00           › │
│ [Hủy]                    [Lưu]   │
└──────────────────────────────────┘
```

- Điền sẵn đúng dự kiến. Bỏ tích một hoạt động thì không ghi hoạt động đó; phải còn ít nhất một. Giờ không quá hiện tại; ngày là ngày của buổi. Muốn thêm hoạt động khác thì ghi bằng nút Ghi như thường.
- Lưu: mỗi hoạt động được tích thành một buổi tập trong nhật ký, buổi theo lịch thành đã tập.

#### Thẻ "Buổi tập theo lịch" ở Hôm nay

```
┌──────────────────────────────────┐
│ 🏃 Buổi tập theo lịch           › │
│    18:00 · Gym                   │
│    2 hoạt động · 60 phút         │
│    [Đã tập]                   ⋮  │
└──────────────────────────────────┘
```

- Đặt ngay dưới thẻ lần uống sắp tới. Hiện buổi chưa đánh dấu sớm nhất của hôm nay; hôm nay không còn buổi nào chưa đánh dấu thì không có thẻ. Còn nhiều buổi thì thêm dòng "Còn {n} buổi khác hôm nay".
- "Đã tập" bấm được lúc nào trong ngày: đã tới giờ thì ghi theo giờ lịch, chưa tới thì ghi theo giờ hiện tại. Bấm xong thẻ chuyển sang buổi kế (hoặc biến mất), thông báo nhỏ "Đã ghi buổi tập {giờ}" + "Hoàn tác". Hoàn tác xóa các buổi vừa ghi và trả buổi theo lịch về chưa đánh dấu.
- Chạm phần còn lại của thẻ mở Lịch tập. Tắt thẻ ở Tôi → Hiển thị.

#### Thêm buổi tập: giờ chưa tới, và buổi theo lịch cùng hoạt động

```
│ ⏱ Giờ          19:00           › │
│ Giờ này chưa tới: app đặt lịch   │
│ một lần hôm nay, chưa ghi vào    │
│ nhật ký.                         │
│ 🔔 Nhắc lúc 19:00         [ ─● ] │
│                     [Đặt lịch]   │  ← nút lưu đổi chữ
```

```
│ Hôm nay có buổi Gym 18:00 theo   │
│ lịch, gồm hoạt động này.         │
│ (•) Thay cho buổi theo lịch      │
│ ( ) Ghi thêm                     │
```

- **Giờ chưa tới** (chỉ khi đang ghi cho hôm nay): thay lỗi "giờ chưa tới" bằng lời báo trên; nút lưu thành "Đặt lịch"; lưu tạo lịch một lần (một hoạt động, số phút đã nhập), không ghi nhật ký. Lịch một lần hiện ở Lịch tập (nhóm Hôm nay, dòng "Chỉ hôm nay" ở Các lịch) và thẻ ở Hôm nay; hôm sau không còn.
- **Có buổi theo lịch chưa đánh dấu cùng ngày, gồm hoạt động vừa chọn:** hiện khối chọn, chọn sẵn "Thay cho buổi theo lịch" khi buổi lệch giờ chọn không quá 2 giờ, xa hơn chọn sẵn "Ghi thêm" (theo giờ đang chọn tới khi người dùng tự chọn; [kiểm toán S24 22/12/2026](kiem-toan-s24-muc-2-9-10.md), mục 9). "Thay cho" thì buổi vừa ghi thuộc buổi theo lịch đó và buổi theo lịch thành đã tập (các hoạt động khác của buổi không tự ghi). "Ghi thêm" thì buổi theo lịch vẫn chờ và vẫn nhắc. Nhiều buổi khớp thì lấy buổi gần giờ chọn nhất.

#### Sửa buổi tập

- Buổi ghi từ lịch có dòng chú thích "Thuộc buổi {tên} {giờ} theo lịch" dưới giờ. Sửa số phút, giờ như thường. Xóa: còn buổi khác của lần đó thì lần đó vẫn đã tập; xóa buổi cuối cùng thì lần đó trở về chưa đánh dấu.

#### Thông báo "Đến giờ tập"

```
Đến giờ tập · 18:00
2 hoạt động · 60 phút
```

- Không hiện tên lịch hay tên hoạt động (đặc tả: mặc định không hiện tên). Chạm mở Lịch tập. Không có nút ghi (ngoài phạm vi đặc tả). Buổi đã đánh dấu hay bỏ qua trước giờ thì không nhắc. App đã đóng vẫn nhắc như nhắc uống.

### Thêm so với đặc tả (duyệt thiết kế là duyệt cả)

- **Tên lịch** (tùy chọn, tối đa 40 ký tự) để phân biệt các lịch; trống thì "Buổi tập". Không hiện trên thông báo.
- **Buổi đã tập** là buổi có ít nhất một buổi tập trong nhật ký thuộc nó; xóa hết thì trở về chưa đánh dấu (đúng tiêu chí của đặc tả). "Bỏ qua" là trạng thái lưu riêng, đổi lại được.
- **Thẻ ở Hôm nay** chỉ cho buổi của hôm nay; buổi các ngày trước chưa đánh dấu nằm ở Lịch tập, nhóm "Chưa đánh dấu" (7 ngày, như lần uống). Công tắc thẻ ở Hiển thị.
- **Lịch tập không hiện calo** ở đâu (kể cả khi đang hiện số calo), để không thành "được ăn thêm vì sẽ tập". Calo chỉ tính từ buổi đã ghi, như hiện nay.
- **Dữ liệu** (lược đồ nâng một bản): bảng `workout_plans` (tên, giờ, mặt nạ thứ như `schedules.weekdays`, ngày bắt đầu, ngày kết thúc, nhắc, thời điểm tạo), `workout_plan_items` (lịch, thứ tự, mã hoạt động, số phút), `workout_plan_skips` (lịch, ngày); bảng buổi tập thêm hai cột có thể trống: lịch và ngày của buổi theo lịch mà nó thuộc. Sửa lịch đang chạy là kết thúc lịch cũ hôm qua (hay hôm nay) và tạo lịch mới, nên quá khứ giữ nguyên. Sao lưu là bản chép CSDL nên có bảng mới; bản JSON đọc được thêm các bảng này; bản sao lưu cũ khôi phục rồi nâng lược đồ như thường.
- **Nhắc giờ:** phần Android lưu giờ, mã lịch, số hoạt động, tổng phút ngoài CSDL mã hóa (như nhắc uống). Chính sách quyền riêng tư và dòng lưu ý ở Nhắc giờ thêm câu về nhắc tập.

### Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Lịch tập | Chưa có lịch: "Chưa có lịch tập. Đặt giờ và các hoạt động để được nhắc và đánh dấu một chạm." + nút "Thêm lịch tập"; có lịch mà hôm nay không có buổi: nhóm Hôm nay ghi "Hôm nay không có buổi theo lịch." | Đọc lần đầu: vòng quay giữa màn; nút "Đã tập" quay khi đang ghi, bấm thêm không ghi đôi | Đọc lỗi: "Chưa đọc được lịch tập." + "Thử lại"; ghi lỗi: "Chưa lưu được. Thử lại" | Nhắc giờ của app đang tắt mà có lịch bật nhắc: thẻ "Nhắc giờ đang tắt" + "Bật" (như thời gian biểu uống nước) |
| Thêm, Sửa lịch tập | Chưa có hoạt động: "Thêm ít nhất một hoạt động." và "Lưu" tắt | "Lưu" quay | "Số phút từ 1 đến 600."; Theo thứ chưa chọn thứ: "Chọn ít nhất một thứ."; kết thúc trước bắt đầu: "Ngày kết thúc phải sau ngày bắt đầu."; theo thứ mà khoảng ngày không có thứ nào đã chọn: như Đặt lịch; lưu lỗi: "Chưa lưu được" | — |
| Bảng Ghi buổi tập | Bỏ tích hết: "Chọn ít nhất một hoạt động." và "Lưu" tắt | "Lưu" quay | Giờ quá hiện tại: "Giờ này chưa tới."; lưu lỗi: "Chưa lưu được" | — |
| Thẻ ở Hôm nay | Không có buổi chưa đánh dấu hôm nay: không có thẻ | "Đã tập" quay | Ghi lỗi: thông báo nhỏ "Chưa lưu được. Thử lại", thẻ giữ nguyên | — |
| Thêm buổi tập | — | Như cũ | Đặt lịch lỗi: "Chưa lưu được" | — |

### Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề màn | Lịch tập · Thêm lịch tập · Sửa lịch tập · Chọn hoạt động |
| Nhóm ở Lịch tập | Hôm nay · Chưa đánh dấu · Các lịch · Theo lịch tuần này (dự kiến) |
| Thẻ buổi | {giờ} · {tên} · {thứ} {ngày} · {giờ} · {tên} · {n} hoạt động · {phút} phút · {hoạt động} · {phút} phút |
| Nút, menu của buổi | Tập sớm? · Đã tập · Ghi khác dự kiến… · Bỏ qua · Đánh dấu lại |
| Trạng thái buổi | Đã tập lúc {giờ} · {n} hoạt động · {phút} phút · Đã bỏ qua |
| Dòng lịch | {tên} · {kiểu lặp} · {giờ} · Chỉ hôm nay · Đến hết {ngày} · Buổi tập (tên trống) |
| Tổng tuần | {phút} phút vận động vừa (tương đương) · Tập tăng cơ {n} ngày · Khuyến nghị cho người lớn: 150–300 phút mỗi tuần, tập tăng cơ từ 2 ngày. Số ở màn Vận động chỉ tính buổi đã ghi. · Chưa tính {n} hoạt động chưa rõ mức gắng sức |
| Biểu mẫu lịch | Tên (tùy chọn) · Hoạt động · Thêm hoạt động · phút · Lặp lại · Mỗi ngày · Theo thứ · Bắt đầu · Kết thúc · Không có · Giờ · Nhắc giờ · Xóa lịch này |
| Hỏi xóa | Xóa lịch tập này? · Các buổi đã ghi vẫn ở nhật ký. · Xóa · Hủy · Đã xóa lịch · Hoàn tác |
| Bảng Ghi buổi tập | Ghi buổi tập · {tên} {giờ} · Giờ · Hủy · Lưu |
| Thẻ ở Hôm nay | Buổi tập theo lịch · Còn {n} buổi khác hôm nay · Đã ghi buổi tập {giờ} · Hoàn tác |
| Hiển thị | Buổi tập theo lịch · Buổi tập theo lịch chưa đánh dấu của hôm nay và nút Đã tập. |
| Thêm buổi tập | Giờ này chưa tới: app đặt lịch một lần hôm nay, chưa ghi vào nhật ký. · Nhắc lúc {giờ} · Đặt lịch · Hôm nay có buổi {tên} {giờ} theo lịch, gồm hoạt động này. · Thay cho buổi theo lịch · Ghi thêm |
| Sửa buổi tập | Thuộc buổi {tên} {giờ} theo lịch |
| Vận động, Nhắc giờ | Lịch tập |
| Thông báo | Đến giờ tập · {giờ} / {n} hoạt động · {phút} phút |
| Trống, lỗi | Chưa có lịch tập. Đặt giờ và các hoạt động để được nhắc và đánh dấu một chạm. · Hôm nay không có buổi theo lịch. · Chưa đọc được lịch tập. · Thêm ít nhất một hoạt động. · Số phút từ 1 đến 600. · Chọn ít nhất một hoạt động. · Chọn ít nhất một thứ. · Ngày kết thúc phải sau ngày bắt đầu. · Không có {thứ} trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc. · Chưa lưu được. Thử lại |

### Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ xếp lịch theo lựa chọn của người dùng; không gợi ý hoạt động, số phút hay ngày tập; tổng tuần chỉ đặt cạnh khuyến nghị, không khen chê, không màu.
- [x] Ẩn số calo: lịch tập không hiện calo ở đâu; không có "được ăn thêm vì đã tập".
- [x] Đánh dấu đã tập một chạm từ Hôm nay; lập lịch không phải ghi nhật ký; buổi chưa đánh dấu không vào calo hay tổng vận động.
- [x] Thông báo không hiện tên hoạt động hay tên lịch.
- [x] Cỡ chữ 200%, vùng chạm: nút "Đã tập" và menu ⋮ tách hàng khi chữ lớn; ô thứ có chữ, không chỉ màu.
- [x] Không quảng cáo.
