# Thiết kế UX: Tính theo số viên người dùng thực uống

Trạng thái: Đã duyệt (chủ dự án duyệt 01/01/2027, gồm nhãn "Kiểm lại")  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/so-vien-thuc-uong.md](../specs/so-vien-thuc-uong.md)

## Luồng người dùng

```mermaid
flowchart LR
  Q[Quét nhãn, mã vạch hay nhập tay] --> I[Sản phẩm mới]
  I -- nhập 'Mỗi lần uống' --> D[Chi tiết sản phẩm]
  D -- 'Thêm lịch' --> S[Thêm giờ: điền sẵn số viên của mình]
  G[Ghi bổ sung] -- 'Ghi' --> H[Ghi đúng số viên của mình]
  D -- thẻ nhắc 'Nhãn ghi khác' --> F[Sửa theo nhãn, hay giữ nguyên]
```

## Danh sách màn hình

| Màn | Đổi gì |
|---|---|
| Sản phẩm mới, Sửa sản phẩm | Ô "Số đơn vị mỗi khẩu phần" thành dòng "Nhãn ghi lượng cho …"; Sản phẩm mới có ô "Mỗi lần uống" kèm dòng kết quả (Sửa sản phẩm không còn ô này, xem [dung-nhu-nhan](dung-nhu-nhan.md)) |
| Chi tiết sản phẩm | Dòng dưới tên, tên mục thành phần, thẻ nhắc khi số đang lưu khác nhãn |
| Tab Bổ sung | Nhãn "Kiểm lại" ở sản phẩm có thẻ nhắc |
| Ghi bổ sung | Dòng phụ ghi số viên mỗi lần; ô lượng điền sẵn và dòng kết quả |
| Thêm giờ, Sửa lịch (chủ máy và người nhà) | Ô lượng điền sẵn và dòng kết quả |

Không có màn mới.

## Wireframe

### Sản phẩm mới, khi app biết số trên nhãn

```
┌───────────────────────────────────────┐
│ ✕  Sản phẩm mới                   Lưu │
├───────────────────────────────────────┤
│ [Tên sản phẩm                       ] │
│ [Mã vạch                            ] │
│ [Đơn vị đếm            viên nang   ▾] │
│                                       │
│ Nhãn ghi lượng cho 1 viên nang   Sửa  │  ← app điền từ thư viện hay ảnh nhãn
│ ┌ Mỗi lần uống ─────────────────────┐ │
│ │ 2                       viên nang │ │  ← ô duy nhất người dùng cần nghĩ tới
│ └───────────────────────────────────┘ │
│ 2 viên nang = 400 mg canxi,           │  ← đổi ngay theo số đang gõ
│ 5 µg vitamin D                        │
│                                       │
│ Hộp đang mở                           │
│ [Còn lại        ] [Hạn dùng         ] │
└───────────────────────────────────────┘
```

- **"Mỗi lần uống"** điền sẵn bằng số trên nhãn. Nhận nửa viên. Để trống hay không sửa thì app dùng số trên nhãn.
- **Dòng kết quả** nêu tối đa 3 chất theo thứ tự ở Hôm nay, rồi "và {n} chất khác". Chất chưa rõ lượng không có trong dòng. Không có chất nào thì ẩn. Đơn vị theo lựa chọn của người dùng (µg hay IU).
- Uống sáng 2, tối 2 thì nhập 2: số lần mỗi ngày do lịch quyết định.

### Chạm "Sửa" ở dòng số trên nhãn

Dòng đổi thành ô nhập ngay tại chỗ, không mở hộp thoại:

```
│ ┌ Lượng trên nhãn tính cho mấy viên? ┐ │
│ │ 1                       viên nang  │ │
│ └────────────────────────────────────┘ │
│ Xem dòng "Serving Size" trên nhãn.     │
│ Không phải số viên bạn uống.           │
```

- Mở sẵn dạng ô nhập, để trống và bắt buộc, khi app chưa biết số này: nhập tay, ảnh không có dòng Serving Size, nhãn ghi theo thìa. Đơn vị không phải viên thì câu hỏi là "Lượng trên nhãn tính cho bao nhiêu {đơn vị}?".
- Sửa số này thì "Mỗi lần uống" giữ nguyên nếu đã gõ, còn chưa gõ thì đổi theo. Dòng kết quả tính lại.
- Sản phẩm đang dùng: dưới ô có thêm câu "Lịch và các lần đã uống giữ nguyên số viên nang. Lần uống tới tính lượng chất theo số mới."
- Đổi đơn vị đếm từ viên sang g hay ml, hoặc ngược lại: cả hai ô về trống.

### Chi tiết sản phẩm, có thẻ nhắc

```
┌───────────────────────────────────────┐
│ ‹  Chi tiết sản phẩm                  │
├───────────────────────────────────────┤
│ Calcium Citrate with Vitamin D        │
│ ┌───────────────────────────────────┐ │
│ │ ⚠ Số viên đang lưu khác nhãn      │ │
│ │ Thư viện nhãn: 200 mg canxi cho   │ │
│ │ 1 viên nang. Đang lưu: cho 4 viên │ │
│ │ nang, nên app tính thấp hơn nhãn. │ │
│ │ Xem lại nhãn trên hộp.            │ │
│ │ (Sửa thành 1)  (Giữ 4)            │ │
│ └───────────────────────────────────┘ │
│ Lịch …                                │
│ ▤ Thành phần trong 4 viên nang (2)  ⌄ │  ← thay "Thành phần mỗi khẩu phần (2)"
```

- Thẻ chỉ hiện khi trùng mã vạch, đơn vị đếm và lượng của mọi chất, chỉ khác số viên. Viên nén, viên nang, viên nang mềm là cùng đơn vị. Một mã có nhiều phiên bản nhãn mà không thống nhất, hoặc có bản trùng số đang lưu, thì không nhắc.
- **Sửa thành 1:** thẻ đóng, báo "Đã sửa theo nhãn" kèm Hoàn tác. Lịch giữ nguyên số viên. Hôm nay, tổng theo lịch và cảnh báo tự tính lại; lần đã ghi không đổi.
- **Giữ 4:** thẻ đóng, không nhắc lại cho sản phẩm này. Sau đó sửa thành phần hay số trên nhãn thì app so lại từ đầu.
- Sản phẩm đã lưu trữ: không có thẻ.

### Tab Bổ sung

```
│ Calcium Citrate with Vitamin D [Kiểm lại] │
│ Còn 120 viên nang · đến 31/01             │
```

- Nhãn "Kiểm lại" màu chú ý, chỉ khi Chi tiết sản phẩm đang có thẻ nhắc. Không có nhãn này thì người không mở Chi tiết sẽ không biết.

### Ghi bổ sung

```
│ Calcium Citrate with Vitamin D  ┌──────┐ │
│ Mỗi lần 2 viên nang · Còn 120   │ + Ghi│ │  ← thấy trước số viên sẽ ghi
│                                 └──────┘ │
```

- Nút "Ghi" ghi đúng "Mỗi lần uống". Trình đọc màn hình đọc "Ghi 2 viên nang {tên}", thay "Ghi 1 khẩu phần {tên}".

### Ô lượng khi ghi lần uống, thêm giờ, sửa lịch

```
│ ┌ Lượng uống ───────────────────────┐ │
│ │ 2                       viên nang │ │
│ └───────────────────────────────────┘ │
│ = 400 mg canxi, 5 µg vitamin D        │  ← thay "2 khẩu phần · mỗi khẩu phần 1 viên nang"
```

- Lịch mới và lần uống mới điền sẵn "Mỗi lần uống". Lịch và lần uống đã có giữ số của nó.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Sản phẩm mới, Sửa sản phẩm | Chưa biết số trên nhãn: ô mở sẵn, để trống. Chưa có thành phần: không có dòng kết quả | Như hiện nay | Dưới ô sai: "Nhập số lớn hơn 0." | Không có |
| Chi tiết sản phẩm | Không có mã vạch hay không có trong thư viện: không có thẻ | Chưa so xong thì chưa hiện thẻ, không có vòng xoay | Không đọc được thư viện: không có thẻ. Sửa không ghi được: hộp thoại lưu lỗi có sẵn, thẻ còn nguyên | Thẻ "Số viên đang lưu khác nhãn" |
| Tab Bổ sung | Như hiện nay | Nhãn hiện sau khi so xong | Không có nhãn | Nhãn "Kiểm lại" |
| Ghi bổ sung, lịch | Ô lượng trống hay sai: ẩn dòng kết quả | Như hiện nay | Như hiện nay | Như hiện nay |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng số trên nhãn | Nhãn ghi lượng cho {n} {đơn vị} · nút: Sửa |
| Ô số trên nhãn | Lượng trên nhãn tính cho mấy viên? · Lượng trên nhãn tính cho bao nhiêu {đơn vị}? |
| Dưới ô số trên nhãn | Xem dòng "Serving Size" trên nhãn. Không phải số viên bạn uống. · với g, ml: Không phải lượng bạn uống. |
| Dưới ô, sản phẩm đang dùng | Lịch và các lần đã uống giữ nguyên số {đơn vị}. Lần uống tới tính lượng chất theo số mới. |
| Ô số của người dùng | Mỗi lần uống |
| Dòng kết quả | {n} {đơn vị} = {lượng} {chất}, {lượng} {chất} và {k} chất khác |
| Dòng kết quả, ô lượng | = {lượng} {chất}, {lượng} {chất} và {k} chất khác |
| Lỗi | Nhập số lớn hơn 0. |
| Chi tiết, dưới tên | Đã bỏ: số viên ở thẻ "Bạn uống" ([dung-nhu-nhan](dung-nhu-nhan.md)) |
| Chi tiết, mục thành phần | Thay bằng khối "Theo nhãn" ([dung-nhu-nhan](dung-nhu-nhan.md)) |
| Thẻ nhắc, tiêu đề | Số viên đang lưu khác nhãn |
| Thẻ nhắc, nội dung | Thư viện nhãn: {lượng} {chất} cho {a} {đơn vị}. Đang lưu: cho {b} {đơn vị}, nên app tính thấp hơn nhãn. Xem lại nhãn trên hộp. · hoặc: cao hơn nhãn |
| Thẻ nhắc, nút | Sửa thành {a} · Giữ {b} |
| Sau khi sửa | Đã sửa theo nhãn · Hoàn tác (chuỗi có sẵn) |
| Nhãn ở tab Bổ sung | Kiểm lại |
| Ghi bổ sung, dòng phụ | Mỗi lần {n} {đơn vị} · {dòng kho có sẵn} |
| Trình đọc màn hình, nút Ghi | Ghi {n} {đơn vị} {tên} |

- "Khẩu phần" không còn ở các chỗ trên. Màn sửa từng thành phần vẫn ghi "Lượng mỗi khẩu phần", vì đang chép đúng dòng trên nhãn.

## Thành phần

- Dùng lại `ListRow`, `ObjectHeader`, `NoticeCard`, `StatusTag`, `ExpandRow`, `FormDialog`, `amountDecoration`. Không thêm widget vào `design_system`.
- Dòng kết quả là một hàm dùng chung ở `ui/common`, tính bằng đúng hàm tính lượng khi ghi lần uống, nên hai số luôn khớp.

## Khác với đặc tả

- **Nhãn "Kiểm lại" ở tab Bổ sung** là phần thêm, để người dùng biết mà mở Chi tiết.
- **Thứ tự hai số:** số trên nhãn đứng trên, số của người dùng ngay dưới, rồi tới kết quả. Giữ một thứ tự cho mọi trường hợp để ô không nhảy chỗ.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không gợi ý uống mấy viên, chỉ quy ra lượng.
- [x] Ẩn số calo được tôn trọng: dòng kết quả không có calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: ghi nhanh không thêm bước nào; sửa theo nhãn một chạm.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: chữ lớn thì nút "Sửa" và nút "Ghi" xuống dưới chữ.
- [x] Không chỉ dùng màu: thẻ và nhãn nhắc có chữ.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
