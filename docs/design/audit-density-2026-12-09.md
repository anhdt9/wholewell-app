# Rà mật độ thông tin toàn app (09/12/2026)

Trạng thái: Đã duyệt. Chủ dự án duyệt cả D1–D7 và chọn phương án **A** cho D2 (09/12/2026).

> Ghi chú 10/12/2026: các mốc Material 3 trong tệp này (vùng chạm 48 dp, dòng 56/72 dp, thang chữ, màu) được thay bằng [dai-tu-giao-dien](dai-tu-giao-dien.md).

Yêu cầu của chủ dự án (09/12/2026):
- Rà toàn app xem khoảng cách giữa các mục có rút gọn được mà vẫn đúng M3 không.
- Bỏ những thành phần không cần, để mỗi màn hiện được nhiều thông tin hơn.
- Hai việc cụ thể:
  - khi ẩn thẻ ở Tôi → Hiển thị, tiêu đề "Vitamin và khoáng chất" cách thanh trên xa hơn tab Bổ sung nhiều;
  - thiết kế lại thanh trên của Hôm nay: chữ "Hôm nay" ở lề như tab Bổ sung và tab Tôi; ‹ › ở giữa màn, sát ngày.

## Cách kiểm

- **Đo bằng test tạm** (không commit):
  - dựng cùng 40 màn và cùng dữ liệu mẫu như [rà M3 06/12](audit-m3-2026-12-06.md), khung 360 dp, chữ 100%;
  - đo chiều cao nội dung và mọi khoảng trống dọc từ 24 dp trở lên (khoảng không có chữ, biểu tượng hay hình vẽ), kèm chữ ngay trên và dưới khoảng đó.
- **Ảnh máy ảo** Android 11, 360 dp, dữ liệu mẫu ngày 09/12: Hôm nay, Bổ sung, Tôi, Hiển thị.
- **Mốc M3:** chỉ dùng những điều đã đọc trên m3.material.io ở rà 06/12:
  - lề màn 16;
  - dòng danh sách một dòng 56, hai dòng 72;
  - vùng chạm 48;
  - chia nhóm bằng khoảng hở.

  Các đề xuất bên dưới **không** đụng tới những số này. Chúng chỉ đổi khoảng cách riêng của app (giữa các phần, đệm trong khối tự dựng) và bỏ hoặc thu gọn khối.

## Kết quả đo

- **Khoảng cách giữa các dòng đã đúng nhịp:** phần lớn khoảng trống nằm trong 16–28 dp (đệm thẻ 16, tiêu đề nhóm 16 trên, 8 dưới; dòng danh sách theo M3). Không có màn nào sai lề kiểu lỗi.
- **Chỗ thật sự tốn chỗ là vài khối lớn ở Hôm nay:**
  - vòng calo xếp dọc ở 360 dp;
  - thẻ nhắc sao lưu;
  - dòng lưu ý cuối trang;
  - nhịp 24 dp giữa các dòng vi chất.
- **Tab Bổ sung:** mỗi sản phẩm là một thẻ cao khoảng 100 dp.
- **Tab Tôi** (dòng 72 dp, tiêu đề nhóm) và các màn phụ: đúng M3; bớt nữa thì phải đổi cỡ dòng chuẩn, nên không đề xuất.
- **Nguồn số liệu:** test đo được khoảng trống 96–156 dp giữa các nguồn. Lý do là chữ ở đó dùng kiểu chọn được, test không đếm kiểu chữ này. Đây không phải khoảng trống thật, chưa kiểm bằng mắt.

## Đề xuất (đã duyệt 09/12/2026)

Mức tiết kiệm ước tính theo dp ở 360 dp, chữ 100%. Khung nhìn của Hôm nay trên máy 720×1280 khoảng 432 dp.

### D1. Hôm nay: lề trên danh sách 16 → 8, như tab Bổ sung

- **Hiện nay:**
  - danh sách Hôm nay có đệm trên 16 dp, tab Bổ sung 8 dp;
  - khi ẩn thẻ Nước và không có cảnh báo, mục đầu là tiêu đề "Vitamin và khoáng chất" có đệm trên riêng 16 dp, nên chữ cách thanh trên **32 dp**;
  - ở tab Bổ sung, viền thẻ đầu cách thanh trên 8 dp và chữ đầu tiên cách 24 dp.
- **Đề xuất:** đệm trên 8 dp.
  - Tiêu đề nhóm đứng đầu thì chữ cách thanh trên 24 dp, bằng chữ đầu tiên ở tab Bổ sung.
  - Thẻ đứng đầu thì viền cách 8 dp, như tab Bổ sung.
- Tiết kiệm 8 dp. Rủi ro thấp.

### D2. Thanh trên của Hôm nay (thiết kế lại)

Hiện nay: ‹ ở mép trái, "Hôm nay, 9/12 ▾" ở giữa, › ở mép phải, rồi » (về hôm nay, chỉ khi xem ngày khác) và chuông.

**Phương án A (đề xuất):** tên ngày ở lề trái, cùng kiểu chữ với tiêu đề "Bổ sung" và "Tôi". ‹ ngày › ở giữa màn, sát nhau.

```
Hôm nay:                                       Xem hôm qua:
┌──────────────────────────────────┐          ┌──────────────────────────────────┐
│ Hôm nay       ‹ 9/12 ▾ ›       🔔 │          │ Hôm qua       ‹ 8/12 ▾ ›   »   🔔 │
└──────────────────────────────────┘          └──────────────────────────────────┘
```

- **Tiêu đề:** "Hôm nay", "Hôm qua", hoặc thứ trong tuần cho ngày khác (vd. "Thứ Hai").
- **Cụm giữa:** ‹ và › là nút biểu tượng 48 dp, sát hai bên "9/12 ▾". Chạm "9/12 ▾" mở lịch chọn ngày như hiện nay. Đang ở hôm nay thì › mờ.
- **» (về hôm nay):** chỉ hiện khi xem ngày khác, ngay trước chuông.
- **Vừa chỗ ở 360 dp:**
  - tiêu đề dài nhất "Thứ Bảy" khoảng 90 dp;
  - cụm giữa khoảng 150 dp;
  - » và chuông 96 dp.
- **Chữ lớn (130%, 200%):** tiêu đề co lại bằng dấu "…". Cụm giữa giữ nguyên vì là nơi chuyển ngày.
  - **Sửa 10/12/2026 (chủ dự án chọn):** tiêu đề không vừa trọn thì **ẩn hẳn**, không co. Lý do: từ ngày 10 mỗi tháng, ngày có hai chữ số làm cụm giữa rộng hơn; ở chữ 200%, màn 360 dp, tiêu đề chỉ còn 54 dp nên co hẳn thành "…", không đọc được (test trợ năng cũng báo lỗi). Nút ngày vẫn đọc đủ "Hôm nay, 10/12" cho trình đọc màn hình.
  - **Sửa 10/12/2026, lần 2 (chủ dự án yêu cầu):** ở 320 dp mất hẳn chữ "Hôm nay".
    - Cụm "‹ ngày ▾ ›" nằm sát ô cuối bên phải (ô chuông hoặc »), không còn ở giữa màn. Ô cuối vẫn luôn chừa, để cụm không xê dịch khi » hiện ra.
    - Nút ngày gọn hơn: lề trái 4 dp, không lề phải, ▾ 20 dp. Khoảng trống hai bên chữ ngày gần bằng nhau.
    - Các nút sát nhau theo phần nhìn thấy 40 dp: ô chạm 48 dp của ‹ và › chồng lên nút ngày 8 dp mỗi bên, của › chồng lên ô cuối (» hoặc chuông) 8 dp. Vòng tròn của ‹ chạm đầu chữ ngày, của › chạm ngay sau ▾ và chạm nút ở ô cuối. Chỗ chồng thuộc nút vẽ sau (mũi tên trên nút ngày, ô cuối trên ›); mỗi nút vẫn đủ ô chạm 48 dp, nút ngày còn hơn 48 dp chạm được.
    - Tên ngày lấy hết phần còn lại bên trái; không vừa ở cỡ tiêu đề thì nhỏ một bậc (cỡ `titleMedium`) rồi mới ẩn. Ở 320 dp, chữ 100%: "Hôm nay", "Hôm qua", "Chủ Nhật", "Thứ Bảy" đều hiện trọn ở cỡ nhỏ; từ 360 dp giữ cỡ tiêu đề thường.

**Phương án B:** tiêu đề luôn là "Hôm nay" (tên tab, giống "Bổ sung" và "Tôi"); cụm giữa ghi ngày đang xem.

```
│ Hôm nay       ‹ 8/12 ▾ ›   »   🔔 │   ← đang xem hôm qua
```

Phương án B đồng bộ hơn với hai tab kia, nhưng khi xem ngày khác tiêu đề "Hôm nay" mâu thuẫn với ngày ở giữa. Vì vậy đề xuất **A**.

### D3. Thẻ Năng lượng: vòng calo đặt cạnh số, không xếp dọc ở 360 dp

- **Hiện nay:** vòng calo (128 dp) chỉ đặt cạnh số khi chỗ ≥ 320 dp. Ở màn 360 dp, phần trong thẻ chỉ rộng 296 dp, nên vòng nằm trên và số nằm dưới. Riêng phần calo cao khoảng 300 dp.
- **Đề xuất:** ở 360 dp, vòng thu còn 104 dp và đặt cạnh số. Chỉ xếp dọc khi chữ ≥ 130% hoặc chỗ dưới 260 dp.
- Tiết kiệm khoảng **130 dp**. Rủi ro thấp: không đổi số, chữ hay cách tính.

### D4. Dòng vi chất: đệm dọc 12 → 8

- **Hiện nay:** mỗi dòng có đệm 12 trên, 12 dưới, nên giữa thanh của dòng này và tên dòng sau là 24 dp. Mỗi dòng cao khoảng 70 dp.
- **Đề xuất:** đệm 8 trên, 8 dưới, nên khoảng giữa hai dòng còn 16 dp. Dòng vẫn cao hơn 48 dp nên vùng chạm đủ.
- Tiết kiệm 8 dp mỗi dòng: khoảng **60–90 dp** cho 7–11 dòng (nhóm mở và "Các chất khác" tính thêm).

### D5. Thẻ nhắc sao lưu: gọn còn hai dòng

- **Hiện nay:** thẻ viền có ô biểu tượng tròn, tiêu đề, ba dòng giải thích và hai nút. Cao khoảng 150 dp.
- **Đề xuất:** thẻ lưu ý một dòng chữ và hai nút cùng hàng; bỏ ô biểu tượng tròn. Câu giải thích gộp vào dòng chữ.

  ```
  ┌──────────────────────────────────┐
  │ ☁ Chưa sao lưu. Dữ liệu chỉ nằm  │
  │   trên máy này.  Để sau  Sao lưu │
  └──────────────────────────────────┘
  ```

- Tiết kiệm khoảng **50 dp**. Thẻ vẫn ở Hôm nay vì dữ liệu chỉ nằm trên máy.

### D6. Dòng lưu ý cuối trang: 4 dòng → 2 dòng

- **Hiện nay:** "Số liệu chỉ để tham khảo, không thay cho chẩn đoán hay tư vấn của bác sĩ. Nguồn: NASEM (qua NIH ODS), Dietary Guidelines 2025–2030, 2024 Adult Compendium." Ở 360 dp câu này chiếm 4 dòng.
- **Đề xuất:** "Chỉ để tham khảo, không thay chẩn đoán hay tư vấn của bác sĩ." kèm nút chữ "Nguồn số liệu ›" mở màn Nguồn.
- Tiết kiệm khoảng **30 dp**. Câu miễn trừ vẫn còn, tên nguồn đầy đủ nằm ở màn Nguồn.

### D7. Tab Bổ sung: thẻ sản phẩm gọn hơn

- **Hiện nay:** mỗi thẻ có bốn hàng: tên; "Còn 3 viên · Đủ đến hết 11/12"; thanh kho; nhãn "Sắp hết" và "HSD 06/2028".
- **Đề xuất:**
  - nhãn "Sắp hết" và "Sắp hết hạn" lên cùng hàng với tên, ở bên phải;
  - HSD vào dòng chữ: "Còn 3 viên · đến 11/12 · HSD 06/2028";
  - bỏ hàng nhãn riêng.
- Tiết kiệm khoảng **30 dp mỗi sản phẩm**, tức khoảng 150 dp với 5 sản phẩm.
- Phải sửa thiết kế đã duyệt 08/12 ([status mục 149](../status.md), điểm 3), nên cần chủ dự án quyết.

### Không đề xuất

- **Tab Tôi, các màn cài đặt, Ghi món, Nhật ký ngày, Chi tiết chất, Chi tiết sản phẩm:** khoảng cách đúng M3, không có khối thừa.
- **Khung cảnh báo:** vừa thu gọn ở PR #188.
- **Thẻ, nhóm, màu, độ đậm chữ:** bản nháp đại tu bị bỏ ngày 09/12 vì đổi hình thức, nên không đề xuất lại.

## Tổng ước tính ở Hôm nay (dữ liệu mẫu)

D1 + D3 + D4 + D5 + D6 bớt khoảng **280–310 dp**, tức khoảng 0,7 khung nhìn. Màn mẫu khi bật mọi thẻ sẽ từ khoảng 6,5 còn khoảng 5,8 lần khung nhìn. Khi làm sẽ đo lại trên máy ảo, cùng cách đo với PR #188.

## Thứ tự làm nếu duyệt

1. **PR 1:** D1, D2, D3, D4, D6. Tất cả ở Hôm nay, không đổi dữ liệu.
2. **PR 2:** D5 (thẻ sao lưu, có chữ mới) và D7 nếu được duyệt (tab Bổ sung).

Mỗi PR sửa test màn và đo chiều cao trước, sau trên máy ảo.

## Ghi chú khi làm PR 1

Đo trên máy ảo 720×1280 (360 dp), cùng dữ liệu, cùng cách đo với PR #188: màn Hôm nay từ 4.612 px (6,34 khung nhìn) còn 4.188 px (5,85), bớt khoảng 212 dp.

Điều chỉnh nhỏ so với đề xuất:

1. **D2, ngày của năm khác:** tiêu đề ghi năm ("2026") thay cho thứ, cụm giữa chỉ ghi "31/12".
   - Lý do: ở 360 dp, "27/12/2026" làm cụm giữa rộng tới mức tên thứ bị cắt ("Chủ N…").
   - Trình đọc màn hình vẫn đọc đủ "31/12/2026".
2. **D2, ô cuối:** wireframe vẽ cả » và chuông khi xem ngày khác. Chuông vốn chỉ hiện khi xem hôm nay (đặc tả today-alerts-bell), nên hai nút vẫn dùng chung một ô.
3. **D2, vị trí cụm giữa:** tên ngày thật rộng hơn ước tính ("Hôm nay" khoảng 94 dp, cụm giữa khoảng 178 dp). Ở 360 dp cụm dời sang phải khoảng 20 dp để cách tên ngày 4 dp. Từ khoảng 406 dp trở lên, cụm nằm đúng giữa.
4. **D4:** dòng nhóm nhiều chất (vd. "Vitamin tổng hợp") cũng đệm dọc 8, trước đây 16, cho nhịp danh sách đều.
5. **D6:** nút là nút chữ "Nguồn số liệu ›", dấu › nằm trong chữ như "Xem nguồn ›" của thẻ "Bạn có biết".
   - Nút có biểu tượng rộng hơn khoảng 20 dp, làm câu lưu ý ở 360 dp xuống ba dòng.
   - Trình đọc màn hình đọc "Nguồn số liệu".

## Ghi chú khi làm PR 2

Đo trên máy ảo 720×1280 (360 dp), cùng dữ liệu:

- Thẻ nhắc sao lưu cao 152 dp còn 108 dp, bớt 44 dp.
- Tab Bổ sung từ 2.082 px (3,41 khung nhìn) còn 1.618 px (2,87), bớt khoảng 232 dp cho 9 sản phẩm (khoảng 26 dp mỗi thẻ).

Điều chỉnh nhỏ so với đề xuất:

1. **D5:** thẻ dùng thẻ lưu ý chung của app (biểu tượng đám mây, câu, hai nút chữ cùng hàng bên dưới câu). Câu không đủ chỗ để chung hàng với hai nút ở 360 dp.
   - Lâu chưa sao lưu thì ghi "Đã {n} ngày chưa sao lưu. Phần ghi mới chỉ nằm trên máy này."
   - Lý do: bản sao lưu cũ vẫn còn, chỉ phần ghi sau lần đó là chưa có bản sao.
2. **D7, nhãn:** báo cáo ghi nhãn "Sắp hết hạn", nhưng app chưa có trạng thái này. Các nhãn đang có ("Sắp hết", "Đã hết hạn: n viên", "Lưu ý lịch") lên hàng tên.
   - Đủ chỗ thì nhãn nằm sát lề phải.
   - Tên dài hoặc chữ lớn thì nhãn xuống dưới tên, để tên không bị bẻ giữa từ.
3. **D7, dòng chữ:** dự báo ngắn viết thường vì nằm giữa dòng: "đến 11/12", "đến hết hôm nay", "đủ tới khi hết lịch", "đủ hơn 2 năm", "không đủ cho hôm nay".
   - Dòng dài thì xuống dòng theo cụm.
   - Dấu · dính vào cụm trước, nên không dòng nào mở đầu bằng dấu ·.
