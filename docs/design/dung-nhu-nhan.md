# Thiết kế UX: Thông tin sản phẩm đúng như nhãn

Trạng thái: Đã duyệt (chủ dự án duyệt 01/01/2027)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/dung-nhu-nhan.md](../specs/dung-nhu-nhan.md)

## Luồng người dùng

```mermaid
flowchart LR
  D[Chi tiết sản phẩm] --> N[Theo nhãn]
  D --> U[Bạn uống: lịch và lượng mỗi ngày]
  D -- 'Sửa sản phẩm' --> S[Một màn sửa, một nút Lưu]
  S -- chạm một chất --> E[Sửa dòng thành phần có sẵn]
```

## Danh sách màn hình

| Màn | Đổi gì |
|---|---|
| Chi tiết sản phẩm | Khối "Theo nhãn" thay nhóm thành phần hiện nay; nhóm Lịch thành thẻ "Bạn uống", thêm lượng mỗi ngày; Quản lý còn một dòng "Sửa sản phẩm" |
| Sửa sản phẩm | Gộp hai màn sửa |

## Wireframe

### Chi tiết sản phẩm

Dưới tên không còn dòng "Mỗi lần uống": số viên đã có trong thẻ "Bạn uống".

Thứ tự: tên, thẻ nhắc (nếu có), **Bạn uống**, Kho, **Theo nhãn**, Quản lý.

```
│ Bạn uống                              │
│ ┌───────────────────────────────────┐ │
│ │ [◷] Mỗi ngày 2 viên lúc 08:00   › │ │
│ │ [◷] Mỗi ngày 2 viên lúc 20:00   › │ │
│ │     Mỗi ngày theo lịch     4 viên │ │
│ │     Canxi                  800 mg │ │
│ │     Vitamin D               10 µg │ │
│ │ [+] Thêm lịch                   › │ │
│ │ [॥] Tạm dừng sản phẩm này       › │ │
│ └───────────────────────────────────┘ │
│ Theo nhãn                             │
│ ┌───────────────────────────────────┐ │
│ │ Khẩu phần             1 viên nang │ │
│ │ Canxi                      200 mg │ │
│ │ Vitamin D                  100 IU │ │  ← đúng số in trên nhãn
│ │   App tính: 2,5 µg                │ │  ← chỉ khi khác
│ │ Nhãn còn ghi                    ⌄ │ │  ← chỉ khi có hàng chưa nêu ở trên
│ │ Cách dùng trên nhãn             ⌄ │ │
│ │ Thành phần khác (theo nhãn)     ⌄ │ │
│ └───────────────────────────────────┘ │
```

- Chủ dự án chỉnh 01/01/2027 sau khi thử: gộp thẻ Lịch và thẻ "Bạn uống" làm một; bỏ "Bảng đầy đủ trên nhãn" vì lặp lại các chất ở trên, thay bằng "Nhãn còn ghi" chỉ có các hàng chưa nêu.
- Khẩu phần in trên nhãn nói nhiều hơn số đơn vị ("8.5 Gram(s) [1 scoop]") thì ghi ở dòng phụ của "Khẩu phần".
- Trên 3 chất: "Bạn uống" và "Theo nhãn" đều hiện 3 chất đầu (chủ dự án yêu cầu 02/01/2027, để đỡ chiếm màn), rồi dòng "Xem thêm {n} chất" mở tại chỗ.
- Lịch không đều các ngày: dòng đầu là "Ngày uống nhiều nhất".

### Sửa sản phẩm

```
│ ✕  Sửa sản phẩm                   Lưu │
│ [Tên sản phẩm                       ] │
│ [Mã vạch                            ] │
│ Theo nhãn                             │
│ [Đơn vị đếm            viên nang   ▾] │
│ Nhãn ghi lượng cho 1 viên nang   Sửa  │
│ ┌ Canxi 200 mg                    › ┐ │
│ │ Vitamin D 100 IU                › │ │
│ └ ＋ Thêm dòng                      ┘ │
```

- Màn này chỉ để đính chính thông tin nhập sai so với sản phẩm thật, nên không có ô "Mỗi lần uống" (chủ dự án chốt 01/01/2027 sau khi thử). Số viên mỗi lần đặt ở lịch, hay ở ô lượng khi ghi lần uống.

- Chạm một chất thì mở màn sửa dòng có sẵn, xóa dòng cũng ở đó. Không có ô tích xác nhận: dòng người dùng tự sửa coi như đã xác nhận.
- Dòng cần kiểm vẫn có câu nhắc dưới dòng.
- Thoát khi chưa lưu thì hỏi "Bỏ thay đổi?" như hiện nay.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Theo nhãn | Chưa có thành phần: "Chưa có thành phần" | "Nhãn còn ghi" hiện sau khi đọc xong thư viện | Không đọc được thư viện: không có "Nhãn còn ghi" | Không có |
| Bạn uống | Không có lịch: chỉ có dòng "Đặt lịch" | Như nhóm Lịch trước đây | Như nhóm Lịch trước đây | Cảnh báo vượt giới hạn giữ ở chỗ hiện nay |
| Sửa sản phẩm | Chưa có thành phần: chỉ có "Thêm dòng" | Nút Lưu quay | Hộp thoại lưu lỗi có sẵn, chữ đã nhập còn nguyên | Câu nhắc ở dòng cần kiểm |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề khối | Theo nhãn · Bạn uống |
| Dòng khẩu phần | Khẩu phần · {n} {đơn vị} |
| Dòng phụ của chất | App tính: {lượng} · hợp chất: App tính: {lượng} {chất} |
| Các hàng khác của nhãn | Nhãn còn ghi |
| Dòng đầu "Bạn uống" | Mỗi ngày theo lịch · Ngày uống nhiều nhất |
| Mở hết chất | Xem thêm {n} chất |
| Quản lý | Sửa sản phẩm |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu: "Bạn uống" chỉ ghi lượng, không nói đủ hay thiếu.
- [x] Ẩn số calo được tôn trọng: "Nhãn còn ghi" bỏ dòng năng lượng khi người dùng đã ẩn calo.
- [x] Tối đa 3 lần chạm cho thao tác chính.
- [x] Cỡ chữ 200%: lượng xuống dưới tên chất.
- [x] Không quảng cáo.
