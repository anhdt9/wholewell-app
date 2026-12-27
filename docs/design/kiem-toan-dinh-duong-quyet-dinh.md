# Thiết kế UX: tám mục còn lại của kiểm toán dinh dưỡng

Trạng thái: Đã duyệt (chủ dự án, 27/12/2026)
Đặc tả: [docs/specs/kiem-toan-dinh-duong-quyet-dinh.md](../specs/kiem-toan-dinh-duong-quyet-dinh.md)

Không có màn mới. Phần lớn là thêm hoặc đổi một câu ở chỗ đang có. Chỉ hai chỗ đổi thao tác: hộp nhắc khi lưu nhãn mâu thuẫn, và một công tắc mới của hoạt động tự thêm.

## Luồng người dùng

```mermaid
flowchart LR
  A[Nhập theo nhãn] --> B[Lưu]
  B --> C{Các số khớp nhau?}
  C -- Có --> D[Lưu xong]
  C -- Không --> E[Hộp nhắc]
  E -- Kiểm tra lại --> F[Về màn nhập, ô sai có câu đỏ]
  E -- Vẫn lưu --> D
```

## Danh sách màn hình

| Màn | Đổi gì | Mục đặc tả |
|---|---|---|
| Hôm nay, bảng Cảnh báo | Câu về phạm vi giới hạn; dòng đếm món chưa tách axit folic | 1, 3 |
| Hôm nay, danh sách vi chất | Iốt, biotin, molypden không bị tính là "dưới mức"; dòng "7 ngày" ghi số ngày có món | 4, 6 |
| Chi tiết chất | Câu ghi chú về số liệu món ăn; FMN, FAD bỏ chữ "Dạng hoạt động" | 3, 4, 6, 7 |
| Nhập theo nhãn | Ghi chú dưới niacin, vitamin E; hộp nhắc khi số mâu thuẫn | 3, 5 |
| Sửa thành phần của sản phẩm | Câu giải thích cho 5-MTHF ghi theo µg | 7 |
| Ghi buổi tập | Dòng về tuổi của số calo | 8 |
| Thêm, sửa hoạt động | Công tắc "Có cả vận động liên tục" | 8 |

Mục 2 (vitamin E 1.500 IU) và phần vanadi của mục 6 chỉ đổi cách tính, không đổi màn.

## Wireframe

### 1. Bảng Cảnh báo, ngày có món chưa tách axit folic

```
│ Cảnh báo                         │
│ Vượt giới hạn an toàn (0)        │
│ Chưa thấy chất nào vượt giới hạn │
│ an toàn.                         │
│ Chưa tính được axit folic thêm   │
│ vào 2 món.                       │
```

- Ngày không có món như vậy giữ câu hiện nay: "Không có chất nào vượt giới hạn an toàn."
- Đang có chất vượt thì dòng đếm món đứng dưới các thẻ, trước câu "Xem lại liều bổ sung…".
- Dòng này là chữ phụ, không có biểu tượng cảnh báo, không làm hiện chấm ở chuông.
- Chỉ đếm món có thể được thêm axit folic: bột, bánh, mì, gạo, ngũ cốc, món tẩm bột. Rau quả tươi, sữa, trứng, hạt không đếm (27/12/2026).
- Đếm cả món nhà nấu có nguyên liệu chưa tách. Cùng một món ghi hai lần thì đếm một.

### 2. Danh sách vi chất ở Hôm nay

- Iốt, biotin, molypden: dòng vẫn ghi lượng, mức và phần trăm như hiện nay, nhưng không vào số "dưới mức" của nhóm và bộ lọc "Dưới mức". Đủ mức thì vẫn tính là đủ.
- Chế độ 7 ngày, khi số ngày có món ít hơn số ngày có ghi:

```
│ Trung bình 7 ngày có ghi,        │
│ 21/12–27/12. Có món ăn: 1 ngày.  │
```

- Chi tiết chất, chế độ 7 ngày và 30 ngày, thêm cùng câu "Có món ăn: 1 ngày." dưới dòng trung bình.

### 3. Chi tiết chất

Phần giới hạn của niacin:

```
│ Giới hạn an toàn                 │
│ 18 / 35 mg                       │
│ Chỉ tính từ bổ sung và thực phẩm │
│ tăng cường.                      │
│ Món trong thư viện không tách    │  ← mới
│ phần niacin thêm vào, nên không  │
│ được tính vào giới hạn.          │
```

Ghi chú về số liệu món ăn dùng kiểu dòng ⓘ đang có dưới thẻ, chỉ hiện khi trong khoảng đang xem có món ăn:

```
│ ⓘ Chưa gồm phần cơ thể tự tạo    │  ← niacin
│   từ chất đạm, nên lượng thật có │
│   thể cao hơn.                   │

│ ⓘ Một số món chỉ có số gộp của   │  ← omega-3 ALA, omega-6
│   nhóm axit béo này, nên lượng   │
│   thật có thể thấp hơn.          │
```

Mục "Dạng được làm nổi bật" của vitamin B2: tên FMN, FAD vẫn nổi bật, bỏ dòng "Dạng hoạt động" bên dưới. Trình đọc màn hình đọc "dạng được làm nổi bật".

Folate, khi trong ngày có viên ghi 5-MTHF theo µg, ghi dưới dòng phạm vi giới hạn: "Nhãn không ghi µg DFE, nên 5-MTHF được tính như axit folic."

### 4. Nhập theo nhãn: số mâu thuẫn

Bấm Lưu:

```
┌──────────────────────────────────┐
│ Kiểm tra lại nhãn                │
│                                  │
│ Đường bổ sung 12 g lớn hơn       │
│ đường tổng 2 g.                  │
│ Axit folic 400 µg nhiều hơn tổng │
│ folate 400 µg DFE.               │
│                                  │
│        [Kiểm tra lại] [Vẫn lưu]  │
└──────────────────────────────────┘
```

Chạm "Kiểm tra lại", màn cuộn tới ô đầu tiên có vấn đề:

```
│ Đường tổng               [ 2  g] │
│ Đường bổ sung            [12  g] │
│ Lớn hơn đường tổng. Kiểm tra lại │  ← chữ đỏ dưới ô
│ nhãn.                            │
```

- Sửa ô nào trong cặp thì câu đỏ của cặp đó mất.
- Nhãn vừa mâu thuẫn vừa nghi nhầm mg và µg: một hộp nhắc duy nhất, ghi các dòng mâu thuẫn trước, rồi tới phần mg và µg như hiện nay.
- "Vẫn lưu" lưu đúng các số đã nhập. Tổng folate không bị tự nâng.
- Ô niacin và vitamin E có chữ phụ dưới ô lượng: "Tính cả lượng này vào giới hạn an toàn, vì nhãn không tách phần thêm vào."

### 5. Sửa thành phần: 5-MTHF ghi theo µg

```
│ Folate tính theo                 │
│ [Chưa rõ dạng (tính thận trọng)] │
│ Nhãn không ghi µg DFE, nên tính  │  ← mới
│ như axit folic.                  │
```

Câu mới chỉ hiện khi chữ dạng trên nhãn là 5-MTHF (hoặc tên khác của nó) và đơn vị là µg hay mg.

### 6. Ghi buổi tập, người 18 tuổi và từ 60 tuổi

```
│ Đi bộ nhanh: khoảng 120 kcal     │
│ Calo ước tính theo số liệu của   │  ← mới, chữ phụ
│ người 19–59 tuổi.                │
```

- Chỉ hiện khi đang hiện số calo app tự tính. Ẩn số calo, hoạt động tự thêm hoặc chưa có số calo thì không hiện.
- Áp dụng cho màn thêm và màn sửa buổi tập.

### 7. Thêm, sửa hoạt động

```
│ Tập tăng cơ                 (●)  │
│ Ngày có buổi tập này được đếm    │
│ vào số ngày tập tăng cơ          │
├──────────────────────────────────┤
│ Có cả vận động liên tục     ( )  │  ← chỉ hiện khi bật Tập tăng cơ
│ Như đi nhanh, đạp xe. Tắt thì    │
│ không cộng vào phút vận động     │
```

- Công tắc thứ hai mở ra ngay dưới, dùng chuyển động mở rộng đang có. Mặc định tắt.
- Đang tắt thì dòng giải thích của "Vừa" và "Mạnh" đổi thành "Chỉ tính ngày tập tăng cơ", để không nói ngược với công tắc.
- Hoạt động đã tạo trước đây có "Tập tăng cơ" mở ra với công tắc này **bật**, nên kết quả cũ không đổi cho tới khi người dùng tắt.
- Màn Vận động tuần này ghi nhãn "chỉ tăng cơ" như bài tạ có sẵn.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Bảng Cảnh báo | Chưa ghi món: như hiện nay | Như hiện nay | Không đọc được thư viện món: không có dòng đếm, câu đầu dùng "Chưa thấy…" | Dòng đếm món không phải cảnh báo |
| Chi tiết chất | Không có món trong khoảng: không có ghi chú | Như hiện nay | Như hiện nay | Không đổi |
| Nhập theo nhãn | Ô trống không bị so | Nút Lưu bận như hiện nay | Lưu lỗi: như hiện nay | Hộp nhắc và câu đỏ |
| Hoạt động tự thêm | Công tắc thứ hai ẩn | Như hiện nay | Như hiện nay | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thẻ vượt giới hạn, vitamin E và niacin | "chỉ tính bổ sung và thực phẩm tăng cường" |
| Bảng Cảnh báo | "Chưa thấy chất nào vượt giới hạn an toàn." |
| Bảng Cảnh báo | "Chưa tính được axit folic thêm vào {n} món." |
| Chi tiết niacin, giới hạn | "Món trong thư viện không tách phần niacin thêm vào, nên không được tính vào giới hạn." |
| Chi tiết niacin, ghi chú | "Chưa gồm phần cơ thể tự tạo từ chất đạm, nên lượng thật có thể cao hơn." |
| Chi tiết ALA, omega-6 | "Một số món chỉ có số gộp của nhóm axit béo này, nên lượng thật có thể thấp hơn." |
| Chi tiết folate | "Nhãn không ghi µg DFE, nên 5-MTHF được tính như axit folic." |
| Số trung bình | "Có món ăn: {n} ngày." |
| Nhập theo nhãn, niacin và vitamin E | "Tính cả lượng này vào giới hạn an toàn, vì nhãn không tách phần thêm vào." |
| Hộp nhắc, tiêu đề | "Kiểm tra lại nhãn" |
| Hộp nhắc | "Đường bổ sung {a} g lớn hơn đường tổng {b} g." |
| Hộp nhắc | "Đường tổng {a} g lớn hơn carb {b} g." (hoặc "Đường bổ sung …") |
| Hộp nhắc | "Axit folic {a} µg nhiều hơn tổng folate {b} µg DFE." |
| Dưới ô | "Lớn hơn đường tổng. Kiểm tra lại nhãn." |
| Dưới ô | "Lớn hơn carb. Kiểm tra lại nhãn." |
| Dưới ô | "Nhiều hơn tổng folate. Kiểm tra lại nhãn." |
| Sửa thành phần | "Nhãn không ghi µg DFE, nên tính như axit folic." |
| Ghi buổi tập | "Calo ước tính theo số liệu của người 19–59 tuổi." |
| Hoạt động tự thêm | "Có cả vận động liên tục" · "Như đi nhanh, đạp xe. Tắt thì không cộng vào phút vận động" |
| Hoạt động tự thêm, mức Vừa và Mạnh | "Chỉ tính ngày tập tăng cơ" |

## Khác đặc tả

- Hộp nhắc nhãn ghi rõ hai con số mâu thuẫn, để người dùng so với nhãn mà không phải đóng hộp.
- Câu trung bình viết ngắn hơn: "Có món ăn: 1 ngày." nối vào câu đang có, thay vì viết lại cả câu.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn. "µg DFE" chỉ dùng ở folate vì là chữ in trên nhãn.
- [x] Ẩn số calo được tôn trọng: dòng về tuổi ẩn theo số calo.
- [x] Tối đa 3 lần chạm cho thao tác chính: chỉ thêm một chạm khi số trên nhãn mâu thuẫn.
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA: dùng thành phần đang có, câu mới tự xuống dòng.
- [x] Không quảng cáo ở màn cảnh báo.
