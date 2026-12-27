# Đặc tả: tỷ lệ đạm, béo, carb của ngày có rượu, bia

Trạng thái: Đã duyệt (chủ dự án, 27/12/2026, theo đề xuất ở cả bốn câu hỏi)  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/ruou-bia-nang-luong.md](../design/ruou-bia-nang-luong.md)
Thứ tự MVP: phần còn lại của D11 (P1) trong [kiểm toán dinh dưỡng](../audit-dinh-duong-2026-12-24.md)

## Mục tiêu

Thẻ Năng lượng ở Hôm nay ghi đúng tỷ lệ đạm, béo, carb của ngày có rượu, bia. Hiện nay app bỏ quên phần năng lượng của cồn nên cả ba tỷ lệ đều cao hơn thật.

Ví dụ tính từ số của USDA trong thư viện món. Thức ăn trong ngày là 1.800 kcal.

| Ngày | Chất | App ghi | Đúng | Khuyến nghị | Kết luận |
|---|---|---|---|---|---|
| Thêm 3 lon bia (990 g) | Đạm | 17% | 15% | 10–35% | không đổi |
| | Béo | 25% | 22% | 20–35% | không đổi |
| | Carb | 58% | 51% | 45–65% | không đổi |
| Thêm 2 ly vang đỏ (300 g) | Đạm | 15% | 13% | 10–35% | không đổi |
| | Béo | 36% | 32% | 20–35% | "Cao hơn" thành "Trong khoảng" |
| | Carb | 49% | 44% | 45–65% | "Trong khoảng" thành "Thấp hơn" |

Ngày bia: thức ăn có 18% đạm, 27% béo, 55% carb. Ngày vang: 15%, 37%, 48%.

## Người dùng và tình huống

- Người ghi bữa ăn có bia, rượu vang, rượu mạnh từ thư viện món, rồi xem thẻ Năng lượng ở Hôm nay.
- Người chỉ ghi nước lọc, trà không đường hay rượu mạnh trong ngày. App đang ghi đạm, béo, carb đều 0% và "Thấp hơn", dù chưa có gì để so.

## Quyết định cũ cần đổi

Ngày 17/12/2026 chủ dự án duyệt giữ cách tính hiện tại ([việc chờ quyết](../cho-quyet-2026-12-17.md), mục 2). Lý do khi đó agent nêu là "App không ghi rượu". Lý do này sai: thư viện có 108 món chứa cồn, gồm Bia, Bia nhẹ, Rượu vang đỏ, Rượu vang trắng, Rượu gạo lên men. Duyệt đặc tả này là thay quyết định đó.

## Ràng buộc

- Không thêm mức khuyến nghị, giới hạn, cảnh báo hay lời khuyên về rượu, bia. AGENTS.md chỉ cho dùng các chuẩn đã liệt kê, và không chuẩn nào trong đó nói về cồn.
- Khoảng khuyến nghị của đạm, béo, carb giữ nguyên.
- Lượng cồn chỉ lấy từ USDA. Không suy ra cồn từ phần calo còn thiếu: món thiếu số cũng có phần thiếu này.
- Calo của món và của ngày không đổi, vì số calo USDA đã gồm cồn.

## Nguồn

Đã mở trang gốc bằng Claude in Chrome ngày 27/12/2026.

| Điều cần | Nguồn | Câu gốc |
|---|---|---|
| Khoảng khuyến nghị so với **tổng** năng lượng nạp | NASEM, [Guiding Principles for Nutrition Labeling](https://www.nationalacademies.org/read/10872/chapter/7), ch. 5 | "expressed as a percentage of total energy intake" |
| 1 g cồn = 7 kcal | NASEM, [Dietary Reference Intakes for Energy (2023)](https://www.nationalacademies.org/read/26818/chapter/3), phần Introduction | "7 kcal/g for alcohol" |
| Gam cồn của từng món | USDA FoodData Central, chất số 221 "Alcohol, ethyl" (id 1018) | số liệu CC0, có sẵn trong bộ đang dùng để dựng thư viện |

Gói dữ liệu đã có sẵn hệ số 7 nhưng chưa dùng và chưa ghi nguồn. Việc này thêm nguồn cho hệ số.

**Đo thử trên cả 108 món có cồn:** cộng đạm × 4, béo × 9, carb × 4 và cồn × 7 rồi so với số calo USDA công bố. 107 món lệch không quá 5%; món còn lại (Hard cider) lệch 8%. Vậy hệ số 7 dùng được cho bộ số này.

## Thiết kế kỹ thuật

### 1. Cách tính

- **Tổng năng lượng** = đạm × 4 + béo × 9 + carb × 4 + **cồn × 7**.
- Tỷ lệ mỗi chất = năng lượng của chất đó chia tổng này. Bốn phần (đạm, béo, carb, cồn) cộng lại 100%.
- Ngày không có cồn: số giống hệt hiện nay.

Hai cách khác đã xét và không chọn:

| Cách | Vì sao không chọn |
|---|---|
| Chia cho số calo ghi trên món | Tính cho cả món nhập theo nhãn, nhưng USDA dùng hệ số riêng cho từng loại thực phẩm, nên tổng các phần lệch khỏi 100% cả ở ngày không uống rượu. Món thiếu calo làm tỷ lệ sai. |
| Không đánh giá ngày có rượu, bia | Mất cả thẻ chỉ vì một lon bia, trong khi đủ số để tính đúng. |

### 2. Dữ liệu

- `tools/build_food_library.py` lấy thêm chất 1018, khóa `alcohol`, đơn vị g, chỉ ghi khi lớn hơn 0 (108 dòng mới). Tăng phiên bản thư viện món.
- 952 món USDA trong thư viện không có dòng cồn. Coi là không có cồn, như app đang làm với chất khác. Trong đó có vài món tên có rượu (phô mai rượu vang, giấm); lượng cồn nếu có là nhỏ.
- `tools/build_pack.py`: thêm nguồn cho hệ số 7. `verify_pack.py`: thêm ô đối chiếu hệ số.
- Không đổi lược đồ CSDL nhật ký. Lần ghi món lưu cồn như một dòng chất bình thường.
- `alcohol` không phải chất trong bảng mức khuyến nghị, nên không hiện ở mục vi chất, không có màn chi tiết.

### 3. Engine

- `_computeMacros` cộng thêm phần cồn vào mẫu số. `DailyReport` có thêm `alcoholPercentEnergy`; danh sách `macros` vẫn chỉ có ba chất có khoảng khuyến nghị.
- Ngày có món mà đạm, béo, carb đều bằng 0, hoặc đều dưới 0,5% (làm tròn ra 0%): không đánh giá, trả lý do mới. Trung bình nhiều ngày dùng cùng quy tắc.
- Sửa cả `tools/reference_engine.py` và sinh lại fixtures.

### 4. Thẻ Năng lượng

Ngày có cồn, sau khi làm tròn từ 1% trở lên (hình và chữ chính thức ở [thiết kế](../design/ruou-bia-nang-luong.md)):

```
│ Năng lượng đến từ                │
│ [■■■■▨▨▨▨▨▨⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘⁘▥▥▥▥]    │  ← đoạn cuối màu trung tính
│ ■ Đạm 15%  ▨ Béo 22%             │
│ ⁘ Carb 51%  ▥ Cồn 12%            │
│ ✓ Đạm, béo, carb trong khoảng  ⌄ │  ← vẫn chỉ xét ba chất
│   khuyến nghị                    │
```

Bảng đầy đủ có thêm một dòng dưới Carb:

```
│                  Khuyến nghị     │
│ ■ Đạm      13%   10–35%      ✓   │
│ ▨ Béo      32%   20–35%      ✓   │
│ ⁘ Carb     44%   45–65%      ↓   │
│ ▥ Cồn      11%                   │  ← không có mức, không có đánh giá
```

- Tên dòng là **"Cồn"**, không phải "Rượu, bia". Phần này chỉ là năng lượng của cồn: 3 lon bia có 426 kcal nhưng cồn chiếm 270 kcal, còn lại là carb và đạm của bia.
- Cồn dưới 1% (vd. bia không cồn): vẫn tính vào tổng, không hiện dòng.
- Trình đọc màn hình: "Năng lượng đến từ: đạm 15%, béo 22%, carb 51%, cồn 12%".
- Ngày không có cồn: thẻ giữ nguyên như hiện nay.

Ngày có món nhưng đạm, béo, carb đều bằng 0 thì thay thanh và bảng bằng một câu: **"Món đã ghi không có đạm, béo, carb."** Dòng chất xơ (nếu có) giữ như hiện nay.

### 5. Các đường ghi món

| Đường ghi | Xử lý |
|---|---|
| Món thư viện | Có cồn từ USDA. |
| Món nhà nấu có bia, rượu | Cộng cồn theo gam nguyên liệu, như calo. App không trừ phần bay hơi khi nấu, giống cách tính calo hiện nay. |
| 34 món Việt dựng sẵn | Không món nào có nguyên liệu chứa cồn, nên không đổi. |
| Món nhập theo nhãn, món đã lưu | Chưa có ô cồn. Bia nhập theo nhãn vẫn tính như hiện nay. Muốn đúng thì chọn "Bia" trong thư viện. |
| Món đã ghi trước bản này | Giữ số đã lưu, không tính lại. Ngày cũ có bia vẫn ghi tỷ lệ cũ. |

## Tiêu chí đạt

- [x] 1.800 kcal (18/27/55%) và 990 g Bia: đạm 15%, béo 22%, carb 51%, cồn 12%.
- [x] 1.800 kcal (15/37/48%) và 300 g Rượu vang đỏ: béo 32% "Trong khoảng", carb 44% "Thấp hơn", cồn 11%.
- [x] Bốn tỷ lệ chưa làm tròn cộng lại đúng 100%.
- [x] Ngày không có cồn: mọi ca fixtures hiện có cho cùng số như trước, trừ hai ngày mẫu không có đạm, béo, carb (`sugar_limit`, `dose_sugar`) nay không đánh giá thay vì ghi 0%.
- [x] Bản dựng thư viện có đúng 108 món có dòng cồn. Các dòng khác giống hệt bản trước.
- [x] Bản dựng dừng nếu có món có cồn mà bốn phần cộng lại lệch quá 10% so với calo USDA công bố.
- [x] Bia không cồn: không hiện dòng Cồn, vẫn tính vào tổng.
- [x] Ngày chỉ có nước lọc hoặc rượu mạnh: hiện câu "Món đã ghi không có đạm, béo, carb.", không có "Thấp hơn".
- [x] Món nhà nấu có 100 g Rượu vang đỏ: cồn vào tổng của ngày.
- [x] Dòng Cồn không có mức khuyến nghị, không có mũi tên, không vào cảnh báo.
- [x] Trình đọc màn hình đọc đủ bốn phần. Chữ lớn ở màn 360 dp không tràn.
- [x] Python và Dart cho cùng kết quả trên các ca mới.

## Ngoài phạm vi

- Mức khuyến nghị, giới hạn, cảnh báo, số "ly chuẩn" về rượu, bia.
- Ô nhập cồn cho món theo nhãn. Nhãn bia ghi % thể tích, muốn đổi sang gam phải thêm hệ số có nguồn.
- Tính lại lần ghi cũ.
- Cột cồn trong tệp báo cáo CSV. Tệp chỉ có gam đạm, béo, carb, không có tỷ lệ, nên không bị lỗi này.
- Thêm tên tiếng Việt cho các món rượu, bia còn tên tiếng Anh.

## Câu hỏi đã chốt (27/12/2026, đều theo đề xuất)

1. **Cách tính:** thêm phần cồn vào tổng năng lượng. *Đề xuất: có.*
2. **Tên dòng:** "Cồn" hay "Rượu, bia". *Đề xuất: "Cồn".*
3. **Ngày chỉ có món không có đạm, béo, carb:** thay ba dòng 0% bằng câu "Món đã ghi không có đạm, béo, carb.". *Đề xuất: có.*
4. **Bia, rượu nhập theo nhãn:** để ngoài phạm vi lần này. *Đề xuất: có.*
