# Thiết kế UX: Theo thứ trong màn Thêm giờ, Sửa giờ

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/slot-weekly.md](../specs/slot-weekly.md)

## Luồng người dùng

```mermaid
flowchart LR
  B[Thời gian biểu uống] -- Thêm giờ --> E[Thêm giờ uống: giờ, lặp lại, sản phẩm]
  B -- chạm thẻ Mỗi ngày / Theo thứ --> F[Sửa giờ: đúng giờ và thứ đó]
  E -- Lưu, vượt giới hạn --> W[Bảng Lịch này vượt giới hạn an toàn, có ghi thứ]
  W -- Vẫn lưu --> B
  E -- Lưu --> B
  F -- Lưu --> B
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Thêm giờ uống, Sửa giờ | Thêm khối "Lặp lại" (Mỗi ngày, Theo thứ) dưới ô giờ; Theo thứ hiện 7 ô thứ | Thời gian biểu uống | Thời gian biểu uống |
| Thời gian biểu uống | Thẻ nhóm "Theo thứ": cùng bố cục thẻ "Mỗi ngày", chạm cả thẻ mở Sửa giờ; hai nhóm gập, mở được | Tab Bổ sung | Sửa giờ |
| Bảng Lịch này vượt giới hạn an toàn | Ghi các thứ vượt (như khi lưu từ Đặt lịch) | Thêm giờ, Sửa giờ | Như cũ |

## Wireframe

### Thêm giờ uống, Sửa giờ

```
┌──────────────────────────────────┐
│ ✕ Thêm giờ uống              Lưu │
├──────────────────────────────────┤
│ ⏱ Giờ uống           08:00     › │
│ [Sáng 07:00][Trưa 12:00][Tối …]  │
│ Lặp lại                          │
│ ( Mỗi ngày )( Theo thứ )         │
│ [T2][T3][T4][T5][T6][T7][CN]     │  ← chỉ khi Theo thứ
│ Uống vào giờ này                 │
│ ☑ Sản phẩm A                     │
│   Lượng mỗi lần ┌──────── viên ┐ │
│                 │ 1            │ │
│ ☐ Sản phẩm B                     │
│ ⓘ Lưu ý lịch …                   │
│ 🗑 Bỏ cả giờ này                  │  ← chỉ khi sửa
└──────────────────────────────────┘
```

- **Lặp lại** dùng đúng bộ điều khiển của màn Đặt lịch (nút chọn Mỗi ngày / Theo thứ, 7 ô chọn nhiều), nên người dùng không phải học thêm. Mặc định Mỗi ngày.
- **Theo thứ:** chọn nhiều trong 7 ô; chọn đủ 7 thì là "Mỗi ngày". Chưa chọn ô nào: dòng lỗi "Chọn ít nhất một thứ." và "Lưu" tắt.
- **Sửa giờ:** tiêu đề ghi giờ, và thứ nếu không phải mỗi ngày ("Sửa giờ 07:00 · Thứ 2, 4, 6"). Mở vào thì lặp lại và các ô thứ đã chọn sẵn đúng thẻ vừa chạm. Đổi thứ hay giờ rồi lưu: lịch cũ kết thúc, lịch mới theo giờ và thứ mới.
- Cùng giờ cùng thứ với thẻ đã có: dòng ghi chú "Giờ 07:00 (Thứ 2, 4, 6) đã có lịch; lưu thì gộp chung." Cùng giờ khác thứ: là thẻ khác, không ghi chú gộp.
- Đóng khi đã đổi: hỏi "Bỏ thay đổi?" như hiện nay (đổi lặp lại hay thứ tính là đã đổi).
- Lưu vượt giới hạn: bảng cảnh báo ghi thứ như màn Đặt lịch.

### Thời gian biểu uống (một thời gian biểu đang chạy)

```
│ Thời gian biểu của tôi      ⏻  ⋮ │
│ Mỗi ngày                         │
│ ┌ 08:00                       ›  ┐│
│ │ Canxi · 1 viên                 ││
│ └────────────────────────────────┘│
│ Theo thứ                         │
│ ┌ 08:00 · Thứ 2, 4, 6         ›  ┐│  ← chạm cả thẻ: Sửa giờ (cùng bố cục Mỗi ngày)
│ │ Sắt · 1 viên                   ││
│ │ Kẽm · 1 viên                   ││
│ └────────────────────────────────┘│
│ [ ＋ Thêm giờ ]                   │
```

- **Dòng "Theo thứ" cùng bố cục dòng "Mỗi ngày"** (chủ dự án 07/12/2026): giờ ở tiêu đề (kèm các thứ bằng chữ nhạt: "08:00 · Thứ 2, 4, 6"), các dòng sản phẩm ở dòng phụ, **một mũi tên cho cả thẻ**, chạm cả thẻ (kể cả chạm dòng sản phẩm) mở Sửa giờ. Không còn mũi tên và lối vào Đặt lịch ở từng dòng sản phẩm (muốn đổi ngày kết thúc thì vào Chi tiết sản phẩm).
- Thẻ chỉ gồm lịch có ngày kết thúc: thẻ không chạm được, không mũi tên (vì sửa ở Đặt lịch), như thẻ "Mỗi ngày" hiện nay. Nhóm "Không giờ cố định" không đổi (mỗi dòng sản phẩm mở Sửa lịch).
- **Kiểu hiển thị (chủ dự án 07/12/2026: "gọn gàng đẹp hơn, không cần border"):** các giờ của một nhóm là **dòng phẳng, không viền thẻ**, nối liền nhau và ngăn bằng đường kẻ mảnh thụt hai bên; dòng thấp hơn thẻ cũ (mật độ gọn, đệm dọc 8 dp); các thứ nối sau giờ bằng chữ nhạt, tên và lượng sản phẩm ở dòng phụ. Dùng cho Mỗi ngày, Theo thứ, Chỉ hôm nay và Không giờ cố định (ở nhóm này mỗi sản phẩm vẫn là một dòng chạm được).
- **Căn lề phải (chủ dự án 07/12/2026):** nút ba chấm của dòng thời gian biểu, mũi tên gập nhóm và mũi tên của các dòng giờ cùng một cột (tâm cách lề phải 28 dp), nên dòng đầu thời gian biểu lùi lề phải 4 dp (nút ba chấm rộng 48 dp, biểu tượng 24 dp nằm giữa) và các dòng giờ dùng lề phải 16 dp.
- **Gập, mở nhóm:** tiêu đề nhóm "Mỗi ngày" và "Theo thứ" chạm được, có mũi tên lên (đang mở) hoặc xuống (đang gập); gập thì ẩn các thẻ của nhóm, tiêu đề vẫn hiện. Mặc định mở cả hai; trạng thái chỉ nhớ khi còn ở màn Thời gian biểu uống.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thêm giờ uống, Sửa giờ | Chưa tích sản phẩm nào: "Lưu" tắt (như cũ) | "Lưu" có vòng quay | Chưa chọn thứ: "Chọn ít nhất một thứ."; lượng sai: như cũ; ghi lỗi: "Chưa lưu được" | Bảng vượt giới hạn có ghi thứ; ghi chú gộp giờ, uống hai lần, sản phẩm đang tạm dừng như cũ |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Khối lặp lại | "Lặp lại" · "Mỗi ngày" · "Theo thứ" (dùng lại chuỗi của Đặt lịch) |
| Chưa chọn thứ | "Chọn ít nhất một thứ." (dùng lại) |
| Tiêu đề khi sửa giờ theo thứ | "Sửa giờ {giờ} · {các thứ}" (mới) |
| Gộp giờ | "Giờ {giờ} ({các thứ}) đã có lịch; lưu thì gộp chung." (mới, chỉ khi không phải mỗi ngày) |

Tên thứ viết như các màn khác: "Thứ 2, 4, 6" · "Thứ 7, Chủ nhật" · "Mỗi ngày".

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [ ] Ẩn số calo được tôn trọng
- [ ] Tối đa 3 lần chạm cho thao tác chính (Thêm giờ, chọn Theo thứ và thứ, tích sản phẩm, Lưu)
- [ ] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA
- [ ] Không quảng cáo ở màn cảnh báo
