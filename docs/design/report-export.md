# Thiết kế UX: Xuất báo cáo CSV theo khoảng ngày

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/report-export.md](../specs/report-export.md)

## Luồng người dùng

```mermaid
flowchart LR
  P[Tôi → Quyền riêng tư] -- 'Xuất báo cáo' --> R[Xuất báo cáo]
  R -- chọn khoảng ngày --> R
  R -- 'Xuất' --> W[Hộp thoại: tệp không mã hóa]
  W -- 'Xuất' --> F[Bộ chọn tệp của hệ thống]
  F -- lưu xong --> OK[Thanh báo 'Đã lưu báo cáo.']
  F -- hủy --> R
  W -- 'Hủy' --> R
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Quyền riêng tư (đổi) | Thêm dòng "Xuất báo cáo" ngay trên "Xuất dữ liệu" | Tôi | Xuất báo cáo |
| Xuất báo cáo (mới) | Chọn khoảng ngày, xem tệp gồm những gì, xuất | Quyền riêng tư | Hộp thoại cảnh báo, bộ chọn tệp |
| Hộp thoại cảnh báo (dùng lại) | Nói rõ tệp không mã hóa | Xuất báo cáo | Bộ chọn tệp |

## Wireframe

### Quyền riêng tư: lối vào

```
│ │ Xuất báo cáo                      › │  ← mới
│ │ Tệp CSV theo khoảng ngày, mở bằng   │
│ │ bảng tính.                          │
│ │ Xuất dữ liệu                      › │  ← có sẵn
```

### Xuất báo cáo

```
┌───────────────────────────────────────┐
│ ‹  Xuất báo cáo                       │
├───────────────────────────────────────┤
│ Khoảng ngày                           │  ← SectionHeader
│ [ 7 ngày ] [ 14 ngày ] [ 30 ngày ]    │  ← PillChip, chọn một
│ [ Tự chọn ]                           │
│ 4/12/2026 – 10/12/2026 (7 ngày)       │  ← chữ phụ; "Tự chọn" mở chọn ngày
│                                       │
│ Tệp gồm                               │  ← SectionHeader
│ • Vi chất theo ngày, so với mức       │
│   khuyến nghị và giới hạn an toàn     │
│ • Trung bình các ngày có ghi          │
│ • Năng lượng, đạm, béo, carb          │  ← không có dòng này khi tắt "Hiện số calo":
│                                       │     thay bằng "Đạm, béo, carb"
│ • Lần uống bổ sung, món đã ghi        │
│ • Nước uống, buổi tập                 │
│ Không có tên bạn trong tệp.           │  ← SectionNote
│                                       │
│ Mở bằng Excel tiếng Việt mà số bị     │
│ lệch cột: dùng Dữ liệu → Từ văn bản,  │
│ chọn dấu phẩy ngăn cột.               │  ← SectionNote
│                                       │
│ [            Xuất CSV            ]    │
└───────────────────────────────────────┘
```

- **Khoảng ngày:** mặc định 7 ngày tới hôm nay. "Tự chọn" mở bộ chọn khoảng ngày (`date_picker.dart` của design system), không cho chọn quá 30 ngày và không quá hôm nay; chọn quá 30 ngày thì ngày cuối tự lùi và có chữ "Tối đa 30 ngày.".
- **Không có ngày nào được ghi trong khoảng:** vẫn xuất được; chữ phụ thêm "Không có ngày nào được ghi trong khoảng này."
- **Bấm "Xuất CSV":** hộp thoại cảnh báo (bên dưới) rồi bộ chọn tệp. Trong lúc tạo tệp, nút có `ButtonSpinner`; các chip vẫn bấm được nhưng chỉ có tác dụng cho lần xuất sau.

### Hộp thoại cảnh báo

```
┌───────────────────────────────────────┐
│ Xuất báo cáo?                         │
│ Tệp này không được mã hóa. Ai có tệp  │
│ đều đọc được.                         │  ← chuỗi có sẵn của "Xuất dữ liệu"
│                     [Hủy]   [Xuất]    │
└───────────────────────────────────────┘
```

- Luôn hiện, không có ô "không hỏi lại".

### Sau khi lưu

- Thanh báo "Đã lưu báo cáo." Không mở tệp, không chia sẻ.
- Hủy bộ chọn tệp: không báo gì.
- Lỗi ghi: thanh báo "Chưa lưu được báo cáo. Thử lại, hoặc chọn chỗ lưu khác."

### Tệp CSV (để kiểm, không phải màn)

```
Báo cáo WholeWell
Khoảng ngày,2026-12-04,2026-12-10
Ngày xuất,2026-12-11
Phiên bản dữ liệu,{pack version}
Nhóm tham chiếu,Nam 31–50 tuổi
Chế độ thận trọng,Không
Nguồn,"NASEM; Dietary Guidelines 2025–2030; Physical Activity Guidelines, bản 2"
Ghi chú,"Ô trống là app chưa có số liệu, không có nghĩa là bằng 0. Tổng và cột Vượt giới hạn chỉ tính phần đã có số liệu; trung bình chia cho số ngày có ghi."

Vi chất theo ngày
Ngày,Chất,Đơn vị,Tổng mọi nguồn,Từ thực phẩm,Từ bổ sung,Mức khuyến nghị,% mức khuyến nghị,Ước tính,Phần tính giới hạn,Giới hạn an toàn,Vượt giới hạn,Chất tính giới hạn,Đơn vị giới hạn
2026-12-04,Kẽm,mg,13.5,8.5,5,11,123,Không,13.5,40,Không,Kẽm,mg
2026-12-04,Biotin,µg,,,0,30,,Có,,,,,
2026-12-04,Iốt,µg,,,0,150,,Không,,1100,Chưa rõ,Iốt,µg
…

Trung bình các ngày có ghi
Chất,Đơn vị,Trung bình mỗi ngày,Số ngày có ghi,Số ngày vượt giới hạn,Số ngày có số liệu
…

Năng lượng và đa lượng theo ngày
Ngày,Năng lượng (kcal),Đạm (g),Béo (g),Carb (g),Chất xơ (g),Số món chưa rõ năng lượng,Số món chưa rõ đạm/béo/carb
…

Lần uống bổ sung
Ngày giờ,Sản phẩm,Số khẩu phần,Loại
2026-12-04 08:02,Viên tổng hợp,1,Theo lịch
…

Món đã ghi
Ngày giờ,Bữa,Món,Lượng,Đơn vị,Ước tính
…

Nước uống
Ngày,Tổng (ml)
…

Buổi tập
Ngày giờ,Hoạt động,Phút,Mức gắng sức,Tăng cơ
…
```

- Ngày theo dạng `YYYY-MM-DD` trong tệp (bảng tính tự nhận ngày); số dùng dấu chấm thập phân, dấu phẩy ngăn cột, UTF-8 có BOM.
- **Ô trống là chưa có số liệu, không phải 0** (sửa 25/12/2026). Cột "Vượt giới hạn" có ba giá trị: Có, Không, Chưa rõ (có giới hạn nhưng chưa có số để so). Quy tắc từng cột ở [đặc tả](../specs/report-export.md), mục "Ô trống và số 0".
- Phần vi chất không có dòng "Tổng nước"; nước đã uống ở phần "Nước uống".
- Chế độ thận trọng: cột "Mức khuyến nghị" đổi tên thành "Mức tham chiếu"; thêm dòng nhắc chung ở phần đầu tệp (dùng chuỗi nhắc của app).
- Tắt "Hiện số calo": không có cột "Năng lượng (kcal)" và "Số món chưa rõ năng lượng".
- Tên tệp: `wholewell-bao-cao-2026-12-04-2026-12-10.csv`.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Xuất báo cáo | Không có ngày được ghi: chữ phụ báo, vẫn cho xuất | Tạo tệp: `ButtonSpinner` trên nút | Thanh báo lỗi ghi; đọc nhật ký lỗi: "Chưa đọc được nhật ký. Thử lại." | Hộp thoại tệp không mã hóa trước mỗi lần xuất |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Lối vào | Xuất báo cáo · Tệp CSV theo khoảng ngày, mở bằng bảng tính. |
| Tiêu đề màn | Xuất báo cáo |
| Khoảng ngày | Khoảng ngày · 7 ngày · 14 ngày · 30 ngày · Tự chọn |
| Dòng khoảng | {d/m/yyyy} – {d/m/yyyy} ({n} ngày) |
| Quá 30 ngày | Tối đa 30 ngày. |
| Không có ghi | Không có ngày nào được ghi trong khoảng này. |
| Tệp gồm | Tệp gồm · Vi chất theo ngày, so với mức khuyến nghị và giới hạn an toàn · Trung bình các ngày có ghi · Năng lượng, đạm, béo, carb (tắt calo: Đạm, béo, carb) · Lần uống bổ sung, món đã ghi · Nước uống, buổi tập |
| Ghi chú | Không có tên bạn trong tệp. |
| Hướng dẫn Excel | Mở bằng Excel tiếng Việt mà số bị lệch cột: dùng Dữ liệu → Từ văn bản, chọn dấu phẩy ngăn cột. |
| Nút | Xuất CSV |
| Hộp thoại | Xuất báo cáo? · Tệp này không được mã hóa. Ai có tệp đều đọc được. (có sẵn) · Hủy · Xuất |
| Xong | Đã lưu báo cáo. |
| Lỗi | Chưa lưu được báo cáo. Thử lại, hoặc chọn chỗ lưu khác. |
| Tiêu đề trong tệp | Báo cáo WholeWell · Khoảng ngày · Ngày xuất · Phiên bản dữ liệu · Nhóm tham chiếu · Chế độ thận trọng · Nguồn · Ghi chú · và tên cột như khung trên |
| Ghi chú trong tệp | Ô trống là app chưa có số liệu, không có nghĩa là bằng 0. Tổng và cột Vượt giới hạn chỉ tính phần đã có số liệu; trung bình chia cho số ngày có ghi. |
| Cột Vượt giới hạn | Có · Không · Chưa rõ |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: tên cột bằng lời thường ("mức khuyến nghị", "giới hạn an toàn"); dòng nguồn ghi tên tổ chức như màn Nguồn số liệu; không nhận xét.
- [x] Ẩn số calo được tôn trọng: tắt "Hiện số calo" thì tệp không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: Tôi → Quyền riêng tư → Xuất báo cáo → Xuất CSV → Xuất (việc hiếm, không phải thao tác chính).
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: chip xuống dòng khi chật.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
