# Thiết kế UX: Thời gian biểu uống nước

Trạng thái: Đã duyệt (10/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/water-schedule.md](../specs/water-schedule.md)

Ảnh mẫu dựng bằng widget thật của app (`design_system`, khung đại tu giao diện), số liệu giả, lúc 12:05:

![Thẻ Nước ở Hôm nay: sáng, tối, 320 dp, chữ 200%](water-schedule/the-nuoc.png)
![Màn thời gian biểu: Hôm nay, Các giờ, đang tắt, chưa có](water-schedule/man-chinh.png)
![Tạo nhanh, Sửa một giờ, Nhắc giờ đang tắt, Tôi → Nhắc giờ](water-schedule/bieu-mau.png)
![Nền tối, 320 dp, chữ 200%](water-schedule/kiem-co-chu.png)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay: thẻ Nước] -->|chạm thẻ| M[Thời gian biểu uống nước]
  H -->|Đã uống| G[(Ghi, Hoàn tác)]
  N[Tôi → Nhắc giờ] -->|dòng Thời gian biểu uống nước| M
  TB[Thông báo Đến giờ uống nước] -->|chạm| M
  TB -->|Đã uống| GN[(Ghi nền, Toast)]
  TB -->|Nhắc sau 30 phút| TB
  M -->|chưa có: Tạo nhanh| T[Tạo thời gian biểu]
  M -->|chưa có: Thêm từng giờ| A[Thêm giờ]
  M -->|Các giờ: chạm một giờ| S[Sửa giờ]
  M -->|Các giờ: Thêm giờ| A
  M -->|⋮ Tạo lại nhanh| T
  M -->|⋮ Xóa thời gian biểu| X{Hỏi xóa}
  M -->|Hôm nay: chạm giờ đã uống| W[Sửa lần uống nước]
  M -->|Hôm nay: Đánh dấu| P[Chọn giờ đã uống]
  T -->|tạo xong, Nhắc giờ chưa bật| R[Mời bật nhắc giờ]
  A -->|tạo xong, Nhắc giờ chưa bật| R
  M -->|bật công tắc, Nhắc giờ chưa bật| R
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thẻ Nước (Hôm nay, đã có) | Lượng nước hôm nay; thời gian biểu bật thì thêm lần tới hoặc nút "Đã uống" | Hôm nay | Thời gian biểu uống nước |
| Thời gian biểu uống nước (mới) | Bật tắt; đánh dấu các giờ hôm nay; sửa các giờ | Thẻ Nước; Tôi → Nhắc giờ; chạm thông báo | Tạo, Thêm giờ, Sửa giờ, Sửa lần uống nước |
| Tạo thời gian biểu (mới, toàn màn) | Tạo nhanh, tạo lại nhanh | Màn chính: lúc chưa có hoặc ⋮ | Màn chính; mời bật nhắc giờ |
| Thêm giờ, Sửa giờ (mới, toàn màn) | Một giờ: giờ uống và lượng | Màn chính | Màn chính |
| Nhắc giờ (đã có) | Thêm một dòng mở thời gian biểu uống nước | Tôi | Thời gian biểu uống nước |
| Sửa lần uống nước (đã có, như khi chạm ở Nhật ký) | Đổi lượng, giờ hoặc xóa một lần nước đã ghi | Mục Hôm nay của màn chính | Màn chính |
| Mời bật nhắc giờ (đã có) | Màn xin đồng ý lần đầu như khi đặt lịch uống bổ sung | Tạo xong, bật công tắc | Màn chính |
| Thông báo "Đến giờ uống nước" (mới) | Nhắc, ghi bằng một chạm | Hệ thống | Ghi nền; màn chính |

## Wireframe

### Thẻ Nước ở Hôm nay

```
Thời gian biểu tắt hoặc chưa có:
┌────────────────────────────────────────┐
│ 💧 Nước uống                         › │
│    600 ml                              │
│    Tham chiếu 3,7 L/ngày (cả thức ăn)  │
│    [+50 ml]  [Khác…]                   │
└────────────────────────────────────────┘

Đang bật, chưa tới giờ
┌────────────────────────────────────────┐
│ 💧 Nước uống           Lần tới 13:00 › │
│    600 ml                              │
│    Tham chiếu 3,7 L/ngày (cả thức ăn)  │
│    [+50 ml]  [Khác…]                   │
└────────────────────────────────────────┘

Tới giờ: từ đúng giờ tới 2 giờ sau, chưa đánh dấu
┌────────────────────────────────────────┐
│ 💧 Nước uống           Lần tới 13:00 › │
│    600 ml                              │
│    Đến giờ 11:00 · 200 ml   [Đã uống]  │
│    [+50 ml]  [Khác…]                   │
└────────────────────────────────────────┘

Hết các giờ của hôm nay
┌────────────────────────────────────────┐
│ 💧 Nước uống            Đã uống 7/8 ›  │
│    1.850 ml                            │
│    Tham chiếu 3,7 L/ngày (cả thức ăn)  │
│    [+50 ml]  [Khác…]                   │
└────────────────────────────────────────┘
```

- Chạm thẻ (trừ các nút) mở Thời gian biểu uống nước. Trước đây chạm thẻ mở Ghi nước; Ghi nước có chọn giờ nay vào bằng ＋ → Nước.
- Đuôi tiêu đề, chữ xám cạnh mũi tên: "Lần tới {giờ}" là giờ chưa đánh dấu kế tiếp sau bây giờ. Qua giờ cuối của ngày thì "Đã uống {đã}/{tổng}", chỉ đếm các giờ có trong hôm nay. Tắt hoặc chưa có thì không có đuôi.
- Chữ lớn không đủ chỗ thì đuôi xuống dòng dưới tên thẻ, mũi tên vẫn ở góc; tên thẻ không bị bẻ giữa từ (ảnh mẫu, chữ 200%).
- Tới giờ: dòng tham chiếu nhường chỗ cho dòng "Đến giờ {giờ} · {ml} ml" và nút "Đã uống". Đánh dấu xong thì dòng tham chiếu (kèm dấu tích khi đã gần mức tham chiếu) hiện lại. Thẻ không cao thêm dòng nào.
- "Đã uống" ghi lượng của giờ đó, tính giờ lúc chạm. Ghi xong có thông báo nhỏ "Đã thêm {ml} ml · tổng {tổng} ml" kèm "Hoàn tác", cùng câu với "+50 ml".
- Hai giờ cùng đang trong khung (cách nhau 1 giờ): thẻ chỉ hỏi giờ gần nhất. Giờ trước vẫn đánh dấu được ở màn thời gian biểu.
- Thẻ không có "Uống sớm?", "Bỏ qua", "Đánh dấu": các nút này chỉ ở màn thời gian biểu, để thẻ vẫn gọn (yêu cầu 07/12/2026).
- Nước không có giới hạn an toàn nên thẻ không có cảnh báo, không có màu chê trách.
- Ngày khác hôm nay (xem lại ngày cũ): thẻ như hiện nay, không có đuôi, không có nút.
- Đã tắt thẻ Nước ở Hiển thị: vào thời gian biểu qua Tôi → Nhắc giờ hoặc chạm thông báo.
- Trình đọc màn hình: dòng tới giờ đọc "Đến giờ uống nước 11:00, 200 mililit"; nút đọc "Đã uống 200 mililit nước lúc 11:00".

### Thời gian biểu uống nước: chưa có

```
┌────────────────────────────────────────┐
│ ←  Thời gian biểu uống nước             │
├────────────────────────────────────────┤
│                                        │
│                 [💧]                    │
│    Đặt các giờ uống nước trong ngày.   │
│    Tới giờ máy nhắc, bạn chạm một lần  │
│    là ghi.                             │
│                                        │
│              [Tạo nhanh]               │
│             Thêm từng giờ              │
│                                        │
└────────────────────────────────────────┘
```

- "Tạo nhanh" mở Tạo thời gian biểu. "Thêm từng giờ" mở Thêm giờ; thêm xong là có thời gian biểu một giờ, đang bật.

### Thời gian biểu uống nước: đang bật, mục Hôm nay

```
┌────────────────────────────────────────┐
│ ←  Thời gian biểu uống nước             │
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ 💧 8 giờ · 1.600 ml/ngày   [●━]  ⋮ │ │
│ │    Tới giờ máy nhắc                 │ │
│ └────────────────────────────────────┘ │
│  ( Hôm nay )        Các giờ            │
│ ┌────────────────────────────────────┐ │
│ │ 07:00  200 ml                     › │ │
│ │   ✓    Đã uống 07:05                │ │
│ │   │                                 │ │
│ │ 09:00  200 ml                       │ │
│ │   ◷    Chưa đánh dấu                │ │
│ │   │    [Đánh dấu] (Bỏ qua)          │ │
│ │ 11:00  200 ml                       │ │
│ │   ◷    [Đã uống] (Bỏ qua)           │ │
│ │ 13:00  200 ml                       │ │
│ │   ○    (Uống sớm?) (Bỏ qua)         │ │
│ │ 15:00  200 ml                       │ │
│ │   —    Đã bỏ qua                    │ │
│ │   │    (Hủy bỏ qua)                 │ │
│ │ 17:00  200 ml                       │ │
│ │   ○    (Bỏ qua)                     │ │
│ │  …     19:00, 21:00 như 17:00       │ │
│ └────────────────────────────────────┘ │
│  Tham chiếu 3,7 L/ngày (cả thức ăn).   │
│  Lượng mỗi giờ do bạn chọn.            │
└────────────────────────────────────────┘
```

- **Dòng đầu** như dòng thời gian biểu ở tab Bổ sung: ô biểu tượng nước (tắt thì xám), "{số giờ} giờ · {tổng} ml/ngày", dòng phụ trạng thái, công tắc, ⋮ ("Tạo lại nhanh", "Xóa thời gian biểu"). Không có ô tên vì chỉ có một thời gian biểu. Số và đơn vị không tách dòng (dấu cách không ngắt, như dòng tham chiếu của thẻ Nước); máy hẹp thì xuống dòng sau "ml/".
- **Hai mục** "Hôm nay", "Các giờ", mặc định Hôm nay. Mở từ thông báo thì vào Hôm nay. Đang tắt thì không có hai mục này.
- **Hôm nay** là dòng thời gian như Lần uống hôm nay của bổ sung: giờ, dấu trạng thái (✓ đã uống, đồng hồ đang tới hoặc quá giờ, — đã bỏ qua, vòng viền chưa tới), tên dòng là lượng. Nút theo bảng của đặc tả, tính theo giờ hẹn:
  - sớm hơn 1 giờ trước: "Bỏ qua";
  - trong 1 giờ trước: "Uống sớm?", "Bỏ qua";
  - từ đúng giờ tới 2 giờ sau: "Đã uống" (nền nhạt), "Bỏ qua";
  - quá 2 giờ: dòng "Chưa đánh dấu", nút "Đánh dấu" (nền nhạt), "Bỏ qua";
  - đã uống: "Đã uống {giờ ghi}", mũi tên; chạm mở lần nước đó ở Sửa lần uống nước (như chạm ở Nhật ký) để đổi lượng, giờ hoặc xóa. Xóa lần nước thì giờ đó trở lại chưa đánh dấu;
  - đã bỏ qua: "Đã bỏ qua", nút "Hủy bỏ qua".
- "Đã uống", "Uống sớm?" ghi ngay lượng của giờ đó, tính giờ lúc chạm; thông báo nhỏ "Đã thêm {ml} ml · tổng {tổng} ml" kèm "Hoàn tác". "Đánh dấu" mở đồng hồ chọn giờ đã uống (sẵn giờ hẹn, không chọn quá bây giờ) rồi mới ghi. "Bỏ qua" không có thông báo nhỏ: dòng đổi ngay sang "Đã bỏ qua", có "Hủy bỏ qua".
- Bỏ qua hoặc đánh dấu trước giờ thì tới giờ máy không kêu.
- Nút vừa chạm hiện vòng quay nhỏ trong lúc ghi. Chạm thêm trong lúc đó thì bỏ qua, nhưng không nút nào mờ đi (chủ dự án báo nháy 10/12/2026).
- Giờ chỉ có từ ngày mai (tạo, sửa hay bật sau giờ đó) không có trong Hôm nay. Hôm nay không còn giờ nào thì thay dòng thời gian bằng một dòng chữ: "Hôm nay không còn giờ nào. Từ mai nhắc đủ {n} giờ."
- **Thẻ báo ở đầu màn**, dưới dòng đầu, chỉ khi thời gian biểu đang bật:
  - Nhắc giờ ở tab Tôi chưa bật: "Nhắc giờ đang tắt nên tới giờ không có thông báo. Vẫn đánh dấu được ở đây." Nút "Bật nhắc giờ" mở Tôi → Nhắc giờ. Dòng phụ của dòng đầu là "Không có thông báo".
  - Máy chưa cho nhắc đúng giờ: thẻ đang có ở Nhắc giờ, nút "Cho phép nhắc đúng giờ".
  - Máy chặn thông báo của app (thêm khi làm PR 3): thẻ đang có ở Nhắc giờ, nút "Mở cài đặt"; dòng phụ của dòng đầu là "Không có thông báo".
- Chế độ thận trọng: dòng nhắc chung ở đầu màn như các màn khác.
- **Lời cuối màn**, ở cả hai mục: mức tham chiếu như thẻ Nước, kèm "Lượng mỗi giờ do bạn chọn." Không so sánh tổng với mức tham chiếu. Chưa có mức tham chiếu (thiếu hồ sơ) thì chỉ còn câu sau.

### Thời gian biểu uống nước: mục Các giờ, và lúc đang tắt

```
Đang bật, mục Các giờ                     Đang tắt
┌──────────────────────────────────┐    ┌──────────────────────────────────┐
│ 💧 8 giờ · 1.600 ml/ngày [●━]  ⋮ │    │ ◌ 8 giờ · 1.600 ml/ngày [━○]  ⋮ │
│    Tới giờ máy nhắc              │    │   Đang tắt, không nhắc           │
│  Hôm nay      ( Các giờ )        │    │ ┌──────────────────────────────┐ │
│ ┌──────────────────────────────┐ │    │ │ 07:00               200 ml › │ │
│ │ 07:00               200 ml › │ │    │ │ 09:00               200 ml › │ │
│ │ 09:00               200 ml › │ │    │ │ …                            │ │
│ │ …                            │ │    │ │ 21:00               200 ml › │ │
│ │ 21:00               200 ml › │ │    │ └──────────────────────────────┘ │
│ └──────────────────────────────┘ │    │ ┌──────────────────────────────┐ │
│ ┌──────────────────────────────┐ │    │ │ ＋ Thêm giờ                 › │ │
│ │ ＋ Thêm giờ                 › │ │    │ └──────────────────────────────┘ │
│ └──────────────────────────────┘ │    │ Tham chiếu …                     │
│ Tham chiếu 3,7 L/ngày (cả thức   │    └──────────────────────────────────┘
│ ăn). Lượng mỗi giờ do bạn chọn.  │
└──────────────────────────────────┘
```

- Các giờ xếp theo giờ; mỗi dòng: giờ, lượng, mũi tên; chạm mở Sửa giờ.
- "Thêm giờ" mở Thêm giờ. Đủ 24 giờ thì không còn dòng này, thay bằng lời "Tối đa 24 giờ một ngày."
- Đang tắt: dòng đầu xám, dòng phụ "Đang tắt, không nhắc", không có hai mục; các giờ vẫn sửa, thêm, bỏ được. Bật lại thì chạy lại đủ các giờ.
- Bật: thông báo nhỏ "Đã bật. Hôm nay nhắc từ {giờ}" (hôm nay hết giờ thì "Đã bật. Nhắc từ ngày mai"). Nhắc giờ chưa bật thì mở màn mời bật nhắc giờ như lúc đặt lịch uống bổ sung lần đầu; "Để sau" thì thời gian biểu vẫn bật, đầu màn có thẻ báo ở trên.
- Tắt: thông báo nhỏ "Đã tắt thời gian biểu uống nước". Thẻ Nước trở về như cũ.
- Công tắc gạt ngay khi chạm; lưu lỗi thì gạt lại và báo "Chưa lưu được. Thử lại".

### Tạo thời gian biểu (toàn màn)

```
┌────────────────────────────────────────┐
│ ✕  Tạo thời gian biểu              Tạo │
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ ⏰ Từ                      07:00 ✎ │ │
│ │ 🌙 Đến                     21:00 ✎ │ │
│ └────────────────────────────────────┘ │
│  Cách nhau                             │
│  (1 giờ) (1,5 giờ) [2 giờ] (3 giờ)     │
│  Mỗi lần, chọn nhanh (ml)              │
│  (50) (100) (150) [200]                │
│ ┌────────────────────────────────────┐ │
│ │ Số khác                         ml │ │
│ └────────────────────────────────────┘ │
│  Xem trước                             │
│ ┌────────────────────────────────────┐ │
│ │ 8 giờ · 1.600 ml/ngày              │ │
│ │ 07:00 · 09:00 · 11:00 · 13:00 ·    │ │
│ │ 15:00 · 17:00 · 19:00 · 21:00      │ │
│ └────────────────────────────────────┘ │
│  Hôm nay nhắc từ 13:00; các giờ đã qua │
│  tính từ ngày mai. Tạo xong vẫn sửa    │
│  được từng giờ.                        │
└────────────────────────────────────────┘
```

- "Từ", "Đến" sẵn giờ thức dậy, giờ đi ngủ ở Giờ trong ngày (giờ ngủ sau nửa đêm thì "Đến" là 23:00). Chạm mở đồng hồ chọn giờ.
- "Cách nhau" sẵn 2 giờ. "Mỗi lần" chưa chọn gì lúc mở: chọn nhanh dùng đúng các mức của màn Ghi nước (50, 100, 150, 200 ml), app không đưa thêm con số nào. Chọn một mức thì ô "Số khác" trống; gõ "Số khác" thì bỏ chọn mức, như màn Ghi nước.
- Giờ cuối không vượt "Đến": 07:00 đến 21:30, cách 2 giờ, ra 07:00 … 21:00.
- Xem trước cập nhật ngay. Chưa có lượng thì chỉ có "{n} giờ" và các giờ. Danh sách dài thì xuống dòng, không cắt.
- Lời dưới xem trước chỉ hiện khi có giờ đã qua lúc này: "Hôm nay nhắc từ {giờ}; các giờ đã qua tính từ ngày mai. Tạo xong vẫn sửa được từng giờ." Qua hết thì "Các giờ này hôm nay đã qua, nhắc từ ngày mai."
- "Tạo" khóa tới khi giờ và lượng hợp lệ. Bấm thì "Tạo" thành vòng quay nhỏ, ✕ tắt (như biểu mẫu khác). Tạo xong: đóng, màn chính ở mục Hôm nay, đang bật; thông báo nhỏ "Đã tạo thời gian biểu uống nước. Hôm nay nhắc từ {giờ}." Nhắc giờ chưa bật thì sau đó mở màn mời bật.
- **Tạo lại nhanh** (⋮): cùng biểu mẫu, tiêu đề "Tạo lại thời gian biểu", nút "Tạo lại". "Từ", "Đến" sẵn giờ đầu và giờ cuối đang có; "Cách nhau" sẵn khoảng cách đang có nếu các giờ cách đều và trùng một mức, không thì 2 giờ; "Mỗi lần" sẵn lượng đang có nếu mọi giờ cùng lượng, không thì để trống. Bấm "Tạo lại" thì hỏi trước (mục Hỏi trước).

### Thêm giờ, Sửa giờ (toàn màn)

```
┌────────────────────────────────────────┐
│ ✕  Sửa giờ 11:00                   Lưu │
├────────────────────────────────────────┤
│ ┌────────────────────────────────────┐ │
│ │ ◷ Giờ uống                 10:30 ✎ │ │
│ └────────────────────────────────────┘ │
│  10:30 hôm nay đã qua, tính từ ngày    │
│  mai.                                  │
│  Mỗi lần, chọn nhanh (ml)              │
│  (50) (100) (150) [200]                │
│ ┌────────────────────────────────────┐ │
│ │ Số khác                         ml │ │
│ └────────────────────────────────────┘ │
│ ┌────────────────────────────────────┐ │
│ │ 🗑 Bỏ giờ này                       │ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

- **Sửa giờ**: sẵn giờ và lượng đang có; "Lưu" chỉ bật khi đã đổi. Chỉ đổi lượng thì giờ đó vẫn tính từ hôm nay.
- **Thêm giờ**: tiêu đề "Thêm giờ", nút "Thêm"; dòng giờ ghi "Chọn giờ", chạm mở đồng hồ; lượng chưa chọn; không có "Bỏ giờ này".
- Giờ đã có: lỗi dưới dòng giờ "Đã có giờ {giờ}." và khóa nút lưu.
- Giờ mới đã qua lúc này: lời nhỏ dưới dòng giờ "{giờ} hôm nay đã qua, tính từ ngày mai."
- Lượng ngoài 1 đến 5.000 ml: lỗi dưới ô như màn Ghi nước.
- "Bỏ giờ này" hỏi trước (mục Hỏi trước); bỏ xong thì đóng, thông báo nhỏ "Đã bỏ giờ {giờ}". Giờ cuối cùng thì hỏi như Xóa thời gian biểu, vì thời gian biểu không còn giờ nào.

### Hỏi trước

```
┌──────────────────────────────────────┐   ┌──────────────────────────────────────┐
│ Xóa thời gian biểu uống nước?        │   │ Thay các giờ hiện có?                │
│                                      │   │                                      │
│ Các giờ và dấu đã uống bị xóa. Nước  │   │ 8 giờ hiện có được thay bằng 6 giờ   │
│ đã ghi vẫn ở Nhật ký.                │   │ mới. Nước đã ghi vẫn ở Nhật ký.      │
│                                      │   │                                      │
│                     Hủy     Xóa      │   │                     Hủy    Tạo lại   │
└──────────────────────────────────────┘   └──────────────────────────────────────┘

┌──────────────────────────────────────┐
│ Bỏ giờ 11:00?                        │
│                                      │
│ Từ hôm nay không còn giờ này. Nước   │
│ đã ghi vẫn ở Nhật ký.                │
│                                      │
│                    Hủy     Bỏ giờ    │
└──────────────────────────────────────┘
```

- Nút xóa, bỏ màu cảnh báo như các hộp hỏi xóa khác.
- Xóa xong: màn về trạng thái chưa có; thông báo nhỏ "Đã xóa thời gian biểu uống nước" kèm "Hoàn tác" (trả đủ các giờ, công tắc và dấu của hôm nay).
- Tạo lại xong: thông báo nhỏ "Đã tạo lại thời gian biểu. Hôm nay nhắc từ {giờ}."

### Tôi → Nhắc giờ

```
┌────────────────────────────────────────┐
│ ←  Nhắc giờ                             │
├────────────────────────────────────────┤
│  Nhắc uống                             │
│ ┌────────────────────────────────────┐ │
│ │ Thông báo nhắc giờ           [●━]  │ │
│ │ Bấm "Đã uống" trên thông báo …     │ │
│ │ Hiện tên sản phẩm trên thông báo   │ │
│ │ Mặc định màn hình khóa …     [●━]  │ │
│ │ Thời gian biểu uống nước         › │ │
│ │ Đang bật · 8 giờ mỗi ngày          │ │
│ └────────────────────────────────────┘ │
│  Khác                                  │
│ ┌────────────────────────────────────┐ │
│ │ Báo khi sản phẩm sắp hết     [●━]  │ │
│ └────────────────────────────────────┘ │
└────────────────────────────────────────┘
```

- Dòng cuối nhóm "Nhắc uống", chỉ có khi nhắc giờ đã bật (chưa bật thì màn là lời mời bật như hiện nay). Dòng phụ: "Đang bật · {n} giờ mỗi ngày", "Đang tắt" hoặc "Chưa có". Chạm mở màn thời gian biểu.

### Thông báo

```
┌────────────────────────────────────────┐
│ 💧 WholeWell · bây giờ                  │
│ Đến giờ uống nước · 10:00              │
│ 200 ml                                 │
│ Đã uống          Nhắc sau 30 phút      │
└────────────────────────────────────────┘
```

- Kênh riêng "Nhắc uống nước": có chuông như nhắc uống bổ sung, tắt tiếng riêng được trong cài đặt máy. Không phải báo thức toàn màn hình.
- Màn hình khóa hiện đủ giờ và lượng: không nói gì về sức khỏe hay sản phẩm (đặc tả đã chốt).
- "Đã uống": ghi nền, không mở app (Android 12 trở lên cần mở khóa máy); ghi xong thông báo mất, Toast "Đã ghi {ml} ml nước". Ghi lỗi hoặc quá 8 giây: thông báo đổi thành "Chưa ghi được lần uống nước. Chạm để ghi trong app."
- "Nhắc sau 30 phút": thông báo đổi thành "Sẽ nhắc lại lúc {giờ}" rồi mất sau 5 giây (như nhắc uống bổ sung), 30 phút sau hiện lại. Quá 2 giờ sau giờ hẹn thì không có nút này.
- Mỗi lúc chỉ một thông báo nước: giờ sau thay giờ trước chưa bấm; tự mất sau 2 giờ.
- Chạm thông báo: mở màn thời gian biểu, mục Hôm nay.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ Nước | Tắt hoặc chưa có: như hiện nay | "Đã uống" có vòng quay nhỏ; chạm thêm bỏ qua | "Chưa lưu được. Thử lại", nút giữ nguyên | Không có (nước không có giới hạn an toàn) |
| Thời gian biểu | Chưa có: lời giới thiệu, "Tạo nhanh", "Thêm từng giờ". Hôm nay hết giờ: một dòng chữ | Đang đọc: vòng quay sau một thoáng, như màn khác. Đang ghi: vòng quay trên nút vừa chạm, không nút nào mờ | Đọc lỗi: "Chưa đọc được thời gian biểu" kèm "Thử lại". Ghi lỗi: "Chưa lưu được. Thử lại", giữ nguyên | Nhắc giờ chưa bật; máy chưa cho nhắc đúng giờ: thẻ báo ở đầu |
| Tạo, Thêm giờ, Sửa giờ | Thêm giờ: chưa có giờ, chưa có lượng, nút lưu khóa | Nút lưu thành vòng quay nhỏ, ✕ tắt | Lưu lỗi: hộp "Chưa lưu được" một nút "Đóng", giữ biểu mẫu. Lỗi ô: "Đến" sớm hơn "Từ", trùng giờ, lượng ngoài 1 đến 5.000 ml | Giờ đã qua: lời nhỏ "tính từ ngày mai" |
| Nhắc giờ, dòng nước | Chưa có: dòng phụ "Chưa có" | — | — | — |
| Thông báo | — | Ghi nền tối đa 8 giây | Đổi thành lời mời ghi trong app | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ Nước, đuôi tiêu đề | "Lần tới {giờ}"; qua giờ cuối: "Đã uống {đã}/{tổng}" |
| Thẻ Nước, tới giờ | "Đến giờ {giờ} · {ml} ml", nút "Đã uống" |
| Ghi xong (thẻ, màn) | "Đã thêm {ml} ml · tổng {tổng} ml", "Hoàn tác" |
| Màn, tiêu đề | "Thời gian biểu uống nước" |
| Màn, chưa có | "Đặt các giờ uống nước trong ngày. Tới giờ máy nhắc, bạn chạm một lần là ghi."; "Tạo nhanh"; "Thêm từng giờ" |
| Dòng đầu | "{n} giờ · {tổng} ml/ngày"; dòng phụ "Tới giờ máy nhắc", "Không có thông báo" (Nhắc giờ chưa bật), "Đang tắt, không nhắc" |
| Dòng đầu, trình đọc | công tắc "Bật thời gian biểu uống nước"; ⋮ "Tùy chọn thời gian biểu" |
| ⋮ | "Tạo lại nhanh", "Xóa thời gian biểu" |
| Bật, tắt | "Đã bật. Hôm nay nhắc từ {giờ}", "Đã bật. Nhắc từ ngày mai", "Đã tắt thời gian biểu uống nước" |
| Hai mục | "Hôm nay", "Các giờ" |
| Hôm nay, dòng giờ | "{ml} ml"; "Đã uống {giờ}", "Chưa đánh dấu", "Đã bỏ qua"; nút "Uống sớm?", "Đã uống", "Đánh dấu", "Bỏ qua", "Hủy bỏ qua" (cùng chữ với Lần uống hôm nay) |
| Hôm nay, hết giờ | "Hôm nay không còn giờ nào. Từ mai nhắc đủ {n} giờ." |
| Các giờ | "{giờ}", "{ml} ml"; "Thêm giờ"; đủ 24: "Tối đa 24 giờ một ngày." |
| Lời cuối màn | "Tham chiếu {lít} L/ngày (cả thức ăn). Lượng mỗi giờ do bạn chọn." |
| Thẻ báo | "Nhắc giờ đang tắt nên tới giờ không có thông báo. Vẫn đánh dấu được ở đây.", nút "Bật nhắc giờ"; "Chưa có quyền gửi thông báo trên máy này.", nút "Mở cài đặt" |
| Lời mời bật nhắc giờ (sửa khi làm PR 3) | "Nhận thông báo khi tới giờ uống bổ sung, uống nước."; thêm ý "Nhắc uống nước hiện giờ và lượng nước, cả trên màn hình khóa." |
| Tạo | "Tạo thời gian biểu", "Tạo"; "Từ", "Đến"; "Cách nhau": "1 giờ", "1,5 giờ", "2 giờ", "3 giờ"; "Mỗi lần, chọn nhanh (ml)"; "Số khác"; "Xem trước"; "{n} giờ · {tổng} ml/ngày" |
| Tạo, lời | "Hôm nay nhắc từ {giờ}; các giờ đã qua tính từ ngày mai. Tạo xong vẫn sửa được từng giờ."; "Các giờ này hôm nay đã qua, nhắc từ ngày mai." |
| Tạo, lỗi | "Giờ “Đến” sớm hơn giờ “Từ”." |
| Tạo xong | "Đã tạo thời gian biểu uống nước. Hôm nay nhắc từ {giờ}." |
| Tạo lại | "Tạo lại thời gian biểu", "Tạo lại"; hỏi "Thay các giờ hiện có?", "{n} giờ hiện có được thay bằng {m} giờ mới. Nước đã ghi vẫn ở Nhật ký."; xong "Đã tạo lại thời gian biểu. Hôm nay nhắc từ {giờ}." |
| Thêm giờ | "Thêm giờ", "Thêm"; "Giờ uống", "Chọn giờ" |
| Sửa giờ | "Sửa giờ {giờ}", "Lưu"; "Bỏ giờ này"; lỗi "Đã có giờ {giờ}."; lời "{giờ} hôm nay đã qua, tính từ ngày mai." |
| Bỏ giờ | hỏi "Bỏ giờ {giờ}?", "Từ hôm nay không còn giờ này. Nước đã ghi vẫn ở Nhật ký.", "Bỏ giờ"; xong "Đã bỏ giờ {giờ}" |
| Xóa | hỏi "Xóa thời gian biểu uống nước?", "Các giờ và dấu đã uống bị xóa. Nước đã ghi vẫn ở Nhật ký.", "Xóa"; xong "Đã xóa thời gian biểu uống nước", "Hoàn tác" |
| Nhắc giờ, dòng mới | "Thời gian biểu uống nước"; "Đang bật · {n} giờ mỗi ngày", "Đang tắt", "Chưa có" |
| Thông báo | kênh "Nhắc uống nước"; "Đến giờ uống nước · {giờ}"; "{ml} ml"; "Đã uống", "Nhắc sau 30 phút"; Toast "Đã ghi {ml} ml nước"; lỗi "Chưa ghi được lần uống nước. Chạm để ghi trong app." |

## Thành phần

Chỉ ghép thành phần đang có: `GroupCard`, `ListRow`, `DsSwitch`, `RowMenuButton`, `PillSegmented`, `RowActions`, `BusyLabel`, `PillChip`, `ValueTile`, `SectionHeader`, `SectionNote`, `NoticeCard`, `EmptyState` (có nút phụ), `DestructiveCard`, `DsAppBar`, `showConfirmDialog`, `AppFeedback`, thẻ Nước đang có. `DoseTimeSlot` (dòng thời gian của Lần uống hôm nay) chuyển từ `ui/schedule` ra `ui/core` vì hai tính năng cùng dùng. Không thêm thành phần mới vào `design_system`.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: không "nên uống", không mục tiêu, không phần trăm, không so tổng với mức tham chiếu; "Lượng mỗi giờ do bạn chọn".
- [x] Ẩn số calo: các màn này không có calo.
- [x] Tối đa 3 lần chạm: trên thông báo 1 chạm; trên thẻ Nước 1 chạm; trong màn 2 chạm (chạm thẻ, chạm nút).
- [x] Cỡ chữ 200% và máy 320 dp có trong ảnh mẫu; nút và chip đủ vùng chạm 32 dp; màu lấy từ `design_system` (đạt AA); trạng thái mỗi giờ có chữ, không chỉ dựa vào dấu màu.
- [x] Không quảng cáo (MVP).
- [x] Thông báo trên màn hình khóa chỉ có giờ và lượng nước, không có tên chất hay sản phẩm.
