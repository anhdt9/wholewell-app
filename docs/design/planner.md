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

## Nội dung chữ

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

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: chỉ nói số còn và ngày theo lịch, không khuyên mua hay uống.
- [x] Ẩn số calo: không màn nào ở đợt 0 hiện calo.
- [x] Tối đa 3 lần chạm: uống thêm (Ghi → Bổ sung → Ghi); đánh dấu bù (tab Bổ sung → thẻ → Đã uống).
- [x] Cỡ chữ 200%, vùng chạm 48 dp: lựa chọn là hai dòng radio, nút xuống dòng được; không dùng màu làm dấu hiệu duy nhất.
- [x] Không quảng cáo.
