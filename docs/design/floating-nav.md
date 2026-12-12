# Thiết kế UX: Thanh tab nổi và nút tròn kiểu viên thuốc

Trạng thái: Đã duyệt (chủ dự án 09/12/2026; phần "Đổi 12/12/2026" duyệt 12/12/2026)
Đặc tả: không cần. Chỉ đổi cách trình bày thanh tab và nút nổi của màn chính; số tab, đích đến, hành động giữ nguyên.

## Đổi 12/12/2026 (chủ dự án duyệt 12/12/2026)

Chủ dự án yêu cầu (12/12/2026):
- nút tròn xuống ngang hàng thanh tab, tách riêng như kiểu đầu (09/12), cao bằng thanh;
- chỉ mục đang chọn có chữ, mục khác chỉ có biểu tượng;
- màn 320 dp phải vừa một hàng;
- cuộn xuống thì ẩn cả thanh và nút, cuộn lên thì hiện lại, chỉ khi nội dung dài hơn một màn.

Chỉnh cùng ngày (chủ dự án 12/12/2026, sau khi xem bản đầu): thanh luôn ở chính giữa màn, nút sát thanh, cách 3 dp (trước là nút sát lề, cách thanh 8 dp). Màn hẹp không đủ chỗ thì thanh lùi về phía không có nút vừa đủ để nút không chạm lề 16 dp; vị trí thanh giữ nguyên ở mọi tab (chủ dự án chọn cách này trong ba cách).

### Bố cục

```
384 dp, nút ghi bên phải (mặc định); màn hẹp hơn thì thanh lùi sang trái
┌────────────────────────────────────┐
│  … nội dung cuộn, chạy sau thanh   │
│                                    │
│   ╭─────────────────────────╮ ╭──╮ │
│   │╭────────────╮           │ │  │ │
│   ││ ▣ Hôm nay  │   ⬭    👤 │ │ +│ │  thanh và nút cùng cao 60 dp
│   │╰────────────╯           │ │  │ │
│   ╰─────────────────────────╯ ╰──╯ │
└────────────────────────────────────┘
      12 dp trên vùng cử chỉ hệ thống

Tab Tôi: không có nút, thanh giữ nguyên chỗ
┌────────────────────────────────────┐
│   ╭─────────────────────────╮      │
│   │  ▣     ⬭    ╭───────╮   │      │
│   │             │ 👤 Tôi │   │      │
│   │             ╰───────╯   │      │
│   ╰─────────────────────────╯      │
└────────────────────────────────────┘

Nút ghi bên trái (Tôi → Hiển thị): đối xứng
┌────────────────────────────────────┐
│ ╭──╮ ╭─────────────────────────╮   │
│ │ +│ │╭────────────╮           │   │
│ ╰──╯ │╰ ▣ Hôm nay ─╯  ⬭    👤  │   │
│      ╰─────────────────────────╯   │
└────────────────────────────────────┘
```

- **Một hàng:** thanh và nút tròn cùng hàng, cùng đáy (cách vùng cử chỉ 12 dp), cùng cao 60 dp. Nút cách thanh 3 dp, không gần lề hơn 16 dp. Thay "nút tròn 56 dp ở trên thanh" của mục "Đổi kiểu" và lần đổi 11/12.
- **Nút tròn:** tròn 60 dp, màu và biểu tượng như hiện nay (+ Ghi, ✎ Sửa, + Thêm sản phẩm; lời nhắc khi nhấn giữ giữ nguyên). Tab Tôi: nút thu nhỏ rồi mờ đi trong 150 ms, thanh không xê dịch.
- **Thanh:** rộng cố định bằng lúc mục dài nhất ("Hôm nay") đang chọn, nên đổi tab không làm thanh co giãn. Thanh nằm chính giữa màn. Nếu khi đó nút (cách thanh 3 dp) chạm lề 16 dp thì thanh lùi về phía kia vừa đủ. Vị trí thanh tính như luôn có nút, nên ở tab Tôi thanh vẫn ở chỗ cũ.
- **Mục chưa chọn:** chỉ biểu tượng 24 dp, ô chạm 52 × 52 dp. Nhãn vẫn là nhãn cho trình đọc màn hình và lời nhắc khi nhấn giữ.
- **Mục đang chọn:** viên thuốc `selected` chứa biểu tượng tô đặc và chữ nằm ngang (biểu tượng bên trái). Đệm trái 12 dp, cách chữ 6 dp, đệm phải 14 dp. Chữ `labelMedium` (13 sp, đậm 600), màu thương hiệu. Khi đổi tab, viên thuốc trượt và đổi bề rộng trong 200 ms. Chữ mục mới hiện dần, chữ mục cũ mờ đi. Hệ thống tắt hiệu ứng thì đổi ngay.
- **Giữ nguyên:**
  - chạm không gợn sóng;
  - chạm tab đang mở thì cuộn lên đầu;
  - quay về Hôm nay thì về hôm nay;
  - nút Back, rung nhẹ.

### Bề ngang (đo bằng phông thật của app, 12/12/2026)

Nhãn `labelMedium`: "Hôm nay" 56,1 dp, "Bổ sung" 51,1 dp, "Tôi" 19,7 dp ở chữ 100%. Ở chữ 130%: 72,9, 66,5 và 25,6 dp.

Thanh cần = 4 + 2 × mục chưa chọn + (12 + 24 + 6 + chữ + 14) + 4. Mục chưa chọn rộng 52 dp, chật thì co còn 48 dp (vẫn đủ vùng chạm). Thanh nằm chính giữa được khi màn rộng ít nhất thanh + 2 × (3 + 60 + 16) = thanh + 158 dp.

| Màn, cỡ chữ | Chỗ cho thanh (màn − 16 − 60 − 3 − 16) | Thanh cần | Kết quả |
|---|---|---|---|
| 320 dp, 100% | 225 | 224,1 | Vừa một hàng; thanh lùi khoảng 31 dp so với giữa |
| 320 dp, 130% | 225 | 240,9 (232,9 khi mục 48 dp) | Chữ "Hôm nay" thu nhỏ khoảng 8% cho vừa, không cắt, không xuống dòng; thanh lùi khoảng 31 dp |
| 360 dp, 100% | 265 | 224,1 | Vừa; thanh lùi khoảng 11 dp |
| 360 dp, 130% | 265 | 240,9 | Vừa; thanh lùi khoảng 20 dp |
| 384 dp, 100% | 289 | 224,1 | Chính giữa |
| 384 dp, 130% | 289 | 240,9 | Vừa; thanh lùi khoảng 8 dp |
| 412 dp, 100% và 130% | 317 | 224,1 / 240,9 | Chính giữa |

Chữ trong thanh vẫn tối đa 130% như hiện nay. Chữ 200% của máy cũng chỉ phóng tới 130% trong thanh.

### Ẩn khi cuộn

- **Khi nào:** chỉ khi danh sách của tab đang mở dài hơn màn (cuộn được). Danh sách ngắn thì thanh và nút luôn hiện.
- **Cuộn xuống** (vuốt nội dung lên): thanh và nút cùng trượt xuống khỏi màn và mờ đi, 200 ms. **Cuộn lên:** trượt lên hiện lại, 200 ms. Chỉ tính cuộn do người dùng kéo. Cuộn do app (chạm tab để lên đầu) thì hiện lại.
- **Luôn hiện lại khi:**
  - đổi tab;
  - về đầu danh sách;
  - danh sách co lại vừa màn (vd. xóa mục);
  - mở bảng Ghi rồi đóng.
- **Trình đọc màn hình bật** (TalkBack): không ẩn, để người dùng luôn tới được thanh.
- **Hệ thống tắt hiệu ứng:** ẩn và hiện ngay, không trượt.
- **Đệm đáy danh sách giữ nguyên:** mục cuối vẫn cuộn lên được phía trên thanh khi thanh hiện.
- **Thông báo nhỏ:** thanh ẩn thì thông báo nằm sát đáy (trên vùng cử chỉ); thanh hiện thì nằm trên thanh như hiện nay.
- **Bàn phím mở:** thanh và nút ẩn như hiện nay.

### Trạng thái thêm

| Trường hợp | Thanh | Nút tròn |
|---|---|---|
| Đang cuộn xuống, danh sách dài | ẩn | ẩn |
| Cuộn lên, về đầu, đổi tab | hiện | hiện (trừ tab Tôi) |
| Danh sách vừa một màn | luôn hiện | luôn hiện (trừ tab Tôi) |
| TalkBack bật | luôn hiện | luôn hiện (trừ tab Tôi) |

### Nội dung chữ

Không thêm chuỗi mới.

### Ghi chú khi làm

- `FloatingTabBar` nhận thêm nút tròn (tùy chọn) và bên đặt nút. Hàng gồm thanh và nút đặt trong `bottomNavigationBar`; bỏ `floatingActionButton` của màn chính, để Scaffold không đặt nút lên trên thanh.
- **Ẩn khi cuộn:** màn chính nghe `UserScrollNotification` của tab đang mở. Có cuộn được thì đổi trạng thái hiện/ẩn và trượt cả hàng bằng `AnimatedSlide` cùng `AnimatedOpacity`.
- **Test:**
  - 320 dp với chữ 100% và 130%: một hàng, không tràn, mỗi mục ô chạm ≥ 48 dp;
  - chỉ mục đang chọn có chữ hiện, mục khác có nhãn trình đọc màn hình;
  - nút trái và phải, cách thanh 3 dp;
  - 384 dp và 412 dp: thanh ở chính giữa màn; 320 dp và 360 dp: nút sát lề 16 dp;
  - tab Tôi không có nút, thanh không xê dịch;
  - cuộn xuống thì ẩn, cuộn lên thì hiện;
  - danh sách ngắn không ẩn;
  - TalkBack (`accessibleNavigation`) không ẩn;
  - chạm tab đang mở thì hiện lại.
- Golden sinh lại qua CI. Ảnh máy ảo 320 dp và 360 dp, sáng và tối, gửi chủ dự án xem trước khi mở PR.
- **Điều chỉnh khi làm (12/12/2026):** hàng thanh và nút chỉ trượt khỏi màn, chỗ của hàng vẫn giữ nguyên. Vì vậy thông báo nhỏ luôn nằm ở chỗ cũ, trên chỗ của thanh, kể cả khi thanh ẩn (không tụt xuống đáy như mục "Ẩn khi cuộn" ghi). Làm vậy để đệm đáy danh sách và vị trí thông báo không nhảy mỗi lần thanh ẩn hay hiện.
- Cuộn từ đầu danh sách: `UserScrollNotification` đến trước khi vị trí đổi, nên màn chính xét hướng kéo trước, sau đó mới xét "đang ở đầu danh sách" (chỉ với `ScrollUpdateNotification`).

> **Đổi 11/12/2026 (chủ dự án duyệt ảnh mẫu):**
> - **Thanh rộng vừa đủ, nằm giữa:** mỗi mục 76 dp, thanh 2 × 4 + 3 × 76 = 236 dp, cao 60 dp, cách vùng cử chỉ 12 dp; màn hẹp thì co lại, luôn cách hai mép ít nhất 16 dp. Nền chọn vẫn trượt giữa các mục. Thay "các mục chia đều bề ngang" (cách hai mép 16 dp) của mục "Đổi kiểu" bên dưới. Lần thanh ngắn trước (09/12) lệch trái cạnh nút tròn nên trông lệch; nay nút tròn ở trên thanh nên thanh giữa màn cân.
> - **Nút ghi bên trái hay phải:** Tôi → Hiển thị thêm một thẻ có dòng chọn "Nút ghi: Bên trái | Bên phải" (mặc định Bên phải), không có ghi chú dưới thẻ (chủ dự án bỏ, 11/12/2026). Áp cho nút tròn ở Hôm nay và Bổ sung (cách mép 16 dp, ngay trên thanh). Nút có chữ ở màn con không đổi. Lưu ở `ui_state` khóa `fab_side` (`left`; không có khóa là bên phải).

Chủ dự án yêu cầu (09/12/2026): thanh tab và nút nổi trông hiện đại hơn, theo kiểu Google Photos. Kiểu này gồm một thanh dạng viên thuốc nổi trên nội dung và một nút tròn riêng ở bên phải.

## Hiện nay

- **Thanh tab:** thanh điều hướng M3 cao 80 dp, sát đáy màn, phủ hết bề ngang, có 3 mục. Mỗi mục có biểu tượng và chữ; mục đang chọn tô biểu tượng đặc trong nền viên thuốc.
- **Nút nổi:** nút "+ Ghi" có chữ, nằm phía trên thanh, cách mép phải 16 dp. Khi cuộn xuống, nút thu lại chỉ còn biểu tượng.
  - Ở ngày cũ, nút đổi thành "✎ Sửa".
  - Tab Bổ sung có nút "+ Thêm sản phẩm".
  - Tab Tôi không có nút.

## Đổi kiểu (chủ dự án 09/12/2026, thay phần "Đề xuất" bên dưới)

Sau khi dùng thử, chủ dự án thấy thanh ngắn lệch trái cạnh nút tròn "nhìn không cân đối" và gửi ảnh mẫu: thanh rộng, các mục chia đều, mỗi mục biểu tượng trên chữ; nút tròn riêng ở góc phải, phía trên thanh.

```
┌──────────────────────────────────┐
│  … nội dung cuộn, chạy sau thanh │
│                             ╭──╮ │
│                             │ +│ │  nút tròn 56 dp, góc phải, trên thanh
│                             ╰──╯ │
│ ╭──────────────────────────────╮ │
│ │╭────────╮                    │ │
│ ││   ▣    │    ⬭        👤     │ │
│ ││Hôm nay │ Bổ sung     Tôi    │ │
│ │╰────────╯                    │ │
│ ╰──────────────────────────────╯ │
└──────────────────────────────────┘
```

- **Thanh:** viên thuốc cao 64 dp, cách hai mép 16 dp, cách vùng cử chỉ 12 dp; nền `surfaceContainerHigh`, bóng mức 3. Ba mục rộng bằng nhau.
- **Mỗi mục:** biểu tượng 24 dp trên nhãn (`labelMedium`). Mục đang chọn: nền viên thuốc `secondaryContainer` trượt sang mục mới trong 200 ms, biểu tượng tô đặc, chữ và biểu tượng màu `onSecondaryContainer`, chữ đậm 500. Mục khác: màu `onSurfaceVariant`, chữ 400.
- **Cỡ chữ:** nhãn tối đa 130%; nhãn dài hơn ô thì thu nhỏ trong ô, không cắt, không xuống dòng. Không còn bước co đệm hay bỏ biểu tượng của kiểu trước.
- **Chạm mục (sửa 10/12/2026, chủ dự án thấy thừa):** không gợn sóng, không lớp nhấn; chỉ nền viên thuốc trượt sang mục mới. Có tiêu điểm bàn phím thì mục vẫn được tô nhẹ.
- **Nút tròn:** nút nổi chuẩn 56 dp, tròn, chỉ có biểu tượng, ở góc phải ngay trên thanh (chỗ mặc định của Scaffold). Biểu tượng, lời nhắc, ẩn ở tab Tôi: như bảng "Nút tròn" bên dưới. Khi đổi tab nút thu và hiện bằng hiệu ứng mặc định của Scaffold.
- **Nội dung phía sau:** danh sách Hôm nay, Bổ sung chừa đáy cho nút nổi (88 dp) cộng chiều cao thanh; tab Tôi chừa 16 dp cộng chiều cao thanh.

## Đề xuất (kiểu đầu, đã thay)

```
Hôm nay (360 dp)
┌──────────────────────────────────┐
│ Hôm nay      ‹  9/12 ▾  ›     🔔 │
│                                  │
│  … nội dung cuộn, chạy sau thanh │
│                                  │
│  ╭──────────────────────────╮ ╭──╮│
│  │╭───────────╮             │ │  ││
│  ││ ◉ Hôm nay │ Bổ sung  Tôi│ │ +││
│  │╰───────────╯             │ │  ││
│  ╰──────────────────────────╯ ╰──╯│
└──────────────────────────────────┘
     12 dp trên vùng cử chỉ hệ thống
```

```
Tab Tôi: không có nút tròn
┌──────────────────────────────────┐
│  ╭──────────────────────────╮    │
│  │ Hôm nay  Bổ sung ╭──────╮│    │
│  │                  │◉ Tôi ││    │
│  │                  ╰──────╯│    │
│  ╰──────────────────────────╯    │
└──────────────────────────────────┘
```

### Thanh viên thuốc

- **Kích thước:** cao 64 dp, bo tròn hết, nằm cách mép trái 16 dp và cách vùng cử chỉ hệ thống 12 dp. Thanh nổi trên nội dung, không còn dải nền sát đáy màn.
- **Màu:** nền `surfaceContainerHigh` kèm bóng mức 3, để nổi lên trên nội dung ở cả chế độ sáng và tối.
- **Mỗi mục:** chạm được cao 48 dp.
  - Mục chưa chọn chỉ có chữ, màu `onSurfaceVariant`.
  - Mục đang chọn có biểu tượng tô đặc và chữ, đặt trong viên thuốc màu `secondaryContainer`.
- **Đổi tab:** viên thuốc trượt sang mục mới trong 200 ms, dùng đường cong chuẩn của M3; khi hệ thống tắt hiệu ứng thì không trượt.
- **Hành vi giữ nguyên:**
  - chạm tab đang mở thì cuộn lên đầu;
  - quay về tab Hôm nay thì về hôm nay (theo [tab-return-today](tab-return-today.md));
  - bấm nút Back.
- **Khi chạm:** rung nhẹ như các nút chọn khác của app.

### Nút tròn

- **Kích thước và vị trí:** tròn 64 dp, cùng hàng và cùng chiều cao với thanh, cách thanh 8 dp, cách mép phải 16 dp. Màu `primaryContainer`, bóng mức 3.
- **Chỉ có biểu tượng, không có chữ** (như kiểu Google Photos). Chữ chuyển thành lời nhắc khi nhấn giữ và nhãn cho trình đọc màn hình:

  | Tab | Biểu tượng | Lời nhắc khi nhấn giữ | Hành động (giữ nguyên) |
  |---|---|---|---|
  | Hôm nay, xem hôm nay | + | Ghi | Mở bảng Ghi |
  | Hôm nay, xem ngày khác | ✎ | Sửa | Mở bảng Ghi cho ngày đó |
  | Bổ sung | + | Thêm sản phẩm | Như nút hiện nay |
  | Tôi | không có nút | | |

- **Hiện và ẩn theo tab:** ở tab Tôi, nút thu nhỏ rồi mờ đi trong 150 ms. Thanh giữ nguyên chỗ cạnh trái, không chạy ra giữa, để các mục không xê dịch khi đổi tab.
- **Khi cuộn:** bỏ kiểu nút thu lại khi cuộn, vì nút đã gọn sẵn. Thanh và nút luôn hiện, không ẩn khi cuộn.

### Nội dung phía sau

- Nội dung cuộn chạy sau thanh. Mọi danh sách ở 3 tab có thêm khoảng trống cuối cao 64 + 12 + 16 dp cộng vùng cử chỉ, để mục cuối cuộn lên được phía trên thanh. Hiện nay danh sách đã chừa chỗ cho nút nổi; phần này đổi theo chiều cao mới.
- Thông báo nhỏ (snackbar) nằm phía trên thanh, không đè lên thanh.
- **Bàn phím mở** (ô tìm, ô nhập trong tab): thanh và nút ẩn đi, như thanh điều hướng hiện nay.

### Bề ngang và cỡ chữ

- Ở khung 360 dp, chữ 100%: 360 − 16 − 8 − 64 − 16 = 256 dp dành cho thanh.
- **Điều chỉnh khi làm (09/12/2026, đo bằng phông thật):** ba mục cộng biểu tượng với đệm 16 dp rộng khoảng 282 dp, không vừa 256 dp như ước tính ban đầu. Vì vậy thêm bước co đệm:
  1. Đệm hai bên mỗi mục 16 dp; chật thì co dần tới 10 dp. Mỗi mục rộng ít nhất 48 dp. Ở 360 dp, chữ 100%, đệm co còn khoảng 11 dp và vẫn giữ biểu tượng.
  2. Đệm co hết mà vẫn chật thì bỏ biểu tượng của mục đang chọn.
  3. Vẫn chật thì thu nhỏ chữ cho vừa. Không thu cả thanh, để mục giữ cao 56 dp và vùng chạm luôn đủ 48 dp. Không cắt chữ, không xuống dòng.
- **Chữ trong thanh phóng tối đa 130%:** ở 200% ba mục không thể vừa 360 dp với vùng chạm đủ lớn.
- Thanh chỉ rộng vừa đủ nội dung, không giãn hết chiều ngang; nút tròn luôn sát mép phải.

### Ngoài phạm vi

- **Nút nổi ở các màn con** (Nhật ký ngày, Thời gian biểu, Quản lý hộp): giữ kiểu "+ chữ" như hiện nay, vì các màn này không có thanh tab.
- **Màn rộng hoặc máy tính bảng** (thanh bên): app hiện chưa có bố cục này.

## Trạng thái

| Trường hợp | Thanh | Nút tròn |
|---|---|---|
| Hôm nay, xem hôm nay | "Hôm nay" chọn | + (Ghi) |
| Hôm nay, xem ngày khác | "Hôm nay" chọn | ✎ (Sửa) |
| Bổ sung | "Bổ sung" chọn | + (Thêm sản phẩm) |
| Tôi | "Tôi" chọn | ẩn |
| Bàn phím mở | ẩn | ẩn |
| Lần đầu mở app (chưa có hồ sơ) | chưa hiện, như hiện nay | chưa hiện, như hiện nay |

## Nội dung chữ

Không thêm chuỗi mới, dùng lại các chuỗi sẵn có: `homeTabToday`, `homeTabSupplements`, `homeTabMe`, `homeLogAction` ("Ghi"), `homeEditAction` ("Sửa"), `supplementsAddProduct` ("Thêm sản phẩm"). Ba chuỗi cuối dùng làm lời nhắc khi nhấn giữ và nhãn trình đọc màn hình của nút tròn.

## Ghi chú khi làm

- **Widget mới:** `ui/core/floating_tab_bar.dart`, gồm thanh và nút tròn. Màn chính đặt widget này vào `bottomNavigationBar`, nền trong suốt và `extendBody: true`; bỏ `floatingActionButton` của màn chính.
- **Test:**
  - đổi tab, chạm lại tab đang mở;
  - nút tròn đổi biểu tượng theo ngày đang xem, ẩn ở tab Tôi;
  - lời nhắc khi nhấn giữ;
  - không tràn ở 360 dp với chữ 100% và 130%;
  - mục cuối danh sách cuộn lên được trên thanh;
  - `pumpApp` kiểm trợ năng.
- **Golden** của màn chính sinh lại qua workflow CI.
- **Ảnh máy ảo** trước và sau, sáng và tối.
