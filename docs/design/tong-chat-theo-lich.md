# Thiết kế UX: Tổng các chất theo lịch uống

Trạng thái: Đã duyệt (chủ dự án duyệt 30/12/2026, cách mỗi chất một dòng; 01/01/2027 yêu cầu gộp chất vượt vào nhóm "Các chất")  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/tong-chat-theo-lich.md](../specs/tong-chat-theo-lich.md)

## Luồng người dùng

```mermaid
flowchart LR
  TT[Thời gian biểu uống] -- 'Tổng các chất theo lịch' --> T[Tổng các chất theo lịch]
  M[Thời gian biểu của Mẹ] -- 'Tổng các chất theo lịch' --> TM[Tổng các chất của Mẹ]
  T -- chạm một chất --> X[Mở ra: từng sản phẩm]
  TM -- chạm một chất --> X
  X -- chạm sản phẩm --> P[Chi tiết sản phẩm]
  X -- 'Xem chi tiết', chỉ chủ máy --> D[Chi tiết chất]
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thời gian biểu uống (đổi) | Dòng "Tổng các chất theo lịch" thay dòng "Chất có trong nhiều sản phẩm" | Tab Bổ sung | Tổng các chất theo lịch |
| Thời gian biểu của một người nhà (đổi) | Thêm dòng "Tổng các chất theo lịch" | Kho dùng chung | Tổng các chất của {tên} |
| Tổng các chất theo lịch (mới, dùng chung cho chủ máy và người nhà) | Mỗi chất một dòng: tên, tổng mỗi ngày; mở ra thấy giới hạn và từng sản phẩm | Hai màn trên | Chi tiết sản phẩm, Chi tiết chất |
| Chất có trong nhiều sản phẩm (bỏ) | Màn mới đã gồm đủ | — | — |

## Wireframe

### Dòng mở màn

```
Thời gian biểu uống (chủ máy)              Thời gian biểu của Mẹ
│ ＋ Thêm giờ                        › │   │ ● Mẹ · Nữ 66                       │
│ ⏸ Tạm dừng                         › │   │   2 giờ · 2 sản phẩm               │
│ ✓ Xem lại lịch uống                › │   │ ⚠ Lịch vượt giới hạn: Vitamin D  › │
│ ▤ Tổng các chất theo lịch (18)     › │   │ 08:00 …                          › │
                                           │ 20:30 …                          › │
                                           │ ＋ Thêm giờ cho Mẹ               › │
                                           │ ▤ Tổng các chất theo lịch (9)    › │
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
│ Các chất (17)                         │  ← SectionHeader
│ ┌───────────────────────────────────┐ │
│ │ Vitamin D  [Vượt]   4400 IU/ngày  ⌄│ │  ← chất vượt đứng đầu; số đỏ, nhãn "Vượt" như Hôm nay; vẫn gập
│ │ ───────────────────────────────── │ │
│ │ Kẽm  [Vượt]            45 mg/ngày ⌃│ │  ← đang mở: dòng tên có nền chọn
│ │ Giới hạn 40 mg/ngày · vượt 5 mg    │ │  ← cùng câu với mọi cảnh báo vượt, chỉ hiện khi mở
│ │ (13%)                              │ │
│ │    Viên kẽm                 25 mg  │ │  ← ListSubRow, chạm mở sản phẩm
│ │    Viên tổng hợp            15 mg  │ │
│ │    B-complex                 5 mg  │ │
│ │    Hỏi bác sĩ hoặc dược sĩ nếu cần.│ │
│ │    (Xem chi tiết)                  │ │  ← nút nhỏ, như nhóm chất ở Hôm nay
│ │ ───────────────────────────────── │ │
│ │ Magie                 200 mg/ngày ⌃│ │
│ │ Giới hạn 350 mg/ngày · chỉ tính từ │ │
│ │ thuốc, thực phẩm bổ sung           │ │
│ │    Magie                   200 mg  │ │
│ │    (Xem chi tiết)                  │ │
│ │ ───────────────────────────────── │ │
│ │ Vitamin B12           525 µg/ngày ⌄│ │  ← đang gập: một dòng, chỉ tên và tổng
│ │ ───────────────────────────────── │ │
│ │ Sắt                    10 mg/ngày ⌄│ │
│ │ ───────────────────────────────── │ │
│ │ EPA + DHA             600 mg/ngày ⌄│ │
│ └───────────────────────────────────┘ │
│                                       │
│ Không có mức khuyến nghị (1)          │
│ ┌───────────────────────────────────┐ │
│ │ Creatine                5 g/ngày  ⌄│ │
│ └───────────────────────────────────┘ │
└───────────────────────────────────────┘
```

- **Chạm một chất** mở hoặc gập danh sách sản phẩm. Lúc vào màn mọi chất đều gập, kể cả chất vượt (chủ dự án yêu cầu 01/01/2027), để nhìn lướt được cả danh sách.
- **Sản phẩm** nhiều nhất đứng trước. Uống nhiều lần một ngày thì cộng thành một dòng.
- **Mỗi chất một dòng khi gập** (chủ dự án duyệt 30/12/2026, để danh sách ngắn). Dòng phụ (ngày nhiều nhất, phần tính vào giới hạn, giới hạn, phạm vi) chỉ hiện khi mở. Chất vượt khi gập có số đỏ và nhãn "Vượt"; mức vượt, sản phẩm và câu hỏi bác sĩ hiện khi mở.
- **"Ngày nhiều nhất"** hiện trong chất mà tổng không giống nhau ở mọi ngày. Sản phẩm bên trong là của đúng ngày đó. Có chất như vậy thì ghi chú đầu màn thêm câu "Ngày nào lịch khác nhau thì lấy ngày nhiều nhất.".
- **Hai nhóm, tên và thứ tự theo Hôm nay:** "Các chất" gồm chất vượt đứng đầu rồi các chất theo đúng thứ tự ở Hôm nay (magie, canxi, vitamin D, các vitamin, vitamin C, kẽm, omega-3, rồi chất còn lại; đạm, chất xơ, natri ở cuối); "Không có mức khuyến nghị" gồm creatine, inositol, bo…, xếp theo tên.
- Chất ghi theo tên trên nhãn (kể cả EPA + DHA) không có "Xem chi tiết", vì không có màn Chi tiết chất.
- **Cách ghi số** giống nhau ở mọi dòng, không dấu ngăn hàng nghìn ("1000 mg", "1400 IU"): "1.000 mg" cạnh "1400 IU" dễ đọc nhầm thành 1 mg.

### Phần tính vào giới hạn khác với lượng của chất

Folate, vitamin A, vitamin E tổng hợp, canxi hay sắt chưa rõ dạng. Dòng phụ ghi phần được tính, như màn cũ:

```
│ │ Folate              1020 µg DFE/ngày ⌃│ │
│ │ 600 µg axit folic tính vào giới hạn · │ │
│ │ Giới hạn 1000 µg/ngày                 │ │
│ │    B-complex              680 µg DFE  │ │
│ │    400 µg axit folic                  │ │
│ │    Viên tổng hợp          340 µg DFE  │ │
│ │    200 µg axit folic                  │ │
```

### Chưa rõ lượng

```
│ │ Canxi         Ít nhất 250 mg/ngày ⌃│ │
│ │    Canxi                   250 mg  │ │
│ │    Viên khoáng       Chưa rõ lượng │ │
```

- Mọi sản phẩm đều chưa rõ lượng thì số của chất là "Chưa rõ lượng".

### Tổng các chất của một người nhà

Cùng bố cục, khác ba chỗ:

- Tiêu đề "Tổng các chất của Mẹ"; giới hạn theo tuổi và giới của Mẹ.
- Không có "Xem chi tiết", vì màn đó là số liệu của chủ máy.
- Người nhà không so giới hạn: không có nhãn "Vượt", không có dòng giới hạn, ghi chú đầu màn thêm câu "Lịch này không so với giới hạn an toàn."

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hai thời gian biểu | Không có chất nào: ẩn dòng | Như hiện nay | Như hiện nay | Không đổi |
| Tổng các chất | Lịch vừa bị xóa hay tắt: "Chưa có giờ uống nào." Có lịch nhưng sản phẩm chưa có thành phần: "Các sản phẩm trong lịch chưa có thành phần." | `DelayedProgress` | "Chưa đọc được lịch uống." và "Thử lại" | Chất vượt đứng đầu nhóm "Các chất", số đỏ kèm nhãn "Vượt"; mở ra thấy mức vượt |

- Người nhà vừa bị xóa: màn tự đóng.
- Qua 0 giờ: tính lại; chất đang mở vẫn mở.

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng mở màn | Tổng các chất theo lịch ({n}) |
| Tiêu đề màn | Tổng các chất theo lịch · Tổng các chất của {tên} |
| Ghi chú đầu màn | Theo lịch trong 7 ngày tới, không phải lượng đã uống. Chưa tính thức ăn. |
| Ghi chú, khi có chất khác nhau giữa các ngày | Ngày nào lịch khác nhau thì lấy ngày nhiều nhất. |
| Ghi chú, người nhà không so giới hạn | Lịch này không so với giới hạn an toàn. |
| Tiêu đề nhóm | Các chất ({n}), gồm cả chất vượt · Không có mức khuyến nghị ({n}) (chuỗi có sẵn) |
| Tổng của chất | {lượng} {đơn vị}/ngày · Ít nhất {lượng} {đơn vị}/ngày · Chưa rõ lượng |
| Dòng phụ | Ngày nhiều nhất · Giới hạn {ul} {đơn vị}/ngày{ · phạm vi} |
| Dòng phụ, vượt | Giới hạn {ul} {đơn vị}/ngày · vượt {mức} {đơn vị} ({p}%){ · phạm vi} (chuỗi có sẵn của ul-card-unify) |
| Dòng phụ, phần tính khác lượng | {lượng} {đơn vị} tính vào giới hạn |
| Phạm vi | chỉ tính từ thuốc, thực phẩm bổ sung · chỉ tính bổ sung và thực phẩm tăng cường (chuỗi có sẵn, như mọi cảnh báo) |
| Dòng sản phẩm | {tên sản phẩm}   {lượng} {đơn vị} · Chưa rõ lượng |
| Khi vượt | Hỏi bác sĩ hoặc dược sĩ nếu cần. (chuỗi có sẵn) |
| Mở Chi tiết chất | Xem chi tiết (chuỗi có sẵn) |
| EPA, DHA | EPA + DHA (chuỗi có sẵn) |
| Trống | Chưa có giờ uống nào. (chuỗi có sẵn) · Các sản phẩm trong lịch chưa có thành phần. |
| Lỗi | Chưa đọc được lịch uống. · Thử lại (chuỗi có sẵn) |

## Thành phần

- `GroupCard`, `SectionHeader`, `SectionNote`, `ListSubRow` (thụt `nestedIndent`), `StatusTag`, `RowActions` có sẵn. `ExpandRow` của `design_system` thêm hai chỗ tùy chọn: số ở đuôi, nhãn cạnh tên; chỗ đang dùng không đổi.
- Dòng giới hạn khi vượt dùng chung phần dựng của `ul_flag_views.dart`, không viết câu riêng.
- Đơn vị và số theo `NutrientUnits` (người dùng chọn IU cho vitamin D thì màn này cũng IU).

## Đồng bộ với các màn đang có

| Phần | Theo màn nào |
|---|---|
| Chất vượt: số đỏ, nhãn "Vượt", câu "Giới hạn … · vượt …" | Hôm nay, bảng chuông, bảng cảnh báo lịch ([ul-card-unify](ul-card-unify.md)) |
| Chạm để mở từng nguồn, nền chọn khi mở, nút "Xem chi tiết" | Danh sách vi chất ở Hôm nay |
| Tên nhóm, thứ tự chất, "EPA + DHA", "Không có mức khuyến nghị" | Danh sách vi chất ở Hôm nay |
| Số đếm trong ngoặc ở tên dòng, tên nhóm | "Thành phần mỗi khẩu phần (2)", "Đã lưu trữ (3)" |
| Dòng phần tính vào giới hạn, chạm sản phẩm để mở | Màn "Chất có trong nhiều sản phẩm" (bị thay) |
| Khác có chủ ý: không có thanh tiến độ và % | Tổng theo lịch không so mức khuyến nghị (đặc tả) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: chỉ liệt kê và cộng, không nói thiếu hay đủ, không khuyên thêm bớt.
- [x] Ẩn số calo được tôn trọng: không có calo trong màn.
- [x] Tối đa 3 lần chạm cho thao tác chính: từ thời gian biểu, một chạm là thấy tổng, hai chạm là thấy sản phẩm.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: chữ lớn thì số xuống dưới tên. Trình đọc màn hình đọc tên, tổng, giới hạn và trạng thái gập mở trong một lần chạm.
- [x] Không chỉ dùng màu: vượt có nhãn "Vượt" và câu ghi mức vượt.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
