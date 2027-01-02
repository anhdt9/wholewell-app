# Thiết kế UX: Đọc to khi đến giờ uống

Trạng thái: Đã duyệt (chủ dự án, 02/01/2027)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/doc-to-nhac-uong.md](../specs/doc-to-nhac-uong.md)

## Luồng người dùng

```mermaid
flowchart LR
  N[Tôi → Nhắc giờ] -->|bật Đọc to| G{Máy có giọng Việt?}
  G -->|có| B[Công tắc bật, hiện Nghe thử]
  G -->|không| T[Hộp thoại: mở phần giọng đọc của máy]
  C[Chi tiết sản phẩm] -->|Giọng đọc tên| S[Bảng chọn giọng, Nghe thử]
  R[Đến giờ uống] --> TB[Thông báo + đọc to] -->|bấm nút hoặc gạt| D[Dừng đọc]
```

## Danh sách màn hình

| Màn | Thay đổi |
|---|---|
| Nhắc giờ | Thêm công tắc "Đọc to khi đến giờ uống" và dòng "Nghe thử" |
| Chi tiết sản phẩm | Thêm dòng "Giọng đọc tên" ở nhóm Quản lý, chỉ khi đã bật đọc to |
| Bảng "Giọng đọc tên" | Mới |
| Thông báo nhắc uống | Thêm lượng đã đặt |

## Wireframe

### Nhắc giờ

```
│ Nhắc giờ                              │
│ ┌───────────────────────────────────┐ │
│ │ Thông báo nhắc giờ           [●─] │ │
│ │ Thông báo hiện tên sản phẩm và    │ │
│ │ lượng đã đặt, cả trên màn hình    │ │
│ │ khóa…                             │ │
│ │───────────────────────────────────│ │
│ │ Đọc to khi đến giờ uống      [●─] │ │
│ │ Đọc giờ, tên sản phẩm và lượng.   │ │
│ │ Người xung quanh có thể nghe thấy.│ │
│ │ Không đọc khi máy im lặng, rung.  │ │
│ │───────────────────────────────────│ │
│ │ Nghe thử                      [▶] │ │  ← chỉ khi đã bật
│ │───────────────────────────────────│ │
│ │ Thời gian biểu uống nước        › │ │
│ │ Lịch tập                        › │ │
│ └───────────────────────────────────┘ │
```

- Công tắc mặc định tắt. Tắt "Thông báo nhắc giờ" thì cả nhóm này ẩn như hiện nay.
- **Nghe thử** đọc đúng câu của giờ uống sắp tới, kể cả khi có nhiều sản phẩm. Chưa có lịch thì đọc câu mẫu: "Đến giờ uống, 7 giờ 30. Vitamin C. 1 viên." Đang đọc thì biểu tượng thành ■, chạm để dừng.
- Nghe thử vẫn đọc khi máy để im lặng, vì người dùng vừa bấm; dùng âm lượng đa phương tiện.

Thiếu giọng, ngay dưới công tắc:

```
│ ┌───────────────────────────────────┐ │
│ │ ⚠ Máy chưa có giọng tiếng Anh.    │ │
│ │   Tên tiếng Anh đang đọc bằng     │ │
│ │   giọng Việt.                     │ │
│ │                   [Tải giọng đọc] │ │
│ └───────────────────────────────────┘ │
```

### Chi tiết sản phẩm, nhóm Quản lý

```
│ Quản lý                               │
│ ┌───────────────────────────────────┐ │
│ │ [✎] Sửa sản phẩm                › │ │
│ │ [♪] Giọng đọc tên               › │ │  ← chỉ khi đã bật đọc to
│ │     Tự động                       │ │
│ │ [▣] Lưu trữ sản phẩm              │ │
│ │ [✕] Xóa hẳn sản phẩm              │ │
│ └───────────────────────────────────┘ │
```

### Bảng "Giọng đọc tên"

```
┌───────────────────────────────────────┐
│ Giọng đọc tên                         │
│ Life Extension Calcium Citrate with   │
│ Vitamin D                             │
│                                       │
│ (●) Tự động                           │
│     Đang đọc bằng tiếng Anh           │
│ ( ) Tiếng Việt                        │
│ ( ) Tiếng Anh                         │
│ ( ) Tiếng Pháp                        │
│ ( ) Tiếng Đức                         │
│ ( ) Tiếng Tây Ban Nha                 │
│ ( ) Tiếng Nhật                        │
│     Máy chưa có giọng này             │
│ ( ) Tiếng Hàn                         │
│ ( ) Tiếng Trung                       │
│                                       │
│ [Tải giọng đọc]                       │  ← chỉ khi có tiếng máy chưa có
│ ┌───────────────┐ ┌─────────────────┐ │
│ │  ▶ Nghe thử   │ │      Lưu        │ │
│ └───────────────┘ └─────────────────┘ │
└───────────────────────────────────────┘
```

- Chạm một tiếng là đọc thử tên bằng giọng đó luôn, không phải bấm thêm. "Nghe thử" để nghe lại.
- "Tự động" ghi rõ đang đọc bằng tiếng gì; tên lẫn hai tiếng ghi "Đang đọc bằng tiếng Việt và tiếng Anh".
- Tiếng máy chưa có giọng: dòng mờ, không chọn được.
- Đóng bảng là dừng đọc; chưa bấm Lưu thì không đổi gì.

### Thông báo

```
┌───────────────────────────────────────┐
│ [W] Đến giờ uống · 07:30              │
│     Life Extension Calcium Citrate    │
│     with Vitamin D · 2 viên nang      │
│     Đã uống   Nhắc sau 30 phút  Mở app│
└───────────────────────────────────────┘
```

Nhiều sản phẩm, khi mở rộng mỗi sản phẩm một dòng:

```
│ [W] Đến giờ uống · 08:00              │
│     Magie Citrate · 1 viên            │
│     Vitamin D3 + K2 · 1 viên nang mềm │
```

- Thu gọn thì nối bằng dấu phẩy như hiện nay. Lượng có trên thông báo kể cả khi không bật đọc to.
- Một sản phẩm có hai lịch cùng giờ: mỗi lịch một dòng, đọc cả hai. Màn Đặt lịch báo đây là "uống hai lần" và nút trên thông báo ghi "Đã uống cả 2", nên không cộng thành một dòng (sửa khi code, 02/01/2027).
- Bấm nút bất kỳ, gạt thông báo hoặc mở app: dừng đọc ngay.

## Câu đọc

| Trường hợp | Đọc |
|---|---|
| Một sản phẩm | "Đến giờ uống, 7 giờ 30. [tên]. 2 viên nang." |
| Nhiều sản phẩm | "Đến giờ uống, 8 giờ. [tên 1]. 1 viên. [tên 2]. 1 viên nang mềm." |
| Nửa viên, số lẻ | "Nửa viên.", "1 phẩy 5 viên." |
| Nhắc lại sau 30 phút | Đọc lại như lần đầu, giữ giờ trong thời gian biểu |

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Nhắc giờ | Chưa có lịch: Nghe thử đọc câu mẫu | Đang đọc: ■. Đang lưu: không mờ công tắc | Không đọc được: thông báo nhỏ "Máy không đọc được. Thử lại hoặc kiểm tra giọng đọc của máy." | Thiếu giọng Anh: thẻ kèm nút tải |
| Giọng đọc tên | Không có | Đang đọc: ■ | Như trên; lưu lỗi: hộp thoại chung | Tiếng chưa có giọng: dòng mờ có chữ |
| Thông báo | Không có | Đang đọc | Không đọc được: thông báo vẫn hiện bình thường | Không có |

Đã bật mà sau đó giọng Việt bị gỡ khỏi máy: công tắc vẫn bật, thẻ báo "Máy chưa có giọng tiếng Việt nên chưa đọc được." kèm "Tải giọng đọc".

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Công tắc | Đọc to khi đến giờ uống |
| Dòng phụ | Đọc giờ, tên sản phẩm và lượng. Người xung quanh có thể nghe thấy. Không đọc khi máy im lặng, rung hoặc Không làm phiền. |
| Nghe thử | Nghe thử / Dừng đọc (cho trình đọc màn hình) |
| Hộp thoại thiếu giọng Việt | Máy chưa có giọng tiếng Việt / Tải giọng tiếng Việt trong cài đặt của máy rồi bật lại. / Để sau · Mở cài đặt |
| Dòng ở Chi tiết | Giọng đọc tên |
| Nút ở bảng | Nghe thử · Lưu |
| Dòng phụ công tắc "Thông báo nhắc giờ" | Thông báo hiện tên sản phẩm và lượng đã đặt, cả trên màn hình khóa. Bấm "Đã uống" cần mở khóa máy trước khi ghi. |
| Lưu ý khi bật nhắc giờ lần đầu | • Thông báo nhắc uống bổ sung hiện tên sản phẩm và lượng đã đặt (ví dụ "2 viên"), cả trên màn hình khóa; không hiện tên chất hay hàm lượng. |
| Chính sách quyền riêng tư | Khi bạn bật đọc to, app chuyển giờ, tên sản phẩm và lượng cho bộ đọc có sẵn trên máy. App chỉ dùng giọng đã tải về máy, không dùng giọng cần mạng. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Chỉ đọc lượng người dùng đã đặt, không khuyên
- [ ] Bật trong 3 lần chạm: Tôi, Nhắc giờ, công tắc
- [ ] Cỡ chữ 200%: hai nút của bảng xếp dọc; vùng chạm 32 dp; tương phản AA
- [ ] Trình đọc màn hình đang bật: app không tự đọc thử khi chạm một tiếng, tránh hai giọng đè nhau; dùng nút Nghe thử
- [ ] Không quảng cáo
- [ ] `docs/design/README.md` mục An toàn: sửa dòng về thông báo trên màn hình khóa cho khớp (tên sản phẩm và lượng đã đặt)
