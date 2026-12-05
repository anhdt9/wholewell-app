# Thiết kế UX: Việc để sau, đợt 1 (màn Ghi nước, đóng góp ở Chi tiết chất, chất thiếu số liệu)

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/later-batch-1.md](../specs/later-batch-1.md)

## Luồng người dùng

Không thêm màn và không đổi đường đi. Chỉ đổi bố cục của các màn đã có.

```mermaid
flowchart LR
  H[Hôm nay] -->|thẻ Nước / nút Ghi → Nước| W[Ghi nước]
  W -->|Lưu| H
  H -->|chạm dòng vi chất| N[Chi tiết chất]
  N -->|chạm nhóm từ 2 lần| N2[Chi tiết chất: nhóm mở ra]
  N2 -->|chạm lại| N
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Ghi nước (mục 1) | Ghi hoặc sửa một lần uống nước | Thẻ Nước, bảng Ghi, Nhật ký | Màn trước, kèm snack hoàn tác |
| Chi tiết chất, phần "Đóng góp hôm nay" (mục 2) | Xem món và bổ sung nào góp vào chất này trong ngày | Dòng vi chất ở Hôm nay, bảng chuông | Nguồn số liệu |
| Hôm nay, danh sách vitamin và khoáng chất (mục 4) | Xem tổng từng chất so với mức khuyến nghị | Tab Hôm nay | Chi tiết chất |
| Chi tiết chất của chất thiếu số liệu (mục 4) | Như trên, kèm ghi chú về số liệu món ăn | Dòng vi chất | Nguồn số liệu |

## Wireframe

### 1. Ghi nước

> Từ 05/12/2026 chọn nhanh là ba thẻ lọc 100/150/200 ml, chưa ghi lần nào thì chọn sẵn 200 ml (xem [ui-dong-bo](ui-dong-bo.md)). Wireframe dưới là bản cũ.

Ghi cho hôm nay:

```
┌────────────────────────────────┐
│ ←  Ghi nước                    │
├────────────────────────────────┤
│ Chọn nhanh                     │
│ ┌────────┐┌────────┐┌────────┐ │
│ │ 150 ml ││✓250 ml ││ 500 ml │ │  ← ba ô rộng bằng nhau, phủ hết ngang
│ └────────┘└────────┘└────────┘ │
│                                │
│ Số khác                        │
│ ┌────────────────────────ml──┐ │  ← thẳng lề với hàng chọn nhanh
│ │                            │ │
│ └────────────────────────────┘ │
│                                │
│ Giờ                     08:30 ›│
│                                │
│                                │
├────────────────────────────────┤
│ ┌────────────────────────────┐ │
│ │            Lưu             │ │  ← ghim ở đáy, cao 48 dp
│ └────────────────────────────┘ │
└────────────────────────────────┘
```

Ghi cho ngày khác, hoặc sửa một lần đã ghi:

```
┌────────────────────────────────┐
│ ←  Sửa lần uống nước           │
├────────────────────────────────┤
│ 📅 Đang ghi cho 1/12            │  ← chữ thường, màu nhạt, icon lịch
│                                │
│ Chọn nhanh                     │
│ ┌────────┐┌────────┐┌────────┐ │
│ │ 150 ml ││ 250 ml ││ 500 ml │ │  ← không ô nào chọn khi lượng là số khác
│ └────────┘└────────┘└────────┘ │
│ Số khác                        │
│ ┌──────────────────── 330 ml─┐ │
│ └────────────────────────────┘ │
│ Giờ                     21:10 ›│
│                                │
│ 🗑 Xóa khỏi nhật ký             │  ← chỉ khi sửa; nằm trong thân màn, không ghim
├────────────────────────────────┤
│ ┌────────────────────────────┐ │
│ │            Lưu             │ │
│ └────────────────────────────┘ │
└────────────────────────────────┘
```

- **Hàng chọn nhanh:** ba ô là một nhóm nút chọn một, có thể không chọn ô nào.
  - Chạm một ô thì chọn ô đó và xóa ô "Số khác".
  - Gõ vào "Số khác" thì bỏ chọn ô.
  - Ô đang chọn có dấu ✓ và nền tô, nên không chỉ dựa vào màu.
  - Mỗi ô cao ít nhất 48 dp.
  - Ở chữ 200% trên màn 360 dp, chữ "500 ml" vẫn đủ trong ô. Nếu không đủ, ô cao lên và chữ xuống dòng, không bị cắt.
- **"Chọn nhanh" và "Số khác"** cùng kiểu chữ (tiêu đề nhỏ).
- **Bàn phím mở:** nút Lưu nằm ngay trên bàn phím, thân màn cuộn. Lỗi lượng hiện dưới ô "Số khác" như hiện nay.
- **Lưu:** đang lưu thì nút tắt và có vòng xoay nhỏ, như hiện nay. Xong thì quay về màn trước, kèm snack hoàn tác.

### 2. Chi tiết chất: Đóng góp hôm nay

Thu gọn (ví dụ kẽm):

```
┌────────────────────────────────┐
│ Đóng góp hôm nay               │
│ ┌────────────────────────────┐ │
│ │ Kẽm 15                 90 mg│ │  ← nhóm 6 lần
│ │ 6 lần uống · bổ sung ·    ⌄ │ │
│ │ dạng kẽm gluconat ·         │ │
│ │ nhãn 15 mg · tính vào giới  │ │
│ │ hạn                         │ │
│ │                             │ │  ← cách 8 dp, không đường kẻ
│ │ Cơm trắng             2,4 mg│ │  ← nhóm 2 lần
│ │ 2 lần ghi · thực phẩm     ⌄ │ │
│ │                             │ │
│ │ Thịt bò · 100 g       4,8 mg│ │  ← nhóm 1 lần: giữ dòng như hiện nay
│ │ thực phẩm                   │ │
│ └────────────────────────────┘ │
└────────────────────────────────┘
```

Nhóm đã mở:

```
│ │ Kẽm 15                 90 mg│ │
│ │ 6 lần uống · bổ sung ·    ⌃ │ │
│ │ dạng kẽm gluconat · …       │ │
│ │   07:00 · 1 lần        15 mg│ │  ← từng lần, sớm trước, lùi vào 16 dp
│ │   09:00 · 1 lần        15 mg│ │
│ │   …                         │ │
│ │   21:00 · 1 lần        15 mg│ │
```

- **Thứ tự:** các nhóm xếp theo tổng lượng, nhiều nhất trước.
- **Dòng phụ của nhóm từ 2 lần:**
  - bắt đầu bằng số lần: "N lần uống" (bổ sung) hoặc "N lần ghi" (món);
  - sau đó là loại;
  - dạng và lượng trên nhãn chỉ ghi khi mọi lần giống nhau. Khác dạng thì ghi "nhiều dạng"; khác lượng trên nhãn thì bỏ phần lượng trên nhãn;
  - cuối cùng là "tính vào giới hạn" hoặc "không tính vào giới hạn", như hiện nay (chỉ với chất có giới hạn theo phạm vi).
- **Chạm nhóm từ 2 lần:**
  - cả dòng là vùng chạm (≥ 48 dp); mũi tên ⌄ đổi thành ⌃ khi mở;
  - trình đọc màn hình đọc "đã thu gọn" hoặc "đã mở rộng" và gợi ý "chạm để xem từng lần";
  - dòng từng lần không chạm được;
  - rời màn hoặc đổi sang "7 ngày" rồi quay lại thì nhóm thu gọn.
- **Nhóm 1 lần** không có mũi tên, không chạm được, chữ giữ như hiện nay.
- **Ẩn số calo** không ảnh hưởng (phần này không có calo).

### 3. Hôm nay: dòng vi chất thiếu số liệu

```
┌────────────────────────────────┐
│ Vitamin và khoáng chất         │
│ [Tất cả] [Có bổ sung] [Dưới …] │
│                                │
│ Kẽm               6,2/8 mg · 78%│
│ ███████████████░░░░░            │
│                                │
│ Florua (ước tính)               │
│            Chưa có số liệu từ món ăn│  ← chữ màu nhạt, không có số và %
│ ░░░░░░░░░░░░░░░░░░░░            │  ← thanh để trống
│                                │
│ Iốt          150/150 µg · 100% │  ← có bổ sung: hiện số như thường
│ ████████████████████            │
└────────────────────────────────┘
```

- Chỉ đổi dòng của chất trong danh sách thiếu số liệu **và** có tổng trong ngày bằng 0.
- Chạm dòng vẫn mở Chi tiết chất.
- Lọc "Dưới mức khuyến nghị" (chế độ thận trọng: "Dưới mức tham chiếu") không hiện dòng này. "Tất cả" vẫn hiện.
- Trình đọc màn hình đọc "Florua (ước tính), chưa có số liệu từ món ăn".
- Ở chữ 200%, chữ bên phải xuống dòng dưới tên như các dòng khác (`ResponsiveStatRow`).

### 4. Chi tiết chất: ghi chú thiếu số liệu

```
┌────────────────────────────────┐
│ ←  Florua                      │
├────────────────────────────────┤
│ [Hôm nay] [7 ngày]             │
│ ┌────────────────────────────┐ │
│ │ 0 mg                        │ │
│ │ … (như hiện nay)            │ │
│ └────────────────────────────┘ │
│ ⓘ Thư viện món ăn hầu như chưa │  ← ghi chú, chữ nhỏ màu nhạt, icon thông tin
│   có số liệu florua, nên lượng │
│   từ món ăn có thể chưa được   │
│   tính.                        │
│                                │
│ Đóng góp hôm nay               │
│ …                              │
└────────────────────────────────┘
```

- **Vị trí:** ngay dưới thẻ tổng, ở cả "Hôm nay" và "7 ngày".
- **Kiểu hiển thị:** dòng thông tin trung tính (icon ⓘ, chữ `bodySmall`, màu `onSurfaceVariant`), không phải thẻ cảnh báo, không màu hổ phách hay đỏ.
- Kẽm và các chất có đủ số liệu không có dòng này.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi nước | Chưa chọn ô, ô "Số khác" trống: bấm Lưu thì báo lỗi lượng như hiện nay | Nút Lưu tắt, vòng xoay | Lượng sai: chữ đỏ dưới ô "Số khác". Lưu lỗi: snack "Chưa lưu được" | Không có |
| Đóng góp hôm nay | "Chưa có mục nào đóng góp {chất} trong ngày này." (giữ nguyên) | Như hiện nay (dữ liệu ngày đã nạp) | Như hiện nay | Không đổi cờ vượt giới hạn ở phần đầu màn |
| Dòng vi chất thiếu số liệu | Tổng 0: "Chưa có số liệu từ món ăn" | Không có | Không có | Đang vượt giới hạn thì tổng > 0, nên hiện số và màu vượt như thường |
| Ghi chú ở Chi tiết chất | Luôn hiện với chất trong danh sách | Không có | Manifest cũ không có danh sách: không hiện ghi chú, dòng vi chất hiện như hiện nay | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Ghi nước, dòng ngày khác | Đang ghi cho {ngày}/{tháng} (giữ nguyên) |
| Ghi nước, nhãn | Chọn nhanh · Số khác · Giờ (giữ nguyên) |
| Đóng góp, số lần (bổ sung) | {n} lần uống |
| Đóng góp, số lần (món) | {n} lần ghi |
| Đóng góp, nhiều dạng | nhiều dạng |
| Đóng góp, dòng từng lần (bổ sung) | {giờ} · {lượng uống} {đơn vị sản phẩm} · {lượng} {đơn vị} (đổi 05/12/2026; trước ghi số khẩu phần là "lần") |
| Đóng góp, dòng từng lần (món) | {giờ} · {lượng món} {đơn vị món} · {lượng} {đơn vị} |
| Đóng góp, trình đọc màn hình | Chạm để xem từng lần · đã thu gọn · đã mở rộng |
| Hôm nay, dòng vi chất | Chưa có số liệu từ món ăn |
| Chi tiết chất, ghi chú | Thư viện món ăn hầu như chưa có số liệu {tên chất viết thường}, nên lượng từ món ăn có thể chưa được tính. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ:** đúng vai tham chiếu, không viết tắt tên chuẩn. Ghi chú thiếu số liệu không nói người dùng thiếu hay đủ.
- [x] **Ẩn số calo:** không liên quan, vì các phần này không có calo.
- [x] **Số lần chạm:** ghi nước vẫn 3 lần chạm từ Hôm nay (thẻ Nước → ô 250 ml → Lưu).
- [x] **Trợ năng:** chữ 200% không cắt; vùng chạm 48 dp; trạng thái chọn có dấu ✓, không chỉ dựa vào màu; ghi chú dùng màu nhạt đạt AA như chữ phụ hiện có.
- [x] **Quảng cáo:** không có.
