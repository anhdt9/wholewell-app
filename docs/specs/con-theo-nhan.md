# Đặc tả: ghi độ cồn khi nhập rượu, bia theo nhãn

Trạng thái: Tạm dừng (chủ dự án, 30/12/2026: ngoài trọng tâm của app; đã duyệt cùng ngày nhưng không code)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/con-theo-nhan.md](../design/con-theo-nhan.md)
Thứ tự MVP: phần còn lại của D11 trong [kiểm toán dinh dưỡng](../audit-dinh-duong-2026-12-24.md), nối tiếp [rượu, bia và tỷ lệ năng lượng](ruou-bia-nang-luong.md)

## Mục tiêu

Người nhập bia, rượu theo nhãn ghi được độ cồn, để thẻ Năng lượng ở Hôm nay tính đúng tỷ lệ đạm, béo, carb của ngày đó.

Hiện nay chỉ món có sẵn trong thư viện mới có số cồn. Bia nhập theo nhãn vẫn đủ calo nếu người dùng gõ calo, nhưng app không biết phần nào của số calo đó là cồn. Vì vậy cả ba tỷ lệ đều cao hơn thật.

Ví dụ thức ăn trong ngày là 1.800 kcal, đồ uống nhập theo nhãn:

| Ngày | Chất | App ghi | Đúng | Khuyến nghị | Kết luận |
|---|---|---|---|---|---|
| 3 lon bia 330 ml, 5% | Đạm | 17% | 15% | 10–35% | không đổi |
| | Béo | 25% | 22% | 20–35% | không đổi |
| | Carb | 58% | 51% | 45–65% | không đổi |
| | Cồn | không hiện | 12% | — | — |
| 300 ml vang, 12% | Đạm | 15% | 13% | 10–35% | không đổi |
| | Béo | 36% | 33% | 20–35% | "Cao hơn" thành "Trong khoảng" |
| | Carb | 49% | 44% | 45–65% | "Trong khoảng" thành "Thấp hơn" |
| | Cồn | không hiện | 10% | — | — |

Thức ăn ngày bia có 18% đạm, 27% béo, 55% carb; ngày vang có 15%, 37%, 48%. Carb và đạm của bia, vang lấy theo số USDA.

## Người dùng và tình huống

- Người uống một loại bia, rượu không có trong thư viện, hoặc muốn ghi đúng độ cồn in trên lon. Họ mở Ghi món, chọn "Nhập theo nhãn".
- Người đã tick "Lưu để dùng lại" một loại bia. Lần sau chọn lại thì có luôn số cồn.

## Ràng buộc

- Không thêm mức khuyến nghị, giới hạn, cảnh báo hay lời khuyên về rượu, bia. Không đổi ra số "ly chuẩn".
- Không tự điền calo hay carb từ độ cồn. Số trên nhãn do người dùng nhập.
- Không đoán độ cồn từ tên món hay từ phần calo còn thiếu.
- Để trống độ cồn thì mọi số giống hệt hiện nay.

## Nguồn

Đã mở trang gốc bằng Claude in Chrome ngày 30/12/2026.

| Điều cần | Nguồn | Câu gốc |
|---|---|---|
| 1 ml cồn nguyên chất nặng 0,7931 g (ở 60 °F) | TTB (Cục Thuế và Thương mại Rượu, Thuốc lá, Bộ Tài chính Mỹ), [What is Density?](https://www.ttb.gov/scientific-services-division/dbmenu1sub3) | "200 proof Ethanol", cột "grams/milliliter": 0.7931 |
| Độ cồn trên nhãn là phần trăm thể tích | TTB, [Definitions](https://www.ttb.gov/scientific-services-division/dbmenu1sub1) | "Proof is twice the percentage of ethanol by volume" |
| 1 g cồn = 7 kcal | Đã có trong gói dữ liệu (NASEM 2023) | xem [đặc tả trước](ruou-bia-nang-luong.md) |

TTB là cơ quan chính phủ Mỹ nên thuộc nhãn A. Chủ dự án duyệt dùng cho đúng hệ số này (30/12/2026), đã ghi vào bảng chuẩn ở AGENTS.md.

**Kiểm chéo hai nguồn khác:**

- NIAAA (thuộc NIH) ghi [một ly chuẩn](https://www.niaaa.nih.gov/health-professionals-communities/core-resource-on-alcohol/basics-defining-how-much-alcohol-too-much) có 14 g cồn, bằng 12 oz bia 5%, 5 oz vang 12% hoặc 1,5 oz rượu 40%. Công thức dưới đây cho cả ba loại là 14,07 g.
- USDA ghi Bia trong thư viện có 3,9 g cồn mỗi 100 g. Công thức cho bia 5% là 3,97 g mỗi 100 ml.

## Thiết kế kỹ thuật

### 1. Cách tính

**Gam cồn = thể tích (ml) × độ cồn / 100 × 0,7931.** Một lon 330 ml, 5% có 13,1 g cồn, tức 92 kcal.

Cồn sau đó vào tổng năng lượng như món thư viện (cồn × 7), không đổi gì ở cách tính tỷ lệ.

### 2. Màn Nhập theo nhãn

- Thêm một ô không bắt buộc: **"Độ cồn (% vol)"**. Phần lớn món không có cồn, nên ô này không hiện sẵn mà nằm sau một dòng mở, cạnh "Thêm vi chất trên nhãn". Hình cụ thể ở bước thiết kế.
- "Số trên nhãn tính cho" đang là **ml**: dùng luôn số đó làm thể tích.
- Đang là g, khẩu phần, gói, hộp, viên hay lọ: hiện thêm ô **"Thể tích (ml)"** cho đúng lượng đó, bắt buộc khi đã nhập độ cồn. App không coi 1 g là 1 ml.
- Có đủ hai số thì hiện ngay gam cồn tính được, để người dùng thấy số có hợp lý không.

### 3. Kiểm số nhập

| Trường hợp | Xử lý |
|---|---|
| Độ cồn dưới 0 hoặc trên 100 | Báo lỗi dưới ô, không cho lưu. |
| Độ cồn bằng 0 | Coi như không có cồn. |
| Calo của cồn lớn hơn calo trên nhãn quá 10% | Nhắc kiểm lại như các cặp số mâu thuẫn hiện có, vẫn cho lưu. Thường do nhãn ghi calo cho 100 ml còn người dùng nhập thể tích cả lon. |
| Nhãn không ghi calo, đạm, béo hoặc carb | Giữ như hiện nay: app ghi là chưa rõ, không đánh giá tỷ lệ của ngày đó. Có độ cồn cũng không thay đổi việc này. |

Ngưỡng 10% là quy tắc của app để bắt lỗi gõ, cùng mức đang dùng khi kiểm món có cồn lúc dựng thư viện. Đây không phải chuẩn dinh dưỡng.

### 4. Dữ liệu

- `tools/build_pack.py`: thêm khối lượng riêng của cồn kèm nguồn, câu gốc, ngày tra. `verify_pack.py` thêm ô đối chiếu hệ số và ba loại đồ uống của NIAAA. Tăng phiên bản gói.
- Engine: một hàm đổi thể tích và độ cồn ra gam, viết ở cả Dart và `reference_engine.py`, có ca trong fixtures.
- **Không đổi lược đồ CSDL.** Lần ghi món và món đã lưu giữ cồn như một dòng chất bình thường (`alcohol`, đơn vị g), giống món thư viện. Độ cồn và thể tích đã gõ không được lưu riêng.
- Món đã lưu: `entryFromCustomFood` phải đọc được dòng `alcohol`. Đổi lượng đã uống thì gam cồn đổi theo cùng tỷ lệ.

### 5. Các đường khác

| Đường ghi | Xử lý |
|---|---|
| Ghi lại bữa trước, sửa lượng món đã ghi | Cồn đi theo như các chất khác. |
| Món theo nhãn đã ghi hoặc đã lưu trước bản này | Giữ nguyên, không có cồn. Muốn có thì nhập lại. |
| Tệp báo cáo CSV | Không thêm cột, như đặc tả trước. |

## Tiêu chí đạt

- [ ] 330 ml, 5%: 13,1 g cồn. Ba loại đồ uống của NIAAA đều ra 14,07 g, lệch không quá 1% so với 14 g.
- [ ] 1.800 kcal (18/27/55%) và 3 lon 330 ml, 5% nhập theo nhãn: đạm 15%, béo 22%, carb 51%, cồn 12%.
- [ ] 1.800 kcal (15/37/48%) và 300 ml vang 12%: béo 33% "Trong khoảng", carb 44% "Thấp hơn", cồn 10%.
- [ ] Để trống độ cồn, hoặc nhập 0: dữ liệu lưu giống hệt trước khi có tính năng.
- [ ] Đơn vị ml: không hỏi thể tích. Đơn vị khác: có độ cồn mà thiếu thể tích thì báo lỗi dưới ô.
- [ ] Độ cồn 101 hoặc −1: không lưu được, câu báo ở đúng ô.
- [ ] Nhãn ghi 43 kcal cho 100 ml nhưng thể tích gõ 330 ml, 5%: có nhắc kiểm lại; chọn vẫn lưu thì lưu được.
- [ ] Nhãn thiếu carb: tỷ lệ của ngày vẫn là "chưa rõ", kể cả khi có độ cồn.
- [ ] Lưu để dùng lại rồi uống gấp đôi: gam cồn gấp đôi, tỷ lệ đúng.
- [ ] Ghi lại bữa trước và sửa lượng giữ đúng gam cồn.
- [ ] Không màn nào có mức khuyến nghị, giới hạn, cảnh báo sức khỏe hay lời khuyên về cồn.
- [ ] Python và Dart cho cùng kết quả. Chữ 200% ở màn 360 dp không tràn.

## Ngoài phạm vi

- Mức khuyến nghị, giới hạn, lời khuyên, số "ly chuẩn".
- Ước tính calo, carb từ độ cồn khi nhãn không ghi.
- Đọc độ cồn bằng cách chụp nhãn hoặc quét mã vạch.
- Thêm loại bia, rượu Việt Nam vào thư viện món.
- Sửa số của món đã lưu.

## Câu hỏi đã chốt (30/12/2026, đều theo đề xuất)

1. **Dùng TTB làm nguồn cho đúng một hệ số này?** TTB là cơ quan chính phủ Mỹ, số liệu công khai và miễn phí. *Đề xuất: có, và thêm một dòng vào bảng chuẩn trong AGENTS.md, ghi rõ chỉ dùng để đổi độ cồn ra gam.*
2. **Nhãn không ghi calo thì sao?** *Đề xuất: không tự tính. Thay vào đó, dưới ô độ cồn có câu gợi ý chọn "Bia" trong thư viện nếu nhãn không ghi calo.*
3. **Ô độ cồn ẩn sau một dòng mở, không hiện sẵn cho mọi món?** *Đề xuất: ẩn, để màn nhập không dài thêm.*
