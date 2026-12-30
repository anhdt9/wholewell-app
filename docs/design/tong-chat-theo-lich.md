# Thiết kế UX: Tổng các chất theo lịch uống

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/tong-chat-theo-lich.md](../specs/tong-chat-theo-lich.md)

## Luồng người dùng

```mermaid
flowchart LR
  TT[Thời gian biểu uống] -- 'Tổng các chất theo lịch' --> T[Tổng các chất theo lịch]
  M[Thời gian biểu của Mẹ] -- 'Tổng các chất theo lịch' --> TM[Tổng các chất của Mẹ]
  T -- chạm một chất --> X[Mở ra: từng sản phẩm]
  TM -- chạm một chất --> X
  X -- chạm sản phẩm --> P[Chi tiết sản phẩm]
  X -- 'Xem chi tiết chất', chỉ chủ máy --> D[Chi tiết chất]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thời gian biểu uống (đổi) | Dòng "Tổng các chất theo lịch" thay dòng "Chất có trong nhiều sản phẩm" | Tab Bổ sung | Tổng các chất theo lịch |
| Thời gian biểu của một người nhà (đổi) | Thêm dòng "Tổng các chất theo lịch" | Kho dùng chung | Tổng các chất của {tên} |
| Tổng các chất theo lịch (mới, dùng chung cho chủ máy và người nhà) | Mỗi chất một dòng: tổng mỗi ngày, giới hạn; mở ra thấy từng sản phẩm | Hai màn trên | Chi tiết sản phẩm, Chi tiết chất |
| Chất có trong nhiều sản phẩm (bỏ) | Màn mới đã gồm đủ | — | — |

## Wireframe

### Dòng mở màn

```
Thời gian biểu uống (chủ máy)              Thời gian biểu của Mẹ
│ ＋ Thêm giờ                        › │   │ ● Mẹ · Nữ 66                       │
│ ⏸ Tạm dừng                         › │   │   2 giờ · 2 sản phẩm               │
│ ✓ Xem lại lịch uống                › │   │ ⚠ Lịch vượt giới hạn: Vitamin D  › │
│ ▤ Tổng các chất theo lịch          › │   │ 08:00 …                          › │
│   18 chất                            │   │ 20:30 …                          › │
                                           │ ＋ Thêm giờ cho Mẹ               › │
                                           │ ▤ Tổng các chất theo lịch        › │
                                           │   9 chất                           │
```

- Ẩn khi lịch 7 ngày tới không có chất nào.
- Cảnh báo "Lịch vượt giới hạn" của người nhà giữ nguyên chỗ và cách mở.

### Tổng các chất theo lịch (chủ máy)

```
┌───────────────────────────────────────┐
│ ‹  Tổng các chất theo lịch            │
├───────────────────────────────────────┤
│ Theo lịch trong 7 ngày tới, không     │
│ phải lượng đã uống. Chưa tính thức ăn.│  ← SectionNote
│                                       │
│ Vượt giới hạn an toàn                 │  ← SectionHeader, chỉ khi có
│ ┌───────────────────────────────────┐ │
│ │ Kẽm                    45 mg/ngày ⌃│ │  ← chất vượt mở sẵn
│ │ ⚠ Vượt giới hạn an toàn 40 mg      │ │
│ │   (vượt 13%)                       │ │
│ │    Viên kẽm            25 mg/ngày  │ │  ← ListSubRow, chạm mở sản phẩm
│ │    Viên tổng hợp       15 mg/ngày  │ │
│ │    B-complex            5 mg/ngày  │ │
│ │    Hỏi bác sĩ hoặc dược sĩ nếu cần.│ │
│ │    Xem chi tiết chất             › │ │
│ └───────────────────────────────────┘ │
│                                       │
│ Vitamin                               │
│ ┌───────────────────────────────────┐ │
│ │ Vitamin B12           525 µg/ngày ⌄│ │  ← gập: tên, tổng
│ │ ───────────────────────────────── │ │
│ │ Vitamin D3             45 µg/ngày ⌄│ │
│ │ Giới hạn an toàn 100 µg            │ │  ← có giới hạn thì thêm dòng phụ
│ └───────────────────────────────────┘ │
│                                       │
│ Khoáng chất                           │
│ ┌───────────────────────────────────┐ │
│ │ Magie                 200 mg/ngày ⌃│ │  ← đang mở
│ │ Giới hạn an toàn 350 mg · chỉ tính │ │
│ │ bổ sung                            │ │
│ │    Magie              200 mg/ngày  │ │
│ │    Xem chi tiết chất             › │ │
│ │ ───────────────────────────────── │ │
│ │ Sắt                    10 mg/ngày ⌄│ │
│ │ Ngày nhiều nhất · Giới hạn an toàn │ │  ← lịch khác nhau theo thứ
│ │ 45 mg                              │ │
│ └───────────────────────────────────┘ │
│                                       │
│ Chất khác                             │
│ ┌───────────────────────────────────┐ │
│ │ Creatine                5 g/ngày  ⌄│ │
│ │ ───────────────────────────────── │ │
│ │ EPA và DHA            600 mg/ngày ⌄│ │
│ └───────────────────────────────────┘ │
└───────────────────────────────────────┘
```

- **Chạm một chất** mở hoặc gập danh sách sản phẩm. Lúc vào màn: chất vượt mở sẵn, chất khác gập, để nhìn lướt được cả danh sách.
- **Sản phẩm** nhiều nhất đứng trước. Uống nhiều lần một ngày thì cộng thành một dòng.
- **"Ngày nhiều nhất"** hiện khi tổng không giống nhau ở mọi ngày. Sản phẩm bên trong là của đúng ngày đó.
- **Thứ tự trong nhóm:** như danh sách chất ở Hôm nay; Chất khác xếp theo tên.
- Chất ghi theo tên trên nhãn không có "Xem chi tiết chất".

### Phần tính vào giới hạn khác với lượng của chất

Folate, vitamin A, vitamin E tổng hợp, canxi hay sắt chưa rõ dạng. Dòng phụ ghi phần được tính, như màn cũ:

```
│ │ Folate             1.020 µg DFE/ngày ⌃│ │
│ │ 600 µg axit folic tính vào giới hạn · │ │
│ │ Giới hạn an toàn 1.000 µg             │ │
│ │    B-complex         680 µg DFE/ngày  │ │
│ │    400 µg axit folic                  │ │
│ │    Viên tổng hợp     340 µg DFE/ngày  │ │
│ │    200 µg axit folic                  │ │
```

### Chưa rõ lượng

```
│ │ Canxi         Ít nhất 250 mg/ngày ⌃│ │
│ │    Canxi              250 mg/ngày  │ │
│ │    Viên khoáng       Chưa rõ lượng │ │
```

- Mọi sản phẩm đều chưa rõ lượng thì số của chất là "Chưa rõ lượng".

### Tổng các chất của một người nhà

Cùng bố cục, khác ba chỗ:

- Tiêu đề "Tổng các chất của Mẹ"; giới hạn theo tuổi và giới của Mẹ.
- Không có "Xem chi tiết chất", vì màn đó là số liệu của chủ máy.
- Người nhà không so giới hạn: không có nhóm Vượt, không có dòng giới hạn, ghi chú đầu màn thêm câu "Lịch này không so với giới hạn an toàn."

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hai thời gian biểu | Không có chất nào: ẩn dòng | Như hiện nay | Như hiện nay | Không đổi |
| Tổng các chất | Lịch vừa bị xóa hay tắt: "Chưa có lịch uống nào đang chạy." Có lịch nhưng sản phẩm chưa có thành phần: "Các sản phẩm trong lịch chưa có thành phần." | `DelayedProgress` | "Chưa đọc được lịch uống." và "Thử lại" | Nhóm "Vượt giới hạn an toàn" đứng đầu, mở sẵn, có ⚠ và chữ "Vượt" |

- Người nhà vừa bị xóa: màn tự đóng.
- Qua 0 giờ: tính lại; chất đang mở vẫn mở.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng mở màn | Tổng các chất theo lịch · dòng phụ: {n} chất |
| Tiêu đề màn | Tổng các chất theo lịch · Tổng các chất của {tên} |
| Ghi chú đầu màn | Theo lịch trong 7 ngày tới, không phải lượng đã uống. Chưa tính thức ăn. |
| Ghi chú, người nhà không so giới hạn | Lịch này không so với giới hạn an toàn. |
| Tiêu đề nhóm | Vượt giới hạn an toàn · Vitamin · Khoáng chất · Chất khác |
| Tổng của chất | {lượng} {đơn vị}/ngày · Ít nhất {lượng} {đơn vị}/ngày · Chưa rõ lượng |
| Dòng phụ | Ngày nhiều nhất · Giới hạn an toàn {ul} {đơn vị}{ · phạm vi} |
| Dòng phụ, vượt | Vượt giới hạn an toàn {ul} {đơn vị} (vượt {p}%){ · phạm vi} (chuỗi có sẵn) |
| Dòng phụ, phần tính khác lượng | {lượng} {đơn vị} tính vào giới hạn |
| Phạm vi | chỉ tính bổ sung · chỉ tính retinol · chỉ tính axit folic · chỉ tính bổ sung và thực phẩm tăng cường (chuỗi có sẵn) |
| Dòng sản phẩm | {tên sản phẩm}   {lượng} {đơn vị}/ngày · Chưa rõ lượng |
| Khi vượt | Hỏi bác sĩ hoặc dược sĩ nếu cần. (chuỗi có sẵn) |
| Mở Chi tiết chất | Xem chi tiết chất |
| EPA, DHA | EPA và DHA |
| Trống | Chưa có lịch uống nào đang chạy. · Các sản phẩm trong lịch chưa có thành phần. |
| Lỗi | Chưa đọc được lịch uống. · Thử lại (chuỗi có sẵn) |

## Thành phần

- `GroupCard`, `SectionHeader`, `SectionNote`, `ListSubRow` có sẵn. `ExpandRow` của `design_system` thêm hai chỗ tùy chọn: số ở đuôi và dòng phụ; chỗ đang dùng không đổi.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ liệt kê và cộng, không nói thiếu hay đủ, không khuyên thêm bớt.
- [x] Ẩn số calo được tôn trọng: không có calo trong màn.
- [x] Tối đa 3 lần chạm cho thao tác chính: từ thời gian biểu, một chạm là thấy tổng, hai chạm là thấy sản phẩm.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: chữ lớn thì số xuống dưới tên. Trình đọc màn hình đọc tên, tổng, giới hạn và trạng thái gập mở trong một lần chạm.
- [x] Không chỉ dùng màu: vượt có ⚠ và chữ "Vượt".
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
