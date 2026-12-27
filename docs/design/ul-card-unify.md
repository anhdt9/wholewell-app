# Thiết kế UX: Thống nhất cách hiện chất vượt giới hạn an toàn

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/ul-card-unify.md](../specs/ul-card-unify.md) (đã duyệt 16/12/2026)

Không thêm màn, không đổi luồng. Bốn chỗ hiện chất vượt giới hạn an toàn (A–D trong đặc tả) dùng **một cách bày cho một chất** và **hai kiểu khung**. Lề, kiểu chữ, màu tông nguy hiểm giữ như hiện nay.

## Luồng người dùng

```mermaid
flowchart LR
  T[Hôm nay: khung Cảnh báo hôm nay] -- chạm một chất --> N[Chi tiết chất]
  B[Bảng chuông] -- chạm một chất --> N
  L[Lần uống hôm nay: khung Lịch hôm nay vượt…] -- chạm một chất --> S[Bảng cảnh báo lịch]
  E[Lưu lịch, cho uống lại] --> S
```

Chỉ đổi một chỗ so với hiện nay: ở Lần uống hôm nay, chạm **từng dòng** mở bảng cảnh báo lịch (trước đây chạm cả thẻ).

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, khung "Cảnh báo hôm nay" (A) | Dòng giới hạn thêm mức vượt: "Giới hạn … /ngày · vượt … (…%)" | Tab Hôm nay | Chi tiết chất |
| Bảng chuông, mục "Vượt giới hạn an toàn" (B) | Hai dòng "Vượt …", "Giới hạn …" gộp thành một dòng giới hạn như A | Chuông ở Hôm nay | Chi tiết chất |
| Lần uống hôm nay, khung đầu màn (C) | Thẻ một khối thành khung tóm tắt như A, mỗi chất một dòng chạm được | Bổ sung → Lần uống hôm nay | Bảng cảnh báo lịch |
| Bảng cảnh báo lịch (D) | Tiêu đề thẻ là tên chất, lượng đỏ ở đuôi; dòng giới hạn như A; thêm dòng phạm vi | Lưu lịch, cho uống lại, chạm C | Quay lại |

## Một chất (dùng ở cả bốn chỗ)

```
│ Natri                   3324 mg › │  dòng 1: tên (màu chữ của khung) · lượng (đỏ, số canh cột) · › khi chạm được
│ Giới hạn 2300 mg/ngày · vượt      │  dòng 2: "Giới hạn … /ngày · " màu chữ của khung,
│ 1024 mg (45%)                     │          "vượt … (…%)" đỏ, đậm 500; xuống dòng tự do
```

- Số và đơn vị nối bằng khoảng trắng không ngắt.
- **Chữ to** (lượng không vừa cạnh tên): lượng xuống dòng dưới tên, canh trái, như A hiện nay.
- **Phạm vi** (magie; vitamin A theo retinol; folate theo axit folic; niacin, vitamin E theo dạng tổng hợp):
  - khung tóm tắt (A, C): nối vào dòng 2: " · chỉ tính từ thuốc, thực phẩm bổ sung";
  - thẻ chi tiết (B, D): dòng riêng, chữ nhỏ: "Chỉ tính từ thuốc, thực phẩm bổ sung".
- Lịch (C, D): lượng là tổng theo lịch hôm nay; dòng 1 chỉ có tên chất, bỏ "theo lịch" và "/ngày" (tiêu đề khung, bảng đã nói "Lịch…").

## Wireframe

Khung 360 dp, chữ 100%.

### A. Hôm nay, khung "Cảnh báo hôm nay"

```
┌──────────────────────────────────┐  nền tông nguy hiểm nhạt, như hiện nay
│ ⚠ Cảnh báo hôm nay (3)        ✕  │
│ Natri                3324 mg   › │  ← cả mục là một nút, cao ≥ 48 dp
│ Giới hạn 2300 mg/ngày · vượt     │
│ 1024 mg (45%)                    │
│ ──────────────────────────────── │
│ Magie                 529 mg   › │
│ Giới hạn 350 mg/ngày · vượt      │
│ 179 mg (51%) · chỉ tính từ thuốc,│
│ thực phẩm bổ sung                │
│ ──────────────────────────────── │
│ Đường bổ sung        49,3 g hôm nay  ← không đổi
│ Vượt 10 g mỗi bữa: bữa sáng 17,3 g,
│ bữa phụ 32 g                     │
│ ──────────────────────────────── │
│ Xem lại liều bổ sung; hỏi bác sĩ │  ← không đổi
│ hoặc dược sĩ nếu đang dùng theo  │
│ đơn.                             │
└──────────────────────────────────┘
```

- Chạm một chất: ghi đã đọc, mở Chi tiết chất (không đổi).
- Giữ: tiêu đề, ✕, thứ tự, dòng đường bổ sung, câu khuyên cuối.

### B. Bảng chuông

```
┌──────────────────────────────────┐
│ Cảnh báo hôm nay   Đánh dấu đã đọc│
│ Vượt giới hạn an toàn (2)        │
│ ┌──────────────────────────────┐ │  thẻ lưu ý tông nguy hiểm, mỗi chất một thẻ
│ │ ⚠ Natri          3324 mg   › │ │
│ │ Giới hạn 2300 mg/ngày · vượt │ │
│ │ 1024 mg (45%)                │ │
│ │ Tất cả từ món ăn             │ │  ← nguồn của lượng (như hiện nay)
│ │ Lượng này đến từ món ăn trong│ │  ← câu về món ăn (như hiện nay)
│ │ ngày. Giới hạn an toàn là…   │ │
│ └──────────────────────────────┘ │
│ ┌──────────────────────────────┐ │
│ │ ⚠ Magie           529 mg   › │ │
│ │ Giới hạn 350 mg/ngày · vượt  │ │
│ │ 179 mg (51%)                 │ │
│ │ Chỉ tính từ thuốc, thực phẩm │ │  ← phạm vi, dòng riêng
│ │ bổ sung                      │ │
│ │ Từ bổ sung 500 mg · từ món ăn│ │
│ │ 29 mg                        │ │
│ └──────────────────────────────┘ │
│ …                                │
```

- Trước: dòng "Vượt 1024 mg (45%)" (đỏ) rồi dòng "Giới hạn 2300 mg". Nay một dòng như A.
- Chạm thẻ: mở Chi tiết chất (không đổi).

### C. Lần uống hôm nay

**Trước:**

```
│ ┌ ⚠ Lịch hôm nay vượt giới hạn  › ┐│
│ │   an toàn                       ││
│ │   Magie theo lịch: 500 mg/ngày  ││
│ │   Giới hạn: 350 mg/ngày · Vượt: ││
│ │   150 mg (43%)                  ││
│ └─────────────────────────────────┘│
```

**Sau:**

```
┌──────────────────────────────────┐  nền tông nguy hiểm nhạt, khung như A
│ ⚠ Lịch hôm nay vượt giới hạn an  │  ← tiêu đề, không có ✕
│   toàn                           │
│ Magie                 500 mg   › │  ← mỗi chất một nút, cao ≥ 48 dp
│ Giới hạn 350 mg/ngày · vượt      │
│ 150 mg (43%) · chỉ tính từ thuốc,│
│ thực phẩm bổ sung                │
│ ──────────────────────────────── │
│ Kẽm                    45 mg   › │
│ Giới hạn 40 mg/ngày · vượt 5 mg  │
│ (13%)                            │
└──────────────────────────────────┘
```

- Chạm một chất: mở bảng cảnh báo lịch (D) với mọi chất vượt của lịch hôm nay, như chạm cả thẻ trước đây.
- Không có câu khuyên cuối khung (bảng D có câu hỏi bác sĩ).

### D. Bảng cảnh báo lịch

```
┌──────────────────────────────────┐
│ Lịch này vượt giới hạn an toàn   │
│ ┌──────────────────────────────┐ │  chế độ thận trọng: dòng nhắc chung ở đầu (không đổi)
│ │ ⚠ Magie           500 mg     │ │  ← không có ›, không chạm được
│ │ Vào: thứ hai, thứ tư         │ │  ← khi không vượt cả 7 ngày (không đổi)
│ │ Giới hạn 350 mg/ngày · vượt  │ │
│ │ 150 mg (43%)                 │ │
│ │ Chỉ tính từ thuốc, thực phẩm │ │  ← mới: phạm vi
│ │ bổ sung                      │ │
│ │ Hỏi bác sĩ hoặc dược sĩ nếu  │ │
│ │ cần.                         │ │
│ └──────────────────────────────┘ │
│ ┌──────────────────────────────┐ │
│ │ ⚠ Canxi          3000 mg     │ │
│ │ Giới hạn 2500 mg/ngày · vượt │ │
│ │ 500 mg (20%)                 │ │
│ │ Chưa tính thức ăn; thức ăn sẽ│ │  ← giới hạn tính mọi nguồn (không đổi)
│ │ cộng thêm khi bạn ghi nhật ký│ │
│ │ Hỏi bác sĩ hoặc dược sĩ nếu  │ │
│ │ cần.                         │ │
│ └──────────────────────────────┘ │
│        [Vẫn lưu]     [ Sửa lịch ]│  ← nút như hiện nay
└──────────────────────────────────┘
```

- Trước: tiêu đề thẻ "Magie theo lịch: 500 mg/ngày", dòng "Giới hạn: 350 mg/ngày · Vượt: 150 mg (43%)" không tô đỏ.

### E. Bảng sau khi ghi (bổ sung 16/12/2026)

```
┌──────────────────────────────────┐
│ Vừa vượt giới hạn an toàn        │  ← tiêu đề bảng
│ ┌──────────────────────────────┐ │
│ │ ⚠ Magie              500 mg  │ │  ← UlFlagCard, không chạm
│ │ Giới hạn 350 mg/ngày ·       │ │
│ │ vượt 150 mg (43%)            │ │
│ │ Chỉ tính từ thuốc, thực phẩm │ │
│ │ bổ sung                      │ │
│ │ Trung bình 3 ngày qua cũng   │ │  ← chỉ khi trung bình từ 2 ngày cũng vượt
│ │ vượt: 420 mg                 │ │
│ │ Hỏi bác sĩ hoặc dược sĩ nếu  │ │
│ │ cần.                         │ │
│ └──────────────────────────────┘ │
│ ✓ Đã ghi lần uống 07:00 theo lịch│  ← không đổi
│ [          Đã hiểu             ] │
│          Hoàn tác lần ghi        │
└──────────────────────────────────┘
```

### F. Thẻ xem trước trên nút Lưu (bổ sung 16/12/2026)

```
┌──────────────────────────────────┐
│ ⚠ Sau lần này sẽ vượt giới hạn   │  ← tiêu đề giữ
│   an toàn:                       │
│   Magie               1000 mg    │
│   Giới hạn 350 mg/ngày · vượt    │
│   650 mg (186%) · chỉ tính từ    │
│   thuốc, thực phẩm bổ sung       │
└──────────────────────────────────┘
```

### Chữ 200%, 360 dp

```
┌──────────────────────────────────┐
│ ⚠ Cảnh báo hôm nay (3)        ✕  │
│ Natri                          › │
│ 3324 mg                          │  ← lượng xuống dòng dưới tên, vẫn đỏ
│ Giới hạn 2300 mg/ngày ·          │
│ vượt 1024 mg (45%)               │
```

Không cắt chữ ở bốn chỗ; khung, thẻ dài ra theo chữ.

## Trạng thái

| Chỗ | Không có chất vượt | Có chất vượt | Chế độ thận trọng |
|---|---|---|---|
| A | không có khung (hoặc chỉ dòng đường bổ sung, tông chú ý) | như wireframe | không đổi |
| B | không có mục "Vượt giới hạn an toàn" | như wireframe | không đổi |
| C | không có khung | như wireframe | không đổi |
| D | không mở | như wireframe | dòng nhắc chung ở đầu bảng (không đổi) |

Không có trạng thái tải hay lỗi mới: dữ liệu như hiện nay.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng giới hạn, phần đầu | Giới hạn {ul} {đơn vị}/ngày ·  |
| Dòng giới hạn, phần vượt (đỏ) | vượt {mức} {đơn vị} ({%}%) |
| Phạm vi, nối vào dòng giới hạn (A, C) | · chỉ tính từ thuốc, thực phẩm bổ sung / · chỉ tính bổ sung và thực phẩm tăng cường (đổi 27/12/2026, vì vitamin E tự nhiên trong viên cũng tính) |
| Phạm vi, dòng riêng (B, D) | Chỉ tính từ thuốc, thực phẩm bổ sung / Chỉ tính dạng tổng hợp (bổ sung, thực phẩm tăng cường) |
| Trợ năng một chất (A, B, C) | {tên}, {lượng}, giới hạn {ul} {đơn vị} mỗi ngày, vượt {mức} {đơn vị}, {%}%[, {phạm vi}]. Xem chi tiết |
| Trợ năng một chất ở C | như trên, cuối là "Xem cảnh báo lịch" |
| Tiêu đề khung C | Lịch hôm nay vượt giới hạn an toàn (không đổi) |

Các chữ khác (tiêu đề A, B, D; câu khuyên; nguồn; câu món ăn; "Vào: …"; "Chưa tính thức ăn…"; "Hỏi bác sĩ…") giữ nguyên.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn ("giới hạn an toàn")
- [x] Ẩn số calo được tôn trọng (không liên quan calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (không đổi số lần chạm)
- [x] Cỡ chữ 200%, vùng chạm ≥ 48 dp mỗi chất, tương phản AA (màu đang dùng)
- [x] Không quảng cáo ở màn cảnh báo
