# Thiết kế UX: Đồng bộ giao diện theo Material Design 3

Trạng thái: Đã duyệt (03/12/2026: chủ dự án yêu cầu "làm full luôn, đúng chuẩn m3 cho tôi không có ngoại lệ")  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/ui-dong-bo.md](../specs/ui-dong-bo.md)

> Từ 10/12/2026, mục "Chuẩn chung" (chữ, màu, khoảng cách và hình dạng, bảng thành phần, biểu tượng, vùng chạm 48 dp) và quy tắc danh sách không bọc thẻ được thay bằng [dai-tu-giao-dien](dai-tu-giao-dien.md). Khung K1–K8, các thay đổi C1–C10, C12, bảng hộp thoại, bảng trạng thái và nội dung chữ vẫn giữ.

Ảnh mẫu, dựng thử ở 360 dp bằng thành phần Flutter thật và dữ liệu giả lập. Biểu tượng Material có sẵn đang thay tạm Material Symbols. Chữ trong ảnh là minh họa; chữ thật giữ như app (vd. "Lưu trữ sản phẩm", không phải "Ngừng dùng"; hộp thoại hộp hết hạn là "Không trừ" · "Trừ"), chỗ đổi ghi ở "Nội dung chữ". Ảnh dựng trước khi bỏ bảng ngoại lệ: chọn bữa nay là thẻ lọc, ô tìm mở màn tìm toàn màn hình, thanh chia ô có dấu chọn; chỗ ảnh khác wireframe thì theo wireframe.

![Hôm nay, Ghi món, Sửa món, Sản phẩm](ui-dong-bo/mau-1.png)

![Nhật ký, Bổ sung, Tôi, hộp thoại](ui-dong-bo/mau-2.png)

## Chuẩn gốc và phạm vi

- **Material 3 bản gốc (baseline)**, đúng như Flutter (`material_ui`) hỗ trợ. Bản M3 Expressive Flutter chưa hỗ trợ nên không thuộc phạm vi.
- Điện thoại (compact). Máy tính bảng ngoài phạm vi.
- **Không có ngoại lệ**, trừ một chỗ chủ dự án chọn ngày 04/12/2026: thông báo nhỏ có nút tự đóng sau 3 giây (C1). Chỗ nào bản nháp trước làm khác M3 đã đổi theo hướng dẫn đọc lại ngày 03/12/2026.

| # | Thay đổi người dùng thấy | Trước |
|---|---|---|
| C1 | Thông báo nhỏ chỉ một nút. Có nút (Hoàn tác, Sửa) thì kèm ✕ và **tự đóng sau 3 giây** (chủ dự án chọn 04/12/2026, khác M3); đang bật trình đọc màn hình, hoặc nút "Thử lại" khi đọc lỗi, thì ở lại tới khi bấm, đóng (✕, vuốt) hay có thông báo khác. Không nút thì tự đóng sau 4 giây | Tự đóng sau 3 giây; ghi nhanh có thêm nút "Sửa" |
| C2 | Xóa mục nhật ký **xóa ngay**; "Hoàn tác" chép lại đúng như cũ (kể cả trừ kho, lần theo lịch) | Ẩn trước, xóa thật khi thông báo đóng |
| C3 | Giờ trong ngày: công tắc bữa thành **ô chọn** (công tắc theo M3 phải có hiệu lực ngay) | Công tắc |
| C4 | Biểu mẫu thành **hộp thoại toàn màn hình**: ✕ và "Lưu" trên thanh. "Lưu" luôn bấm được; thiếu hay sai thì báo lỗi dưới ô. Đóng khi đã sửa thì hỏi "Bỏ thay đổi?"; lưu hỏng thì hộp thoại "Chưa lưu được". Riêng Giờ trong ngày mở từ Tôi: "Lưu" chỉ hiện khi đã đổi (chủ dự án yêu cầu 04/12/2026) | Nút "Lưu" ở đáy, trong thân hoặc trên thanh; có màn khóa nút |
| C5 | Bỏ menu ⋮ ở Chi tiết sản phẩm; hai mục trong đó thành nhóm "Quản lý" cuối trang | Menu ⋮ |
| C6 | Chọn bữa thành **thẻ lọc chọn một** (thanh chia ô không giữ được một dòng ở chữ lớn) | Thanh chia bốn ô |
| C7 | Hai cách tìm ([bot-thao-tac-thua](bot-thao-tac-thua.md), chủ dự án duyệt 19/12/2026, thay quy tắc cũ "mọi ô tìm mở màn tìm toàn màn hình"). **Tìm tại chỗ** (`InlineSearchField`) khi màn đã có danh sách để chọn và người dùng chọn liên tiếp trên đó: Ghi món, Thêm buổi tập, Chọn hoạt động cho lịch tập; tìm nguyên liệu Món nhà nấu cũng dùng ô này trên màn riêng. **Màn tìm toàn màn hình (K7)** khi chọn một mục rồi đi tiếp hay quay về, màn gốc không có danh sách đó: Vi chất trên nhãn, Ghi một lần, Thư viện bổ sung, đổi hoạt động khi sửa buổi tập | Mọi ô tìm mở màn tìm toàn màn hình |
| C8 | Chọn ngày bằng **màn chọn ngày toàn màn hình** (✕, "Lưu", đổi sang gõ) | Hộp thoại lịch |
| C9 | "Uống sớm?" thành **bảng đáy hai lựa chọn** | Hộp thoại hai nút |
| C10 | Nhãn nút ngắn, **không xuống dòng kể cả chữ 200%** | Có nút xuống dòng |
| C11 | Biểu tượng Material Symbols (gói `material_symbols_icons`, Apache-2.0) | Lucide |
| C12 | Chỗ bấm được trong thân màn **nhìn ra là bấm được**: có biểu tượng, viền hoặc mũi tên (chủ dự án duyệt 05/12/2026, mục "Nhận ra chỗ bấm được") | Nhiều chỗ chỉ có chữ |

## Chuẩn chung

### Nhận ra chỗ bấm được (05/12/2026)

Trong thân màn, bảng đáy và thẻ, thứ bấm được không được trông như chữ thường:

- Nút chữ đứng riêng hay cạnh nội dung luôn có biểu tượng đầu nút.
- Nút trong thẻ lưu ý **cảnh báo, lỗi** (chữ nút theo chữ của thẻ) và nút trên thẻ tô đứng thay mũi tên (thẻ lần uống kế tiếp) là nút viền.
- Xóa, rút đồng ý ở cuối trang là dòng danh sách màu lỗi có biểu tượng, không mũi tên (mở hộp thoại hoặc làm ngay).
- Dòng danh sách mở màn khác có ▸; dòng ghi ngay khi chạm có ⊕ đầu dòng.
- Màu chính chỉ dùng cho thứ bấm được: đường dẫn chỉ đọc dùng màu chữ thường.

Giữ nút chữ như M3: hộp thoại, "Lưu" trên thanh, nút phụ dưới nút chính (ghim đáy, bảng đáy, trạng thái lỗi), thẻ thông tin ("Để sau", "Đã hiểu"…), "Ngắt kết nối" trong thẻ Google Drive, "Hoàn tác" trên thông báo nhỏ.

### Lề dòng danh sách (06/12/2026)

Dòng danh sách đệm **16 hai đầu** (theme `ListTileThemeData`, dòng chất ở Hôm nay cùng lề). Mặc định M3 (baseline list) là đầu 16, cuối 24; chủ dự án thấy mũi tên, công tắc cuối dòng cách mép phải xa hơn lề trái nên chọn bằng nhau (lệch spec có chủ ý, đã thử 24 theo spec rồi đổi lại cùng ngày). Dòng có ô tích ở đầu và dòng lần uống đặt lề riêng đầu 4 và 12, cuối 16.

### Khung màn

| Khung | Dùng cho | Thành phần |
|---|---|---|
| K1 Trang tab | 4 tab | Top app bar nhỏ (hoặc thanh ngày), NavigationBar, tối đa một Extended FAB |
| K2 Trang con | Màn xem, danh sách, cài đặt có hiệu lực ngay | App bar nhỏ có ←, tiêu đề ngắn; nút chính (nếu có) ghim đáy |
| K3 Hộp thoại toàn màn hình | Biểu mẫu có nhập liệu hoặc bộ chọn lồng | App bar: ✕, tiêu đề, nút chữ "Lưu" (hoặc động từ) luôn bấm được; không có nút ở đáy |
| K4 Bảng đáy | Chọn nhanh, cảnh báo, xác nhận lần uống | Tay kéo (chạm để mở hết hoặc thu); cao theo nội dung, tối đa nửa màn lúc mở; kéo lên mở hết màn, khi đó có ✕; nội dung cuộn trong bảng; nút chính ghim đáy bảng; cảnh báo lên đầu |
| K5 Hộp thoại cơ bản | Xác nhận, câu hỏi ngắn | Tiêu đề nói rõ việc; tối đa hai nút chữ, xác nhận ở cuối; việc phá hủy dùng màu lỗi; nút xác nhận được khóa tới khi chọn hoặc gõ đủ |
| K6 Thông báo nhỏ | Kết quả vừa làm | Nổi trên thanh điều hướng và nút nổi; một lần một thông báo; tối đa hai câu; tối đa một nút hành động kèm ✕, tự đóng sau 3 giây (ở lại khi bật trình đọc màn hình hoặc nút "Thử lại"); không nút thì tự đóng sau 4 giây; không biểu tượng |
| K7 Màn tìm | Ô tìm chọn một mục rồi đi tiếp (C7) | Toàn màn hình: ←, ô gõ tự bật bàn phím, ✕ xóa chữ; chưa gõ thì gợi ý (gần đây, đã lưu) |
| K8 Chọn ngày | Đổi ngày ghi, đổi ngày đang xem | Toàn màn hình: ✕, "Lưu"; ngày đang chọn ở đầu, nút đổi giữa lịch và gõ ngày; lỗi dưới ô |

Đang lưu ở K3: "Lưu" đổi thành vòng quay nhỏ, ✕ tắt. Lưu hỏng: hộp thoại "Chưa lưu được" (một nút "Đóng"), giữ nguyên biểu mẫu.

Chuyển màn (04/12/2026): mọi trang dùng chuyển màn Material của Flutter; trang bị phủ, kể cả màn chính, lùi và mờ đi, không đứng yên dưới trang đang hiện (đứng yên thì ripple trên thẻ vừa chạm chạy tới hết, thấy rõ dưới trang mới). K3 cũng mở như trang thường, không đặt `fullscreenDialog`. Riêng từ màn đang tải vào màn chính không hiệu ứng ([audit-ux-2026-12](../specs/audit-ux-2026-12.md), mục C).

### Chữ (Be Vietnam Pro, thang M3)

| Kiểu M3 | Cỡ | Dùng cho |
|---|---|---|
| headlineSmall | 24 | Tên món, tên sản phẩm trong thân màn; số lớn trong vòng năng lượng |
| titleLarge | 22 | Tiêu đề app bar |
| titleMedium | 16, đậm vừa | Tiêu đề thẻ, ngày trên thanh ngày. **Tiêu đề nhóm trong danh sách: màu chính** (chủ dự án góp ý 06/12/2026: màu chữ phụ trông như dòng phụ, chữ trắng cỡ 14 ngang chữ thường; không bấm được, không biểu tượng, khác nút chữ) |
| titleSmall | 14, đậm vừa | Chữ nhỏ cần nhấn trong thân màn (nhãn nhóm chọn, giá trị cuối dòng) |
| bodyLarge | 16 | Tên dòng, chữ ô nhập |
| bodyMedium | 14 | Dòng phụ, đoạn giải thích |
| bodySmall | 12 | Chữ giúp, chú thích, nguồn |
| labelLarge | 14, đậm vừa | Nút |
| labelSmall | 11 | Nhãn "ước tính", hạn dùng, "Sắp hết" |

Màn không đặt cỡ chữ. Số dùng chữ số đều bề rộng (`tabularNumberStyle`) như hiện nay.

### Màu: sinh từ teal #1B6B5C (phương án B)

Một hạt màu cho cả sáng và tối (`ColorScheme.fromSeed`). Màu riêng theo cách "custom color" của M3: mỗi màu gốc sinh bộ bốn vai (màu, chữ trên màu, nền, chữ trên nền) cùng cách M3 sinh vai chính; không chọn tay mã màu nào. Tương phản tính ngày 03/12/2026; chữ cần đạt 4,5:1, đồ họa 3:1.

| Vai trò | Màu gốc | Sáng: màu · nền / chữ trên nền | Tối |
|---|---|---|---|
| Nền, chữ, thanh, hộp thoại | teal #1B6B5C | vai M3 (`surface` #F5FBF7…) | vai M3 (#0E1513…) |
| Nút chính, thực phẩm, đạm | teal | `primary` #076B5B (6,1:1) | #84D6C2 (10,9:1) |
| Thẻ cần thao tác (lần uống tới) | teal | `secondaryContainer` #CDE8DF / #334B45 (7,3:1) | #334B45 / #CDE8DF |
| Bổ sung, carb | #3B67B0 | #425E91 (6,2:1) | #ACC7FF (10,9:1) |
| Béo | #9A6A1C | #805610 (6,1:1) | #F4BD6F (10,9:1) |
| Trong khoảng | #1F7A52 | #266A4A (6,2:1) | #91D5AD (10,9:1) |
| Cảnh báo: biểu tượng, mũi tên, vạch giới hạn, thanh "sắp hết" | #B26A00 | #855317 (6,2:1) | #FCB974 (10,9:1) |
| Cảnh báo: nền thẻ, chữ; số vượt trên nền đó dùng `error` | #B26A00 | #FFDCBD / #693C00 (7,2:1); đỏ 5,0:1 | #693C00 / #FFDCBD; đỏ 5,5:1 |
| Xóa, vượt giới hạn | M3 | `error` #BA1A1A (6,2:1) | #FFB4AB (10,9:1) |
| Chữ phụ, chấm dưới mức | M3 | `onSurfaceVariant` (8,9:1) | (10,9:1) |

### Khoảng cách và hình dạng

- Lưới 4 dp (`AppSpacing`). Lề ngang 16. Giữa các nhóm 24. Giữa các thẻ 12. Trong thẻ 16.
- Danh sách **trải hết bề ngang** (không bọc thẻ, không vạch giữa dòng; một vạch hoặc khoảng 24 giữa hai nhóm).
- Hình dạng, chiều cao theo mặc định M3: nút 40 dp bo tròn hẳn (vùng chạm 48), ô nhập viền góc 4, thẻ chọn góc 8, thẻ góc 12, nút nổi góc 16, hộp thoại và bảng đáy góc 28, thanh điều hướng 80.

### Thành phần

| Thành phần | Quy tắc |
|---|---|
| Nút | Mỗi màn tối đa một `FilledButton` (việc chính). Phụ: `FilledButton.tonal`. Bậc ba: `TextButton` kèm biểu tượng đầu nút (trừ chỗ giữ nút chữ ở "Nhận ra chỗ bấm được"). `OutlinedButton` chỉ khi không cạnh thẻ chọn, gồm nút trong thẻ cảnh báo, lỗi. Xóa: dòng danh sách màu lỗi có biểu tượng, cuối trang. Nhãn 1–3 từ, **một dòng** kể cả chữ 200% ở 360 dp; không vừa thì viết ngắn hơn hoặc đổi thành dòng chạm được |
| Ô nhập | `OutlinedTextField`, nhãn ngắn một dòng, đơn vị ở đuôi (`suffixText`), giải thích ở `helperText`, lỗi ở `errorText` kèm biểu tượng. Bỏ dấu "*"; ô tùy chọn ghi "(tùy chọn)" trong nhãn |
| Ô tìm | Tìm tại chỗ: `InlineSearchField` (gõ ngay, danh sách thay bằng kết quả; quay lại khi có chữ thì xóa chữ). Màn tìm: `SearchViewBar`, chạm mở K7. Chọn theo C7 |
| Danh sách thả | `DropdownMenu` (thay `DropdownButtonFormField`) |
| Chọn 2–3 mục ngắn | `SegmentedButton` có dấu chọn; chỉ dùng khi mọi ô giữ một dòng ở 200% (Hôm nay · 7 ngày, µg · IU, Nam · Nữ, Có · Không). Nhiều mục hơn (bữa ăn) dùng `FilterChip` chọn một |
| Lọc, khẩu phần, bữa | `FilterChip`; nhãn dài quá 20 ký tự thì chuyển danh sách nút tròn; chỉ có một lựa chọn thì không hiện thẻ |
| Chọn một trong danh sách | `RadioListTile` |
| Bật tắt | `Switch` chỉ khi có hiệu lực ngay; trong biểu mẫu có Lưu dùng `Checkbox` |
| Giờ, ngày | Một kiểu dòng: `ListTile` biểu tượng, nhãn, giá trị ở đuôi; chạm mở bộ chọn giờ (M3) hoặc màn chọn ngày (K8) |
| Thanh tiêu đề | Tiêu đề ngắn, không cắt, không xuống dòng; tên món, sản phẩm, chất đưa vào thân (headlineSmall). Tối đa hai nút bên phải. Mọi tiêu đề trong tài liệu này đã đo vừa một dòng ở 360 dp, chữ 100% |
| Nút nổi | Extended FAB ở Hôm nay ("Ghi"), Nhật ký ("Ghi"), Bổ sung ("Thêm sản phẩm"), Hộp ("Thêm hộp"). Cuộn xuống thu thành nút tròn. Danh sách chừa đáy 88 dp |
| Thông báo nhỏ | Theo K6; đổi dữ liệu (khôi phục, xóa toàn bộ) thì đóng mọi thông báo |
| Tiến trình | Dưới 200 ms không hiện gì; sau đó vòng quay (một kiểu, bản M3 mới nhất Flutter có). Bỏ khung xương (`LoadingSkeletonBox`). Quét, nhận chữ: thanh tiến trình thẳng như nay. Trong nút: vòng quay nhỏ màu chữ nút. Riêng màn chờ mở dữ liệu giữ mốc 300 ms đã duyệt ở [audit-ux-2026-12](../specs/audit-ux-2026-12.md) |
| Trống | `EmptyState`: biểu tượng, một câu, một nút |
| Lỗi tải | `ErrorState`: một câu, nút "Thử lại" |
| Lưu ý, cảnh báo | Một thẻ `NoticeCard` ba mức: **thông tin** (`surfaceContainerHighest`, biểu tượng info); **cảnh báo** (hổ phách, biểu tượng tam giác, số vượt màu lỗi); **lỗi** (`errorContainer`) |
| Nhãn trạng thái | "ước tính", hạn dùng, "Sắp hết", "Đã hết hạn": một thành phần `StatusTag`, chữ labelSmall, luôn có chữ |

### Biểu tượng: Material Symbols (outlined, 24 dp; mục thanh điều hướng đang chọn dùng bản tô đặc)

| Lucide | Material Symbols | Lucide | Material Symbols |
|---|---|---|---|
| activity (tab Hôm nay) | today | image | image |
| activity (buổi tập chung) | directions_run | inbox | inbox |
| arrowDown, arrowUp | arrow_downward, arrow_upward | info | info |
| arrowDownUp | swap_vert | leaf | self_improvement |
| arrowLeft | arrow_back | lock | lock |
| bell | notifications | logIn | login |
| bicepsFlexed | exercise | minus, plus | remove, add |
| bike | directions_bike | mountain | hiking |
| bookOpen | menu_book | package | package_2 |
| calendar | calendar_today | pencil | edit |
| camera | photo_camera | personStanding | accessibility_new |
| check, checkCheck | check, done_all | pill | pill |
| chevronLeft, chevronRight | chevron_left, chevron_right | repeat | repeat |
| chevronDown, chevronUp | expand_more, expand_less | refreshCw | refresh |
| circle (liều chưa đánh dấu) | radio_button_unchecked (dấu chọn dùng `RadioListTile`) | sailboat | rowing |
| circleDot (môn bóng) | sports_soccer | scanBarcode | barcode_scanner |
| circleAlert, circleCheck | error, check_circle | scanText | document_scanner |
| circleMinus, circleX | do_not_disturb_on, cancel | search, settings | search, settings |
| clock | schedule | shieldCheck | verified_user |
| cloudDownload, cloudUpload | cloud_download, cloud_upload | smartphone | smartphone |
| copy | content_copy | trash2 | delete |
| cupSoda, droplet | local_drink, water_drop | triangleAlert | warning |
| databaseBackup | backup | user | person |
| dumbbell | fitness_center | utensils | restaurant |
| ellipsisVertical | more_vert (chỉ còn ở món tự nhập trong Ghi món; Chi tiết sản phẩm bỏ menu, C5) | volleyball | sports_volleyball |
| eye, eyeOff | visibility, visibility_off | waves | pool |
| filePenLine | edit_document | wifiOff | wifi_off |
| flashlight, flashlightOff | flashlight_on, flashlight_off | wind (môn chạy) | sprint |
| folderOpen | folder_open | x | close |
| footprints | steps | zap | bolt |
| goal | sports_score | | |

Thêm mới (không thay Lucide nào): description (chính sách, văn bản đồng ý), download (xuất dữ liệu), archive (lưu trữ sản phẩm), bookmark_remove (bỏ lưu món), alarm, bedtime (giờ dậy, giờ ngủ), calendar_month (xem lịch ở màn chọn ngày), arrow_drop_down, arrow_drop_up (danh sách thả).

Tên kiểm lại với gói khi thêm. Nút quay lại, đóng, mũi tên thả, dấu chọn của Flutter cũng đổi sang bộ này.

### Trợ năng

- Vùng chạm tối thiểu 48 dp; nút biểu tượng có `tooltip`.
- Chữ tới 200%: danh sách xếp giá trị xuống dòng dưới; nút và thẻ chọn giữ một dòng (nhãn đủ ngắn, kiểm bằng test).
- Không dùng riêng màu: vượt giới hạn có chữ "Vượt", thanh có số, tab đang chọn có biểu tượng tô đặc và nền.
- Giữ các thao tác trợ năng đã có (vuốt xóa có "Xóa"; về hôm nay nay bằng nút », đổi 05/12/2026).

## Luồng người dùng

Số lần chạm không đổi.

```mermaid
flowchart LR
  T[Hôm nay] -- "＋ Ghi" --> S[Bảng Ghi]
  S --> F[Ghi món]
  F -- chọn món --> P["Khẩu phần (K3)"]
  P -- Lưu --> R{Vượt giới hạn mới?}
  R -- không --> SB[Thông báo nhỏ + Hoàn tác]
  R -- có --> WS[Bảng cảnh báo + Đã hiểu]
  F -- "Gần đây (một chạm)" --> R
  S --> W["Ghi nước (K3)"]
  S --> B["Ghi bổ sung"]
  B -- "Ghi / chọn" --> D["Ghi lần uống (K3)"]
  S --> E["Thêm buổi tập (K3)"]
  T -- "Đã uống" --> R
```

```mermaid
flowchart LR
  K["Biểu mẫu (K3)"] -- "✕ hoặc Quay lại" --> C{Đã sửa?}
  C -- không --> X[Đóng]
  C -- có --> Q["Bỏ thay đổi? · Ở lại · Bỏ thay đổi"]
  K -- Lưu --> V{Hợp lệ?}
  V -- không --> L[Báo lỗi dưới ô, cuộn tới lỗi đầu]
  V -- có --> O[Lưu, đóng, thông báo nhỏ]
```

## Danh sách màn hình

| Màn | Khung | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay | K1 (thanh ngày) | Tab | Ghi, Cảnh báo, Chi tiết chất, Lần uống hôm nay, Ghi nước |
| Ghi món | K2, tìm tại chỗ | Bảng Ghi | Khẩu phần, Nhập theo nhãn |
| Chọn vi chất, đổi hoạt động khi sửa buổi tập | K7 | Nhập theo nhãn, Ghi một lần, Sửa buổi tập | Màn gọi |
| Chọn ngày | K8 | Thanh ngày, Sửa món | Màn gọi |
| Uống sớm | K4 | Hôm nay, Lần uống hôm nay | Ghi |
| Chi tiết sản phẩm ("Sản phẩm") | K2 | Bổ sung | Hộp, Đặt lịch, Ghi lần uống, Sửa thông tin, Xác nhận thành phần |
| Bảng Ghi | K4 | Nút nổi | 4 luồng ghi |
| Nhật ký | K1 (thanh ngày) | Tab | Sửa từng loại |
| Khẩu phần | K3 | Ghi món | Đóng, thông báo |
| Nhập theo nhãn | K3 | Ghi món | Đóng, thông báo |
| Sửa món | K3 | Nhật ký | Đóng |
| Ghi nước, Sửa lần uống nước | K3 | Bảng Ghi, thẻ nước, Nhật ký | Đóng |
| Thêm, Sửa buổi tập | K3 | Bảng Ghi, Nhật ký | Đóng |
| Chi tiết chất | K2 | Hôm nay, Cảnh báo | Nguồn |
| Cảnh báo hôm nay | K4 | Chuông, thẻ cảnh báo | Chi tiết chất |
| Cảnh báo sau khi ghi | K4 | Sau khi ghi | Sửa, Thêm hộp |
| Ghi bổ sung (chọn sản phẩm) | K2 | Bảng Ghi | Ghi lần uống |
| Ghi, Sửa lần uống | K3 | Sản phẩm, Ghi bổ sung, Nhật ký | Đóng |
| Lần uống hôm nay | K2 | Hôm nay, Bổ sung | Sửa lần uống |
| Đến giờ uống | K4 | Thông báo | Ghi |
| Bổ sung | K1 | Tab | Sản phẩm, Lần uống hôm nay, Thêm sản phẩm |
| Hộp | K2 | Sản phẩm | Thêm, Sửa hộp |
| Thêm, Sửa hộp | K3 (thay hộp thoại) | Hộp | Đóng |
| Đặt lịch | K3 | Sản phẩm | Đóng |
| Thêm sản phẩm (quét, chụp) | K2 | Bổ sung | Tìm DSLD, Xác nhận thành phần |
| Tìm trong thư viện | K7 | Thêm sản phẩm | Xác nhận thành phần |
| Xác nhận thành phần | K2 | Thêm sản phẩm, Tìm, Sản phẩm | Thông tin sản phẩm (sản phẩm mới) |
| Sản phẩm mới, Sửa sản phẩm | K3 | Xác nhận thành phần, Sản phẩm | Đóng, lưu |
| Sửa dòng thành phần | K3 (thay bảng đáy, nút "Xác nhận") | Xác nhận thành phần | Đóng |
| Tôi | K1 | Tab | Các mục |
| Hồ sơ | K3 | Tôi | Đóng |
| Giờ trong ngày | K3 | Tôi | Đóng |
| Nhắc giờ, Hiển thị, Quyền riêng tư, Nguồn số liệu, Chính sách | K2 | Tôi | |
| Sao lưu và khôi phục | K2 | Tôi, thẻ nhắc | 4 màn dưới |
| Tạo tệp sao lưu, Sao lưu lên Drive | K3 (nút chữ "Tạo tệp", "Tải lên") | Sao lưu | Đóng |
| Khôi phục từ tệp, từ Drive | K3 (nút chữ "Khôi phục") | Sao lưu, Chào mừng | Đóng |
| Đồng ý Google Drive | K2 | Sao lưu | Đăng nhập |
| Chào mừng, Điều kiện, Chưa hỗ trợ, Đồng ý, Hồ sơ cơ thể | Khung từng bước (K2 + nút đáy) | Mở lần đầu | Hôm nay |
| Trạng thái dữ liệu | K2 | Mở app lỗi dữ liệu | Khôi phục, Bắt đầu lại |

## Wireframe

Ký hiệu: `[Nút]` Filled; `(Nút)` tonal; `{Nút}` viền; `‹Nút›` chữ (biểu tượng ghi trước chữ là biểu tượng đầu nút); `┌┐` thẻ viền; `╔╗` thẻ tô; `▸` dòng chạm được; `⊕` chạm là ghi ngay.

### Hôm nay

```
┌────────────────────────────────────┐
│ ‹      Hôm nay, 3/12 ▾      ›  🔔¹ │ thanh ngày; ▾: chạm mở chọn ngày
├────────────────────────────────────┤
│ ┌ ⚠ Vượt giới hạn an toàn ───────┐ │ NoticeCard cảnh báo
│ │ Magie                   600 mg │ │
│ │ Giới hạn 350 mg · vượt 250 mg  │ │
│ │ Chỉ tính từ thuốc, TPBS        │ │ (chữ như nay)
│ │ Xem lại liều bổ sung; hỏi bác  │ │
│ │ sĩ hoặc dược sĩ …              │ │
│ │               ‹Xem chi tiết ›› │ │
│ └────────────────────────────────┘ │
│ ╔ Lần uống 21:30               ▸ ╗ │ secondaryContainer
│ ║ Magie 250 mg (giả lập)         ║ │
│ ║ [        ✓✓ Đã uống          ] ║ │ trong khung giờ
│ ╚════════════════════════════════╝ │ ngoài khung giờ: xem dưới wireframe
│ ┌ 💧 Nước uống                 ▸ ┐ │
│ │ Đã uống 830 ml                 │ │
│ │ Tham chiếu tổng nước: 3,7 L…   │ │
│ └────────────────────────────────┘ │
│ ┌ Năng lượng ────────────────────┐ │
│ │      (vòng) 2906 kcal đã nạp   │ │ mục tiêu chỉ ghi ở dòng dưới; ẩn số calo: bỏ vòng và hai số, còn đạm, béo, carb
│ │ Mục tiêu calo      2971 kcal   │ │
│ │ Tiêu hao khi tập     0 kcal    │ │
│ │ ■ Đạm   21%  10–35%  ✓         │ │ mỗi chất một dòng,
│ │ ■ Béo   45%  20–35%  ↑ Cao hơn │ │ tên không bẻ (E2)
│ │ ■ Carb  34%  45–65%  ↓ Thấp hơn│ │
│ └────────────────────────────────┘ │
│ ┌ ⚠ Đường bổ sung      22,9 g ───┐ │ cảnh báo khi vượt 10 g/bữa
│ └────────────────────────────────┘ │
│ Vitamin và khoáng chất             │ titleSmall
│ [✓Tất cả] [Có bổ sung] [Dưới mức…] │ FilterChip, cuộn ngang
│ ● Thực phẩm  ● Bổ sung             │
│ Vitamin A     1331/900 µg · 148% ▸ │ danh sách trải ngang
│ ▮▮▮▮▮▮▮▯▯▯▯▯▯▯▯▯│▯▯▯              │ ▸ giữa dòng, mở Chi tiết chất
│ Vitamin C       252/90 mg · 280% ▸ │
│ …                                  │
│ Chất xơ (ước tính) 25,1/38 g · 66% ▸│
│ ┌ Bạn có biết ───────────────────┐ │
│ │ …            ‹Xem nguồn› ‹Ẩn›  │ │
│ └────────────────────────────────┘ │
│ ┌ Chưa sao lưu nhật ký ──────────┐ │ khi cần nhắc (như nay)
│ │              ‹Để sau› ‹Sao lưu›│ │
│ └────────────────────────────────┘ │
│ Số liệu chỉ để tham khảo, …        │
│                          ╭ ＋ Ghi ╮│ Extended FAB, thu khi cuộn
├────────────────────────────────────┤
│  ◉Hôm nay  Nhật ký  Bổ sung  Tôi   │
└────────────────────────────────────┘
```

Thẻ lần uống kế tiếp ngoài khung giờ (chủ dự án yêu cầu 04/12/2026) chỉ còn một dòng, nút thay mũi tên ở đuôi; từ 05/12/2026 là nút viền, để không trông như chữ trên thẻ. Cũng từ 05/12/2026, "Đã uống" chỉ hiện từ đúng giờ uống và "Uống sớm?" chỉ trong 1 giờ trước đó ([next-dose-card](next-dose-card.md)):

```
│ ╔ 💊 Lần uống 21:30    {Uống sớm?} ╗ │ quá giờ: {Đánh dấu}
│ ║    Magie 250 mg (giả lập)        ║ │ chạm cả hàng hay nút: Lần uống hôm nay
│ ╚══════════════════════════════════╝ │
```

Viền phải của nút cách mép thẻ 16, như nút "Đã uống". Giờ uống không nằm trọn một dòng, hoặc tên sản phẩm quá hai dòng cạnh nút (chữ lớn, màn hẹp, tên dài): đuôi dòng là ▸, nút xuống dưới, viền trái thẳng lề chữ.

Ngày chưa có gì: không có thẻ riêng, các thẻ số liệu hiện như mọi ngày, ghi bằng nút `＋ Ghi` (chủ dự án bỏ thẻ "Chưa có mục nào hôm nay" 09/12/2026 vì ít ý nghĩa).

### Ghi món

```
┌────────────────────────────────────┐
│ ←  Ghi món                         │ ngày khác: "Ghi món · 1/12"
├────────────────────────────────────┤
│ [✓Sáng] [Trưa] [Tối] [Phụ]         │ FilterChip chọn một (E3)
│ ╭ 🔍 Tìm món                      ╮│ SearchBar, chạm mở màn tìm
│ Gần đây                            │ titleSmall
│ ⊕ Phở bò · 1 Bát [ước tính] 354 kcal│ chạm: ghi ngay (một chạm)
│ ⊕ Cơm gà · 1 Đĩa [ước tính] 514 kcal│
│ Món bạn đã lưu                     │
│ Cháo yến mạch · 100 g [tự nhập] ⋮ ▸│ ⋮: menu "Bỏ lưu món này"; chạm: Khẩu phần
│ ────────────────────────────────── │
│ Không thấy món?                    │
│ ✎ Nhập theo nhãn                 ▸ │
└────────────────────────────────────┘
```

Chưa có gì: "Gõ tên món để tìm trong thư viện hoặc tự nhập từ nhãn." Thư viện hỏng: `NoticeCard` cảnh báo trên ô tìm.

Tìm món ngay trên màn Ghi món (từ 19/12/2026, wireframe ở [bot-thao-tac-thua](bot-thao-tac-thua.md#ghi-món-đang-gõ-có-kết-quả)): gõ chữ thì danh sách thay bằng kết quả, hàng chọn bữa và ô tìm đứng yên.

Đang tìm: vòng quay mảnh dưới ô tìm sau 200 ms.

### Sản phẩm

```
┌────────────────────────────────────┐
│ ←  Sản phẩm                        │
├────────────────────────────────────┤
│ Magie 250 mg (giả lập)             │ headlineSmall, xuống dòng được (D12)
│ 1 khẩu phần = 1 viên               │
│ Lịch                               │ lên đầu: cần để ý nhất (06/12/2026)
│ ⏰ Mỗi ngày 1 viên lúc 21:30     ▸ │
│ ＋ Thêm lịch                     ▸ │
│ Kho                                │
│ ▤ Còn 3 viên · HSD 06/2027       ▸ │ → Hộp
│    1 hộp · Chạm để xem / thêm hộp  │
│ Thành phần mỗi khẩu phần (1)     ⌄ │ thu gọn sẵn như hai mục nhãn, chạm để mở
│ Magie · nhãn 250 mg         250 mg │
│ Cách dùng trên nhãn              ⌄ │ chỉ có khi thư viện nhãn có
│ Thành phần khác (theo nhãn)      ⌄ │
│ Quản lý                            │ thay menu ⋮ (C4)
│ ✎ Sửa thông tin sản phẩm         ▸ │
│ ✎ Sửa thành phần                 ▸ │ dòng danh sách, không là nút chữ
│ 🗄 Lưu trữ sản phẩm                │ mở hộp thoại: không ▸
├────────────────────────────────────┤
│ [          Ghi lần uống          ] │ nút chính ghim đáy
└────────────────────────────────────┘
```

### Bảng Ghi

```
┌──────────── ▁▁ ───────────────────┐
│ Ghi cho hôm nay, 3/12             │ titleMedium
│ ┌ 🍴 Món ăn ┐ ┌ 💊 Bổ sung ┐      │ 4 Card.outlined, biểu tượng
│ └───────────┘ └────────────┘      │ trong vòng tròn màu như nay
│ ┌ 💧 Nước   ┐ ┌ 🏃 Buổi tập┐      │
│ └───────────┘ └────────────┘      │
└───────────────────────────────────┘
```

### Nhật ký

```
┌────────────────────────────────────┐
│ ‹       Hôm nay, 3/12           ›  │ thanh ngày
├────────────────────────────────────┤
│ [✓Tất cả][Món ăn][Bổ sung][Nước]… ⇅│ FilterChip cuộn ngang; ⇅ xếp theo giờ
│ Chạm vào mục để sửa; vuốt sang trái… │ bodySmall
│ Bữa sáng                           │ titleSmall (bỏ tiêu đề "Món ăn" lớn)
│ 🍴 Đậu phụ sốt cà chua [ước tính]  │
│    2 Phần                07:16 363 │ dưới tiêu đề bữa không lặp bữa; vuốt trái: xóa, có Hoàn tác
│ 🍴 Thịt heo xay (sống)   07:23 513 │
│ Bữa trưa                           │
│ …                                  │
│ Bổ sung / Nước 830 ml (3 lần) / …  │ nhóm khác như nay
│                          ╭ ＋ Ghi ╮│
├────────────────────────────────────┤
│  Hôm nay  ◉Nhật ký  Bổ sung  Tôi   │
└────────────────────────────────────┘
```

### Khẩu phần (K3)

```
┌────────────────────────────────────┐
│ ✕  Khẩu phần                  Lưu  │
├────────────────────────────────────┤
│ ╔ Khoảng 354 kcal ═══════════════╗ │ surfaceContainerHighest, luôn
│ ║ Đạm 21,8 g · Béo 8 g · Carb 46 ║ │ ở đầu; ẩn calo: bỏ dòng kcal
│ ║ Chất xơ, đường (nếu có)        ║ │
│ ╚════════════════════════════════╝ │
│ Phở bò [ước tính]                  │ headlineSmall
│ Vietnamese beef noodle soup…       │
│ Khẩu phần                          │
│ [✓Bát vừa] [Bát lớn] [Gram]        │ FilterChip; nhãn dài → nút tròn
│ ( − ) ┌ Số lượng      1 ┐ ( ＋ )   │
│       └ = 550 g ────────┘          │ helperText
│ ┌ ⓘ Chưa rõ đường bổ sung … ─────┐ │ NoticeCard thông tin
│ └────────────────────────────────┘ │
└────────────────────────────────────┘
```

### Sửa món (K3)

```
┌────────────────────────────────────┐
│ ✕  Sửa món                    Lưu  │
├────────────────────────────────────┤
│ Đậu phụ sốt cà chua [ước tính]     │ headlineSmall
│ Khẩu phần                          │
│ [✓Phần] [Gram]                     │
│ ( − ) ┌ Số lượng 2   phần ┐ ( ＋ ) │
│ Khoảng 363 kcal                    │ ẩn calo: bỏ
│ Bữa                                │
│ [✓Sáng] [Trưa] [Tối] [Phụ]         │
│ 📅 Ngày                 Hôm nay  ▸ │ mở Chọn ngày (K8)
│ ⏰ Giờ                    07:16  ▸ │
│ 🗑 Xóa khỏi nhật ký                 │ dòng màu lỗi; xóa ngay, có Hoàn tác
└────────────────────────────────────┘
```

### Nhập theo nhãn (K3)

```
┌────────────────────────────────────┐
│ ✕  Nhập theo nhãn             Lưu  │
├────────────────────────────────────┤
│ ┌ Tên món ───────────────────────┐ │
│ [✓Sáng] [Trưa] [Tối] [Phụ]         │
│ Số trên nhãn tính cho              │
│ ┌ Lượng   100 ┐  ┌ Đơn vị  g ▾ ┐   │ DropdownMenu
│ ┌ Bạn đã dùng             100 g ┐  │
│ ┌ Năng lượng                kcal┐  │
│ ┌ Đạm                          g┐  │
│ … béo, carb, chất xơ, đường, natri │ đơn vị ở đuôi
│ Vi chất khác trên nhãn             │
│ ‹＋ Thêm vi chất›                   │ mở màn chọn chất (K7)
│ ☐ Lưu để dùng lại                  │
└────────────────────────────────────┘
```

Số cao bất thường: hộp thoại "Kiểm tra lại đơn vị" (bảng Hộp thoại).

### Ghi nước, Sửa lần uống nước (K3)

```
┌────────────────────────────────────┐
│ ✕  Ghi nước                   Lưu  │
├────────────────────────────────────┤
│ Chọn nhanh                         │
│ [100 ml] [150 ml] [✓200 ml]        │ FilterChip chọn một
│ ┌ Số khác                    ml ┐  │ gõ số thì bỏ chọn thẻ
│ ⏰ Giờ                    20:01  ▸ │
│ 🗑 Xóa khỏi nhật ký                 │ chỉ khi sửa; dòng màu lỗi
└────────────────────────────────────┘
```

Ba mức theo một lần uống, vừa một hàng cả trên máy hẹp 320 dp; chưa ghi lần nào thì chọn sẵn 200 ml (chủ dự án yêu cầu 05/12/2026; trước là 150/250/500 ml, chọn sẵn 250 ml).

### Thêm, Sửa buổi tập (K3)

```
┌────────────────────────────────────┐
│ ✕  Thêm buổi tập              Lưu  │
├────────────────────────────────────┤
│ ┌ Thời lượng              phút ┐   │ ghim: không cuộn theo danh sách
│ ╭ 🔍 Tìm hoạt động                ╮│ ghim, chạm mở màn tìm (K7)
│ Đi bộ nhanh: MET 4,8, ~158 kcal    │ ghim; khi đã chọn; ẩn calo thì bỏ
│ ◉ Đi bộ nhanh (5,6–6,3 km/h)    👣 │ RadioListTile (chạm thẳng, 1 chạm)
│      MET 4,8                       │
│ ○ Đi bộ rất nhanh …             👣 │
│ …                                  │
│ 🗑 Xóa khỏi nhật ký                 │ chỉ khi sửa; dòng màu lỗi
└────────────────────────────────────┘
```

Bấm Lưu khi chưa chọn: dòng lỗi "Chọn một hoạt động." trên danh sách (trong phần ghim). Phút trống hay 0: lỗi dưới ô.

Phần ghim (chủ dự án yêu cầu 04/12/2026): ngày đang ghi (khi không phải hôm nay), ô Thời lượng, ô tìm, dòng calo và dòng lỗi đứng dưới thanh tiêu đề; chỉ danh sách cuộn. Danh sách đã cuộn thì phần ghim đổi nền cùng thanh tiêu đề (trạng thái "scrolled under" của M3). Chỗ thấp (bàn phím mở, chữ 200%) thì phần ghim tự cuộn trong nó, không tràn.

### Chi tiết chất

```
┌────────────────────────────────────┐
│ ←  Chi tiết chất                   │
├────────────────────────────────────┤
│ Vitamin C                          │ headlineSmall (tên dài được
│                                    │ xuống dòng)
│ (   Hôm nay    |     7 ngày     )  │ SegmentedButton
│ ┌ Tổng mọi nguồn: 257 mg ────────┐ │
│ │ 286% mức khuyến nghị 90 mg     │ │
│ │ ▮▮▮▮▮▮▮▮▮▯▯▯▯                  │ │
│ │ ● Thực phẩm 167  ● Bổ sung 90  │ │
│ │ Tính vào giới hạn an toàn      │ │
│ │ 257 / 2000 mg · …              │ │
│ └────────────────────────────────┘ │
│ Đóng góp hôm nay                   │
│ Cam vàng tươi · 1 cup      97,5 mg │ danh sách trải ngang
│    thực phẩm                       │
│ …  Nguồn, mức tham khảo như nay    │
│ 📖 Nguồn số liệu                  ▸ │ dòng, thay nút chữ "Nguồn số liệu ›"
└────────────────────────────────────┘
```

7 ngày: biểu đồ và danh sách ngày như nay; vạch giới hạn dùng màu cảnh báo mới.

Ngày đang xem khác hôm nay (chủ dự án yêu cầu 04/12/2026): ô thứ nhất ghi "Hôm qua" hoặc "21/11"; tiêu đề nhóm là "Đóng góp hôm qua, 3/12" hoặc "Đóng góp 21/11" (năm khác thì kèm năm); ở 7 ngày là "7 ngày đến …".

### Cảnh báo hôm nay (K4)

```
┌──────────── ▁▁ ───────────────────┐
│ Cảnh báo hôm nay ‹✓✓ Đánh dấu đã đọc›│ không vừa một hàng: nút xuống dưới, căn phải
│ ⚠ Vượt giới hạn an toàn (2)       │
│ ╔(⚠) Magie              600 mg   ╗│ thẻ tô cảnh báo, dòng danh sách
│ ║    Vượt 250 mg (71%)         ▸ ║│ biểu tượng tròn và ▸ canh giữa dòng
│ ║    Giới hạn 350 mg             ║│
│ ║    Chỉ tính từ thuốc, TPBS     ║│
│ ╚════════════════════════════════╝│
│ ╔(⚠) Canxi             2900 mg   ╗│
│ ║    Vượt 400 mg (16%)         ▸ ║│
│ ║    Giới hạn 2500 mg            ║│
│ ║    Tất cả từ món ăn            ║│
│ ║    Lượng này đến từ món ăn …   ║│ phần chân, thẳng lề chữ, rộng hết thẻ
│ ╚════════════════════════════════╝│
│ Xem lại liều bổ sung; hỏi bác sĩ… │ khi có phần từ bổ sung
└───────────────────────────────────┘
```

Dòng đầu mỗi chất là tên và lượng đã nạp (chữ lớn thì xuống hai dòng); phần vượt có dòng riêng màu đỏ (chủ dự án yêu cầu cân lại bố cục, 04/12/2026). Chạm cả thẻ mở Chi tiết chất.

Mục "Lưu ý lịch hôm nay" chỉ hiện khi có lưu ý (rà soát UX 04/12/2026).

### Cảnh báo sau khi ghi (K4)

Chỉ khi lần ghi làm **vượt giới hạn mới** (như nay). Cảnh báo lên đầu để thấy ngay cả khi bảng mở nửa màn.

```
┌──────────── ▁▁ ───────────────────┐
│ ┌ ⚠ Magie vượt giới hạn an toàn ─┐│ NoticeCard cảnh báo (thay nền đỏ)
│ │ 600 / 350 mg · vượt 250 (71%)  ││
│ │ Chỉ tính từ thuốc, TPBS        ││
│ │ Hỏi bác sĩ hoặc dược sĩ …      ││
│ └────────────────────────────────┘│
│ Đã ghi Magie 250 mg      ‹✎ Sửa›  │
│ 📦 Kho đã hết      ‹＋ Thêm hộp›   │ khi hết kho
│ [           Đã hiểu             ] │ ghim đáy bảng
│         ‹Hoàn tác lần ghi›        │
└───────────────────────────────────┘
```

Không vượt mới: thông báo nhỏ (K6), tối đa ba dòng, mỗi chất vượt chỉ một dòng, chỉ chất lần ghi này góp vào (sửa E6).

### Ghi bổ sung: chọn sản phẩm

```
┌────────────────────────────────────┐
│ ←  Ghi bổ sung                     │
├────────────────────────────────────┤
│ Chọn sản phẩm                      │
│ Đa vitamin (giả lập)      (＋ Ghi) │ ghi nhanh như nay; chạm dòng:
│   Còn 60 viên                      │ mở Ghi lần uống
│ Magie 250 mg (giả lập)    (＋ Ghi) │
│ ────────────────────────────────── │
│ ✎ Ghi một lần (không lưu tủ)     ▸ │
└────────────────────────────────────┘
```

Nút tonal lặp trên từng dòng được phép (không phải Filled).

### Ghi, Sửa lần uống (K3)

```
┌────────────────────────────────────┐
│ ✕  Ghi lần uống               Lưu  │ sửa: "Sửa lần uống"
├────────────────────────────────────┤
│ Vitamin D3 1000 IU (giả lập)       │ headlineSmall
│ ⏰ Giờ uống               20:02  ▸ │
│ ┌ Số khẩu phần               1 ┐   │ bỏ nhãn dài (E4)
│   1 khẩu phần = 1 viên nang mềm    │ helperText
│ ┌ ⚠ Sau lần này sẽ vượt giới hạn ┐ │ NoticeCard cảnh báo, khi cần
│ │ Magie 850 / 350 mg (vượt 143%) │ │
│ └────────────────────────────────┘ │
│ 🗑 Xóa khỏi nhật ký                 │ chỉ khi sửa; dòng màu lỗi
└────────────────────────────────────┘
```

Một nút "Lưu" duy nhất (hết trùng). Ghi một lần: thêm ô tên và dòng thành phần như nay.

### Lần uống hôm nay

```
┌────────────────────────────────────┐
│ ←  Lần uống hôm nay                │
├────────────────────────────────────┤
│ 07:00  Vitamin D3 · 1 viên nang  ▸ │ dòng thời gian
│  (✓)   Đã uống 07:12               │
│   │    Đa vitamin · 1 viên       ▸ │ cùng giờ: chung một dấu
│   │    Đã uống 07:13               │
│ 08:00  Magie 250 mg · 1 viên       │
│  (⏰)   ( Đã uống )  ‹⏭ Bỏ qua›     │
│   │                                │
│ 12:30  Canxi 500 · 1 viên          │
│  (−)   Đã bỏ qua                   │
│   │    ‹↩ Hủy bỏ qua›              │
│ 21:30  Canxi 500 · 1 viên          │
│  (○)   ‹⏰ Uống sớm?›  ‹⏭ Bỏ qua›   │
└────────────────────────────────────┘
```

**Dòng thời gian** (chủ dự án yêu cầu giữ, 04/12/2026; M3 không có thành phần này nên tự dựng bằng màu và chữ M3):

- Cột trái: giờ (`titleSmall`, chữ số rộng bằng nhau, cột rộng theo cỡ chữ hệ thống), dấu trạng thái 20 dp, đường nối liền xuống giờ sau. Giờ ngang với tên đầu tiên của giờ đó, dấu ngang dòng phụ: cụm hai thứ cao bằng hai dòng chữ nên nằm giữa dòng danh sách (chủ dự án yêu cầu 04/12/2026).
- Dấu mỗi giờ: ✓ nền màu "trong khoảng" khi đã uống hết; đồng hồ nền `primaryContainer` khi có lần đến giờ hoặc quá giờ chưa đánh dấu; vòng viền khi còn lần chưa tới giờ; − nền xám khi đã đánh dấu hết nhưng có lần bỏ qua.
- Dấu chỉ để nhìn, không chạm được; trình đọc màn hình bỏ qua vì trạng thái từng lần đã có chữ hoặc nút.
- Bên phải: dòng danh sách M3, không biểu tượng đầu dòng, không khung thẻ.

Nút theo trạng thái (lặp trên nhiều dòng nên không dùng Filled): trong khung giờ `(Đã uống)` · `‹⏭ Bỏ qua›`; quá giờ `(Đánh dấu)` · `‹⏭ Bỏ qua›`; chưa tới giờ `‹⏰ Uống sớm?›` · `‹⏭ Bỏ qua›`; đã bỏ qua: "Đã bỏ qua" · `‹↩ Hủy bỏ qua›`; đã uống: "Đã uống {giờ}", chạm để sửa.

### Uống sớm (K4)

```
┌──────────── ▁▁ ───────────────────┐
│ Uống sớm                          │ titleLarge của bảng
│ Ghi cho lần 21:30 theo lịch hay   │
│ lần uống thêm?                    │
│ ⏰ Lần 21:30 theo lịch            │ một chạm là ghi
│ ＋ Lần uống thêm                   │
└───────────────────────────────────┘
```

Hai dòng không có ▸: chạm là ghi ngay, không mở màn nào (chủ dự án 04/12/2026). Đóng bảng (vuốt, chạm ngoài, Quay lại) thì không ghi gì.

### Chọn ngày (K8)

```
┌────────────────────────────────────┐
│ ✕                             Lưu  │
│ Chọn ngày                          │ labelLarge
│ Thứ Tư, 3/12                    ✎  │ headlineLarge; ✎ đổi sang gõ
├────────────────────────────────────┤
│  ‹  tháng 12/2026  ›               │ CalendarDatePicker
│  T2 T3 T4 T5 T6 T7 CN              │
│   …                                │
└────────────────────────────────────┘
```

Gõ ngày: ô `dd/mm/yyyy`, lỗi dưới ô khi sai hoặc ngoài khoảng. Ngày được chọn tối đa hôm nay (như nay).

### Đến giờ uống (K4)

```
┌──────────── ▁▁ ───────────────────┐
│ Đến giờ uống · 20:00              │
│ ☑ Magie 250 mg                    │ CheckboxListTile
│     1 viên                        │
│ ⏰ Giờ uống             21:23   ▸ │ thay nút viền
│ [        Ghi đã chọn (1)        ] │
│             ‹Để sau›              │
└───────────────────────────────────┘
```

### Bổ sung

```
┌────────────────────────────────────┐
│ Bổ sung                            │ titleLarge
├────────────────────────────────────┤
│ ┌ ⏰ Lần uống hôm nay           ▸ ┐│ MỘT thẻ Card.outlined thay hai thẻ (06/12/2026)
│ │ Đã uống 4/6 lần                ││ số lần đã uống / số lần theo lịch (không tính lần bỏ qua)
│ │ ⚠ Lịch vượt giới hạn: Kẽm…     ││ chỉ khi có chất vượt, một dòng cắt "…"
│ │ (✓08:00)(✓10:00)(⏰12:00)(21:00)││ mỗi giờ một thẻ nhỏ, có trạng thái
│ │────────────────────────────────││
│ │ ▤ Thời gian biểu uống         ▸ ││ hàng dưới mở Thời gian biểu
│ └────────────────────────────────┘│
│ Kho                                │
│ ┌ Vitamin C 1000 mg  Kho đã hết ▸ ┐│ mỗi sản phẩm một Card.outlined,
│ │ ▮▯▯▯▯▯▯▯  [Sắp hết] [HSD 06/27] ││ cách nhau 8, cùng kiểu hai thẻ trên
│ └────────────────────────────────┘│ (06/12/2026: dòng trải ngang sát nhau
│ ┌ Magie 250 mg      Còn 3 viên  ▸ ┐│ không thấy ranh giữa các sản phẩm)
│ └────────────────────────────────┘│
│ …                                  │
│                 ╭ ＋ Thêm sản phẩm╮│
├────────────────────────────────────┤
│  Hôm nay  Nhật ký  ◉Bổ sung  Tôi   │
└────────────────────────────────────┘
```

Thẻ lịch uống (06/12/2026, chủ dự án chọn "kiểu 3", một thẻ thay hai thẻ "Lần uống hôm nay" và "Thời gian biểu uống"): hàng trên mở Lần uống hôm nay, hàng dưới mở Thời gian biểu uống, ngăn bằng đường kẻ mảnh. Hàng trên có: "Đã uống {n}/{m} lần" (không tính lần đã bỏ qua; ẩn khi chưa có lịch hôm nay; chưa có lịch thì ghi "Chưa có lịch uống…"), dòng cảnh báo vượt giới hạn (khi có), rồi các **giờ uống hôm nay dạng thẻ nhỏ**, mỗi giờ một thẻ, lịch không giờ cố định gom thành "Trong ngày" ở cuối.

Trạng thái từng giờ (cùng ý với dấu ở Lần uống hôm nay): ✓ nền xanh = đã uống hết; ⏰ nền màu chính = đã tới giờ, còn lần chưa đánh dấu; vòng viền không nền = chưa tới giờ; — nền xám = đã đánh dấu hết nhưng có lần bỏ qua. Thẻ nhỏ không bấm được (chạm rơi xuống hàng); mỗi thẻ có tên đọc "{giờ}, {trạng thái}". Giờ nhiều thì thẻ nhỏ xuống dòng. Hàng dưới chỉ ghi thêm khi có sản phẩm đang tạm dừng hoặc chưa có thời gian biểu; các giờ theo thứ chưa tới và giờ của ngày khác xem ở màn Thời gian biểu uống.

Nhãn "Lịch vượt giới hạn" bỏ khỏi từng thẻ sản phẩm (chủ dự án góp ý 06/12/2026: lặp lại, thừa). Thay bằng **một dòng đầu** trong thẻ "Lần uống hôm nay": "⚠ Lịch vượt giới hạn: {các chất}", một dòng, cắt "…" khi dài; chỉ hiện khi cộng lịch uống hôm nay của mọi sản phẩm (không tính thức ăn) làm ít nhất một chất vượt giới hạn an toàn; chất vượt nhiều nhất đứng trước. Khác chuông ở Hôm nay: chuông tính lượng đã ghi, dòng này tính theo lịch trước khi uống.

Chi tiết vượt giới hạn (06/12/2026, chủ dự án yêu cầu; cách bày đổi theo [ul-card-unify](ul-card-unify.md) 16/12/2026: khung tóm tắt như Hôm nay, mỗi chất một dòng chạm được, chữ "Giới hạn … /ngày · vượt … (…%)"): ngay đầu nội dung màn **Lần uống hôm nay** có thẻ cảnh báo "Lịch hôm nay vượt giới hạn an toàn"; mỗi chất vượt hai dòng: "{chất} theo lịch: {lượng}/ngày" (đậm vừa) và "Giới hạn: {ul} {đơn vị}/ngày · Vượt: {mức} {đơn vị} ({%}%)". Chạm thẻ mở bảng đầy đủ (phạm vi, lời nhắc hỏi bác sĩ). Không có chất vượt thì không có thẻ. **Màn Thời gian biểu uống không có thẻ này** (chủ dự án chọn cùng ngày; trước đó có thẻ chỉ ghi tên chất, đã bỏ); lúc lưu một lịch vẫn có bảng cảnh báo.

Thẻ sản phẩm ở Kho: dòng "Đủ đến hết …" và các nhãn (Sắp hết, HSD…) **chung một dòng**; không đủ chỗ thì nhãn xuống dòng dưới (chủ dự án góp ý 06/12/2026).

Trống: `EmptyState` "Chưa có sản phẩm bổ sung nào." với `[Thêm sản phẩm]` (khi đó không hiện nút nổi).

### Hộp; Thêm, Sửa hộp

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ←  Hộp                       │   │ ✕  Thêm hộp             Lưu  │
├──────────────────────────────┤   ├──────────────────────────────┤
│ Magie 250 mg (giả lập)       │   │ Magie 250 mg (giả lập)       │
│ Còn hạn                      │   │ ┌ Số còn lại (viên) ───────┐ │
│ Còn 3 viên                 ▸ │   │ ┌ Hạn dùng (tùy chọn) ─────┐ │
│    HSD 06/2027               │   │   MM/YYYY                    │ helperText
│ Đã hết hạn                   │   │ 🗑 Xóa                        │ khi sửa; dòng màu lỗi
│ …                            │   │                              │
│              ╭ ＋ Thêm hộp ╮  │   │                              │
└──────────────────────────────┘   └──────────────────────────────┘
```

Trống: "Chưa có hộp nào." với `[Thêm hộp]`.

### Đặt lịch (K3)

```
┌────────────────────────────────────┐
│ ✕  Đặt lịch                   Lưu  │ sửa: "Sửa lịch"
├────────────────────────────────────┤
│ Magie 250 mg (giả lập)             │
│ ⏰ Giờ uống               07:00  ▸ │
│ (✓Sáng 07:00)(Trưa 12:00)(Tối 19:00)│ FilterChip: đúng giờ đang chọn thì đánh dấu
│ ┌ Số khẩu phần mỗi lần       1 ┐   │
│   1 khẩu phần = 1 viên             │
│ ┌ ⓘ lưu ý lịch, "Gợi ý: …" ──────┐ │ NoticeCard thông tin
│ └────────────────────────────────┘ │
│ 🗑 Xóa lịch này                     │ khi sửa; dòng màu lỗi
└────────────────────────────────────┘
```

Lịch mới: giờ mặc định là bữa chính đầu tiên chưa có lịch của sản phẩm; bữa nào cũng có thì bữa đầu (rà soát UX 04/12/2026, mục 26).

Bấm Lưu mà lịch vượt giới hạn: bảng cảnh báo (K4) với thẻ cảnh báo từng chất, `[Sửa lịch]` ghim đáy, `‹Vẫn lưu›`.

### Thêm sản phẩm, Tìm trong thư viện

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ←  Thêm sản phẩm             │   │ ←  Tên sản phẩm, mã vạch   ✕ │
├──────────────────────────────┤   ├──────────────────────────────┤
│ ( 🔍 Tên sản phẩm, mã vạch ) │   │ (màn tìm thư viện, K7)       │
│ [ ▤ Quét mã vạch ]           │   │ Vitamin D3 + K2            ▸ │
│ Cách khác                    │   │   Sports Research · 1 Softgel│
│ 📷 Chụp ảnh nhãn…          ▸ │   │ …                            │
│ 🖼 Chọn ảnh từ thư viện     ▸ │   │ 📷 Không thấy sản phẩm? …  ▸ │
│ ✎ Nhập tay từng dòng        ▸ │   │                              │
└──────────────────────────────┘   └──────────────────────────────┘
```

Ô tìm trên đầu thay dòng "Tìm theo tên sản phẩm"; gõ 8–14 chữ số thì tra theo mã vạch. Đã chọn ảnh thì "Đọc N ảnh" là nút chính, "Quét mã vạch" thành nút tonal. Chọn phiên bản nhãn là bảng đáy. Xin quyền camera: giữ bố cục hiện có, đổi thành phần theo chuẩn.

Khung máy quét là một thẻ viền (chủ dự án yêu cầu 04/12/2026):

```
┌────────────────────────────────┐ Card.outlined
│▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓🔦│ nút đèn ở góc trên phải, ngoài khung ngắm
│▓┌────────────────────────────┐▓│ khung camera cao 208 dp
│▓│                            │▓│ khung ngắm rộng theo thẻ: chừa 16 dp
│▓└────────────────────────────┘▓│ hai bên, 56 dp trên và dưới
│▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓│
│  Đưa mã vạch vào khung để tìm  │ gợi ý trong cùng thẻ, canh giữa
│  sản phẩm đã lưu hoặc trong …  │
└────────────────────────────────┘
```

Khung tạm dừng: nền `surfaceContainerHighest` với biểu tượng mã vạch ở giữa. Lỗi quyền camera: giữ nội dung hiện có trên cùng nền đó (không lồng thêm thẻ). Thẻ kết quả màu lỗi (chụp ảnh bị từ chối quyền, tra mã lỗi): "Mở cài đặt", "Quét mã khác" là nút viền.

### Sản phẩm mới, Sửa sản phẩm (K3)

```
┌────────────────────────────────────┐
│ ✕  Sản phẩm mới               Lưu  │ trước đây nút "Lưu sản phẩm"
├────────────────────────────────────┤
│ ┌ Tên sản phẩm ─────────────────┐  │
│ ┌ Mã vạch (tùy chọn) ───────────┐  │
│ ┌ Đơn vị đếm            viên ▾ ┐   │
│ ┌ Số đơn vị mỗi khẩu phần    1 ┐   │
│ Hộp đang mở (tùy chọn)             │
│ ┌ Số còn lại ┐  ┌ Hạn dùng ┐       │
└────────────────────────────────────┘
```

Sản phẩm mới: màn này đến sau Xác nhận thành phần; ✕ về lại Xác nhận thành phần, các dòng còn nguyên; đã sửa ở màn này thì hỏi "Bỏ thay đổi?" trước (sửa 17/12/2026). Mở từ Sản phẩm thì tiêu đề là "Sửa sản phẩm".

### Xác nhận thành phần, Sửa dòng

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ←  Xác nhận thành phần       │   │ ✕  Sửa dòng        Xác nhận  │
├──────────────────────────────┤   ├──────────────────────────────┤
│ Điền sẵn từ thư viện…        │   │ ┌ ⚠ Danh sách có dòng khác ┐ │
│ ┌ ⚠ Còn 2 dòng cần kiểm… ──┐ │   │ ┌ Chất dinh dưỡng   Canxi ▾┐ │
│ ☐ Canxi · 400 mg       ✎  🗑  │   │ ┌ Lượng mỗi khẩu phần ┐┌mg ▾┐│
│     ⚠ Nhãn có hai dòng…      │   │ ┌ Dạng trên nhãn  … ▾ ─────┐ │
│ ☐ Magie · 100 mg       ✎  🗑  │   │                              │
│ ‹＋ Thêm dòng thành phần›     │   │                              │
├──────────────────────────────┤   │                              │
│ Đã xác nhận 0/3 dòng         │   │                              │
│ [         Tiếp tục         ] │   │                              │
└──────────────────────────────┘   └──────────────────────────────┘
```

Sửa dòng là K3, việc chính "Xác nhận" trên thanh; thiếu chất hay lượng thì lỗi dưới ô. "Tiếp tục" ghim đáy, bật khi đã xác nhận hết; dòng đếm phía trên nói rõ còn bao nhiêu.

Bo, vanadi (chủ dự án duyệt 05/12/2026) cũng có ô "Dạng trên nhãn": "Nguyên tố (elemental)" hoặc "Chưa rõ dạng (tính thận trọng)"; dòng chỉ ghi tên hợp chất chọn sẵn mục sau. Khi trong ngày có dòng như vậy, Chi tiết chất ghi dưới dòng tổng: "Có thành phần chỉ ghi tên hợp chất: app tính cả con số trên nhãn, lượng nguyên tố thật có thể thấp hơn."

### Tôi

```
┌────────────────────────────────────┐
│ Tôi                                │
├────────────────────────────────────┤
│ Hồ sơ và lịch sinh hoạt            │ titleSmall
│ 👤 Hồ sơ                         ▸ │
│     Nam · 35 tuổi · 167 cm · 66 kg │
│ ⏰ Giờ trong ngày                ▸ │
│ Nhắc giờ và hiển thị               │
│ 🔔 Nhắc giờ                      ▸ │
│ 👁 Hiển thị                       ▸ │
│ ◐ Giao diện                        │ Giao diện ra ngoài, chọn một chạm (06/12/2026)
│     Theo hệ thống                  │
│ ( ◐ auto | ☀ sáng | ☾ tối )        │ SegmentedButton ba nút chỉ có biểu tượng
│ Sao lưu                            │
│ ☁ Sao lưu và khôi phục           ▸ │
│     Lần gần nhất: 03/12 · Tệp      │ cần nhắc: chữ cảnh báo + biểu tượng
│ Thông tin                          │
│ 🛡 Quyền riêng tư                 ▸ │
│ 📖 Nguồn số liệu                 ▸ │
└────────────────────────────────────┘
```

Sửa 10/12/2026 (chủ dự án yêu cầu): đủ chỗ thì ba nút của dòng Giao diện nằm cùng dòng với tên, sát lề phải, mỗi nút đúng vùng chạm 48 dp; không còn dòng phụ "Theo hệ thống" vì nút đang chọn đã tô nền. Tên cách ba nút 8 dp để màn 320 dp vẫn vừa. Chữ lớn (tên không vừa một dòng cạnh ba nút) thì như wireframe trên.

```
│ ◐ Giao diện        ( ◐ | ☀ | ☾ ) │
```

### Hồ sơ, Giờ trong ngày (K3)

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ✕  Hồ sơ                Lưu  │   │ ✕  Giờ trong ngày       Lưu  │
├──────────────────────────────┤   ├──────────────────────────────┤
│ ┌ Tuổi                  35 ┐ │   │ Dùng để tự chọn bữa ăn và…   │
│ Giới tính sinh học           │   │ ⏰ Thức dậy          06:00 ✎ │
│ (   Nam    |     Nữ      )   │   │ ☑ Bữa sáng           07:00 ✎ │
│ ┌ Chiều cao             cm ┐ │   │ ☑ Bữa trưa           12:00 ✎ │
│ ┌ Cân nặng              kg ┐ │   │ ☑ Bữa tối            19:00 ✎ │
│ ┌ Mức vận động          ▾ ┐  │   │ ⏰ Đi ngủ            22:30 ✎ │
│ Đang dùng thuốc theo chỉ…?   │   │                              │
│ (   Có     |    Không    )   │   │                              │
└──────────────────────────────┘   └──────────────────────────────┘
```

Bữa bỏ chọn: giờ mờ, không bấm được (C3).

Dòng giờ: chạm mở bộ chọn giờ (hộp thoại, không phải màn khác) nên cuối dòng là bút chì ✎ thay mũi tên ▸ (chủ dự án góp ý 06/12/2026).

Giờ trong ngày mở từ Tôi: "Lưu" chỉ hiện khi đã đổi so với giờ đang lưu; lưu xong đóng màn, thông báo nhỏ "Đã lưu giờ trong ngày." Bước xác nhận lần đầu khi Đặt lịch luôn có "Tiếp tục" và không thông báo (chủ dự án yêu cầu 04/12/2026).

### Nhắc giờ, Hiển thị (K2)

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ←  Nhắc giờ                  │   │ ←  Hiển thị                  │
├──────────────────────────────┤   ├──────────────────────────────┤
│ Nhận thông báo khi tới giờ…  │   │ Ẩn số calo            [ ◯ ]  │
│ • Mặc định màn hình khóa…    │   │   App vẫn tính, chỉ không…   │
│ ☐ Tôi đồng ý bật thông báo…  │   │ Đơn vị vitamin D  ( µg | IU )│
│ [       Bật nhắc giờ       ] │   │ Thẻ ở màn Hôm nay            │
│                              │   │ Bạn có biết            [● ]  │
│                              │   │ Lần uống sắp tới       [● ]  │
└──────────────────────────────┘   └──────────────────────────────┘
```

Giao diện (06/12/2026, chủ dự án yêu cầu; đã chuyển từ Hiển thị ra tab Tôi cùng ngày): dòng "Giao diện" nằm ngay ở tab Tôi, dòng phụ là giá trị đang chọn, bên dưới là `SegmentedButton` ba nút chỉ có biểu tượng (theo hệ thống, sáng, tối; mỗi nút có tên cho trình đọc màn hình). Chọn một chạm đổi ngay cả app, lưu ở `ui_state` khóa `theme_mode` (`light`, `dark`; không có khóa là theo máy). Nút chỉ có biểu tượng để nhãn không xuống dòng ở chữ 200% (quy tắc `SegmentedButton`).

Nút "Bật nhắc giờ" khóa tới khi tích đồng ý (màn thường, không phải hộp thoại). Đã bật: hai công tắc "Thông báo nhắc giờ", "Hiện tên sản phẩm trên thông báo", cảnh báo quyền và giờ không chính xác như nay (NoticeCard cảnh báo; "Mở cài đặt", "Cho phép nhắc đúng giờ" là nút viền).

Đã bật (sắp xếp lại 06/12/2026, chủ dự án thấy lộn xộn): hai nhóm, ý nói lặp gom vào dòng phụ, cảnh báo nằm sát công tắc của nó.

```
┌──────────────────────────────┐
│ ←  Nhắc giờ                  │
├──────────────────────────────┤
│ Nhắc uống                    │ tiêu đề nhóm
│ Thông báo nhắc giờ    [ ─● ] │
│  Bấm "Đã uống" trên thông báo│
│  cần mở khóa máy trước khi ghi
│ Hiện tên sản phẩm…    [ ○─ ] │
│  Mặc định màn hình khóa chỉ  │
│  hiện "Đến giờ uống". Bật thì│
│  thêm tên, ví dụ "Vitamin C…"│
│ ┌ ⚠ Tên sản phẩm bổ sung sẽ ┐│ chỉ khi bật
│ └  hiển thị trên thông báo… ┘│
│ Khác                         │ tiêu đề nhóm
│ Báo khi sản phẩm sắp hết [●] │
│  Một thông báo chung lúc 9 giờ…
└──────────────────────────────┘
```

Chưa bật (màn xin đồng ý) giữ nguyên lời giới thiệu và ba gạch đầu dòng quyền riêng tư: đó là lời người dùng đọc trước khi đồng ý. Khi đã bật, ba ý này nằm ở dòng phụ: ý 1 và 2 dưới "Hiện tên sản phẩm" cùng cảnh báo, ý 3 dưới "Thông báo nhắc giờ".

### Quyền riêng tư, Nguồn số liệu, Chính sách (K2)

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ←  Quyền riêng tư            │   │ ←  Nguồn số liệu             │
├──────────────────────────────┤   ├──────────────────────────────┤
│ Đồng ý đã cho                │   │ Phiên bản gói dữ liệu: …     │
│ Xử lý dữ liệu sức khỏe       │   │ Quy tắc lịch uống (NIH ODS)  │ titleSmall
│    03/12/2026 12:53          │   │ Canxi hấp thu tốt nhất khi…  │ danh sách,
│ ⊘ Rút đồng ý   (màu lỗi)     │   │    Nguồn: … · Tra ngày …     │ mỗi mục một
│ Sao lưu đám mây              │   │    https://…                 │ vạch ngăn
│ Google Drive: chưa bật       │   │    Trích: "…"                │
│ Tài liệu                     │   │ ──────────                   │
│ 📄 Chính sách quyền riêng tư ▸│   │ …                            │
│ Dữ liệu của bạn              │   └──────────────────────────────┘
│ ⤓ Xuất dữ liệu               │
│ 🗑 Xóa toàn bộ dữ liệu       │ chữ màu lỗi
└──────────────────────────────┘
```

Rút đồng ý, Xuất dữ liệu và Xóa toàn bộ dữ liệu mở hộp thoại, không mở màn mới nên không có mũi tên ▸. Đường dẫn ở Nguồn số liệu chỉ để đọc, chép: màu chữ thường.

Chính sách quyền riêng tư: tiêu đề app bar "Chính sách riêng tư" (tên đầy đủ không vừa 360 dp, vẫn giữ ở đầu thân, headlineSmall); mục dùng titleMedium; nội dung không đổi.

### Sao lưu và khôi phục

```
┌────────────────────────────────────┐
│ ←  Sao lưu và khôi phục            │
├────────────────────────────────────┤
│ ┌────────────────────────────────┐ │ Card.outlined
│ │ (📱) Tệp mã hóa trên máy       │ │ biểu tượng trong vòng tròn
│ │ Xuất ra tệp .wwbackup để tự…   │ │
│ │ Lần gần nhất: 03/12/2026 13:54 │ │
│ │ [      Tạo tệp sao lưu       ] │ │
│ │ ( viền  Khôi phục từ tệp     ) │ │ OutlinedButton
│ └────────────────────────────────┘ │
│ ┌────────────────────────────────┐ │
│ │ (☁) Google Drive (tùy chọn)    │ │
│ │ Dữ liệu gửi lên thư mục ẩn…    │ │
│ │ (        Kết nối Drive       ) │ │ tonal
│ │ ( viền  Khôi phục từ Drive   ) │ │
│ └────────────────────────────────┘ │
└────────────────────────────────────┘
```

Hai nơi giữ bản sao, mỗi nơi một thẻ (chủ dự án yêu cầu 04/12/2026: thấy rõ phần trên máy và phần đám mây). Nút trong thẻ xếp dọc, trải hết bề ngang thẻ. Đã kết nối Drive: dòng "Tài khoản: … · Lần gần nhất: …", `(Sao lưu lên Drive)`, nút viền "Khôi phục từ Drive", `‹Ngắt kết nối›` (màu lỗi), đều trong thẻ Drive. Có bản trên Drive chờ xóa thì thẻ báo đó nằm trên hai thẻ.

### Tạo tệp, Sao lưu lên Drive, Khôi phục (K3)

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ ✕  Tạo tệp sao lưu   Tạo tệp │   │ ✕  Khôi phục        Khôi phục│
├──────────────────────────────┤   ├──────────────────────────────┤
│ ┌ ⓘ Khóa chỉ bạn giữ; … ───┐ │   │ Chọn tệp .wwbackup và nhập…  │
│ Cách bảo vệ                  │   │ (🗀 Chọn tệp sao lưu)         │
│ ◉ Mã khôi phục 24 ký tự      │   │ ┌ Mã khôi phục / mật khẩu 👁┐ │
│ ○ Tự đặt mật khẩu            │   │ ┌ ⓘ Khôi phục sẽ thay dữ ──┐ │
│ ┌ XXXX-XXXX-…       ‹Sao chép›│  │                              │
│ ☐ Tôi đã lưu mã này…         │   │                              │
└──────────────────────────────┘   └──────────────────────────────┘
```

- Nút chữ trên thanh luôn bấm được; thiếu điều kiện (chưa tích, chưa chọn tệp) thì báo lỗi ngay chỗ thiếu; lỗi chung khi tạo, tải, khôi phục thì hộp thoại.
- Đang mã hóa, tải lên, khôi phục: che thân bằng vòng quay và câu đang làm ("Đang mã hóa bản sao lưu..."), ✕ tắt.
- Sao lưu lên Drive: như cột trái, nút "Tải lên", thêm câu "Giữ tối đa 3 bản…". Khôi phục từ Drive: chưa đăng nhập hiện `[Đăng nhập Google]`; đã đăng nhập hiện danh sách bản (`RadioListTile`).
- Đồng ý Google Drive (K2): đoạn giải thích, ô đồng ý, `[Tiếp tục với Google]` ghim đáy.

### Thiết lập ban đầu, Trạng thái dữ liệu

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│                              │   │ ←              2/3           │
│ ◈ WholeWell                  │   │ ▬▬▬▬ ▬▬▬▬ ────               │
│ So lượng vi chất bạn nạp…    │   │ Dữ liệu sức khỏe của bạn     │ headlineSmall
│ ┌ 🛡 Chỉ để tham khảo… ────┐ │   │ App lưu tuổi, chiều cao…     │
│ │ 📱 Dữ liệu chỉ nằm…      │ │   │ • Lưu mã hóa trên máy này    │
│ │ 📶 Không cần mạng        │ │   │ 📄 Đọc đầy đủ              ▸ │
│ └──────────────────────────┘ │   │ 🛡 Chính sách riêng tư     ▸ │
│                              │   │ ☐ Tôi đồng ý cho app xử lý…  │
│ [          Bắt đầu         ] │   │ [   Đồng ý và tiếp tục     ] │
│ ‹Khôi phục dữ liệu›          │   │ ‹Không đồng ý›               │
└──────────────────────────────┘   └──────────────────────────────┘
```

- Điều kiện: ô Tuổi; hai câu Có/Không dùng `SegmentedButton` (thay hai thẻ rời); `[Tiếp tục]`.
- Hồ sơ cơ thể: giới tính `SegmentedButton`; ô cao, nặng; `DropdownMenu` mức vận động; `[Xong]`.
- Các bước giữ nút đáy (khung từng bước, không phải hộp thoại); nút khóa tới khi đủ điều kiện, đúng trạng thái "disabled" của M3.
- Chưa hỗ trợ: câu giải thích, `[Quay lại]`.
- Trạng thái dữ liệu: `ErrorState` với `[Khôi phục dữ liệu]` và `‹Bắt đầu lại›` (màu lỗi).

### Bảng đáy khác (K4)

| Bảng | Nội dung |
|---|---|
| Chọn nguồn khôi phục (Chào mừng, Trạng thái dữ liệu) | Tiêu đề "Khôi phục từ bản sao lưu"; hai dòng "Từ tệp trên máy (.wwbackup)", "Từ Google Drive" (thay hai nút) |
| Chi tiết đồng ý | "Thông tin xử lý dữ liệu sức khỏe" và nội dung; cuộn trong bảng |
| Chọn phiên bản nhãn (quét mã) | Tiêu đề, "Mã … có N bản ghi:", danh sách sản phẩm |
| Uống sớm | Như wireframe "Uống sớm" |
| Lịch vượt giới hạn | Thẻ cảnh báo từng chất (thay nền đỏ), dòng chế độ thận trọng nếu bật; `[Sửa lịch]` ghim đáy, `‹Vẫn lưu›` |

## Hộp thoại (K5)

Mọi nút trong hộp thoại là nút chữ; "(lỗi)" là chữ màu lỗi.

| Hộp thoại | Tiêu đề | Nút (trái → phải) |
|---|---|---|
| Bỏ thay đổi | Bỏ thay đổi? | Ở lại · Bỏ thay đổi (lỗi) |
| Lưu hỏng ở hộp thoại toàn màn hình | Chưa lưu được | Đóng |
| Bỏ lưu món | Bỏ lưu “{tên}” khỏi danh sách? | Hủy · Bỏ lưu |
| Lưu trữ sản phẩm | Lưu trữ sản phẩm? | Hủy · Lưu trữ |
| Kết thúc lịch | Kết thúc lịch uống lúc {giờ}? | Hủy · Xóa lịch (lỗi) |
| Hộp hết hạn | Trừ vào hộp đã hết hạn? | Không trừ · Trừ |
| Kiểm đơn vị | Kiểm tra lại đơn vị | Kiểm tra lại · Vẫn lưu |
| Xuất dữ liệu | Xuất dữ liệu | Hủy · Xuất |
| Khôi phục | Thay dữ liệu hiện tại? | Hủy · Khôi phục (lỗi) |
| Ngắt Drive | Ngắt kết nối Google Drive? (ô chọn xóa cả bản trên Drive) | Hủy · Ngắt kết nối (lỗi) |
| Xóa bản trên Drive | Xóa bản sao lưu trên Google Drive? | Hủy · Xóa (lỗi) |
| Rút đồng ý | Rút đồng ý? (gõ XÓA) | Hủy · Rút đồng ý (lỗi, bật khi gõ đúng) |
| Xóa toàn bộ | Xóa toàn bộ dữ liệu? (gõ XÓA) | Hủy · Xóa toàn bộ (lỗi, bật khi gõ đúng) |
| Bắt đầu lại | Bắt đầu lại? (gõ XÓA) | Hủy · Bắt đầu lại (lỗi, bật khi gõ đúng) |
| Không đồng ý | (không tiêu đề) | Xem lại · Về đầu, hoặc Xóa dữ liệu (lỗi) khi nâng cấp |

- Hai hộp thoại "Xóa toàn bộ dữ liệu" đang có hai bản mã: gộp một.
- Hộp thoại có gõ chữ: nút xác nhận khóa tới khi gõ đúng (đúng hướng dẫn hộp thoại cơ bản).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay | Không có thẻ riêng; thẻ Nước "Chưa ghi", ghi bằng nút nổi (bỏ thẻ "Chưa có mục nào hôm nay" 09/12/2026) | Vòng quay sau 200 ms | ErrorState, Thử lại | NoticeCard cảnh báo trên đầu; chuông có số; thông báo tuổi cập nhật, chế độ thận trọng là NoticeCard thông tin |
| Nhật ký | "Chưa ghi gì trong ngày này." (ghi bằng nút nổi) | Vòng quay | ErrorState | |
| Ghi món | "Gõ tên món để tìm trong thư viện hoặc tự nhập từ nhãn." | Tìm: vòng quay ở ô tìm | "Không thấy “…”" ; lỗi đọc: thông báo nhỏ | Thư viện hỏng: NoticeCard |
| Khẩu phần, Nhãn, Sửa món | | "Lưu" thành vòng quay | Lỗi dưới ô; hộp thoại khi lưu hỏng | NoticeCard khi số bất thường |
| Nước, Buổi tập | Không thấy hoạt động: "Không có hoạt động khớp." | Như trên | Lỗi dưới ô hoặc trên danh sách | |
| Ghi bổ sung, Ghi lần uống | "Chưa có sản phẩm nào trong Kho.", dòng Thêm sản phẩm và dòng Ghi một lần | Như trên | Lỗi dưới ô | NoticeCard "Sau lần này sẽ vượt…" |
| Lần uống hôm nay | "Chưa có lịch uống. Mở một sản phẩm để đặt lịch."; Kho trống thêm `[Thêm sản phẩm]` | Nút đang xử lý: vòng quay trong nút | Thông báo nhỏ | |
| Bổ sung | EmptyState `[Thêm sản phẩm]` | Vòng quay (bỏ khung xương) | ErrorState | "Kho đã hết", "Sắp hết", "Đã hết hạn" bằng chữ |
| Hộp | "Chưa có hộp nào." `[Thêm hộp]` | Vòng quay | ErrorState | |
| Quét, Tìm DSLD | "Không thấy sản phẩm? …" | Thanh tiến trình khi quét; vòng quay khi tìm | ErrorState, quyền camera như nay | |
| Xác nhận thành phần | "Chưa có dòng thành phần nào." | Vòng quay | ErrorState | "Còn N dòng cần kiểm" |
| Sao lưu, Khôi phục | "Chưa sao lưu" | Che thân + câu đang làm | Hộp thoại khi tạo, tải, khôi phục hỏng (kể cả quá giới hạn); lỗi mã dưới ô | Khôi phục thay dữ liệu |
| Tôi và cài đặt | | | ErrorState | Dòng sao lưu màu cảnh báo |

## Nội dung chữ

Chỉ chữ thêm hoặc đổi; còn lại giữ nguyên `app_vi.arb`.

| Vị trí | Chữ hiển thị | Thay |
|---|---|---|
| App bar Chi tiết sản phẩm | Sản phẩm | Tên sản phẩm |
| App bar Hộp | Hộp | Hộp: {name} |
| App bar Chi tiết chất | Chi tiết chất | Tên chất (tên dài bị cắt) |
| App bar thông tin sản phẩm | Sản phẩm mới / Sửa sản phẩm | Thông tin sản phẩm / Sửa thông tin sản phẩm (bị cắt) |
| App bar Chính sách | Chính sách riêng tư | Chính sách quyền riêng tư (bị cắt) |
| App bar Đặt lịch | Đặt lịch / Sửa lịch | Đặt lịch: {name} |
| App bar Khẩu phần | Khẩu phần | Tên món |
| App bar Sửa món | Sửa món | Tên món |
| App bar Ghi lần uống | Ghi lần uống / Sửa lần uống | Tên sản phẩm / Sửa lần uống |
| App bar Tạo tệp | Tạo tệp sao lưu · nút "Tạo tệp" | Tạo tệp sao lưu mã hóa · "Chọn nơi lưu tệp" |
| App bar Drive | Sao lưu lên Drive · nút "Tải lên" | Sao lưu lên Google Drive · "Tải bản sao lưu lên" |
| App bar Khôi phục | Khôi phục · nút "Khôi phục" | Khôi phục từ bản sao lưu, từ Google Drive |
| Ô số khẩu phần | Số khẩu phần; chữ giúp "1 khẩu phần = {đơn vị}" | Số khẩu phần (1 khẩu phần = {đơn vị}) |
| Ô tên sản phẩm, số đơn vị, số khẩu phần mỗi lần | bỏ " *" | Tên sản phẩm * … |
| Ô thời lượng buổi tập | Thời lượng, đuôi "phút" | Phút |
| Buổi tập, bấm Lưu khi chưa chọn | Chọn một hoạt động. | (nút bị khóa) |
| Nhóm Chi tiết sản phẩm | Kho · Lịch · Quản lý | |
| Hộp thoại lưu trữ | Lưu trữ sản phẩm? | Lưu trữ sản phẩm |
| Dòng lịch trong Sản phẩm (đã có tiêu đề "Lịch") | Mỗi ngày … lúc … | Lịch: mỗi ngày … |
| Nút lưu lịch, lưu sản phẩm (nay ở thanh trên) | Lưu | Lưu lịch, Lưu sản phẩm |
| Tìm buổi tập không có kết quả | Không có hoạt động khớp. | (danh sách trống) |
| Nút thêm vi chất ở Nhập theo nhãn | Thêm vi chất | Thêm vi chất trên nhãn |
| Sửa dòng thành phần: tiêu đề, nút | Sửa dòng · "Xác nhận" | Sửa dòng thành phần · "Xác nhận dòng này" |
| Xác nhận thành phần | dòng "Đã xác nhận {n}/{m} dòng"; nút "Tiếp tục" | Tiếp tục ({n}/{m} đã xác nhận) |
| Ngắt Drive ở màn Sao lưu | Ngắt kết nối | Ngắt kết nối Google Drive |
| Hộp thoại không đồng ý | Xem lại · Về đầu / Xóa dữ liệu | Quay lại · Về màn Chào mừng / Rút đồng ý và xóa dữ liệu |
| Khôi phục ở Chào mừng, Trạng thái dữ liệu | Khôi phục dữ liệu | Khôi phục từ bản sao lưu |
| Hộp thoại xuất dữ liệu | Xuất | Tiếp tục xuất |
| Bảng uống sớm: tiêu đề | Uống sớm | (hộp thoại không tiêu đề riêng) |
| Chọn ngày: tiêu đề, nút đổi | Chọn ngày · tooltip "Gõ ngày", "Xem lịch" | |
| Nút đọc ảnh ở Thêm sản phẩm | Đọc {n} ảnh | Đọc thông tin từ {n} ảnh (xuống dòng ở chữ 200%) |
| Nút ở màn tìm thư viện khi không có kết quả | Chụp ảnh nhãn | Chụp ảnh bảng thành phần (xuống dòng ở chữ 200%) |
| Tiêu đề bảng cảnh báo lịch (thẻ đã có biểu tượng) | Lịch này vượt giới hạn an toàn | ⚠ Lịch này vượt giới hạn an toàn |
| Thêm dòng thành phần (hộp thoại) | Thêm dòng · "Chọn chất dinh dưỡng." · "Nhập tên chất." | (thông báo nhỏ) |
| Hộp, đọc lỗi | Không tải được danh sách hộp. | |
| Hộp thoại lưu hỏng | Chưa lưu được · "Đóng" | (thông báo nhỏ) |
| Nút đóng thông báo nhỏ, hộp thoại toàn màn hình | tooltip "Đóng" | |
| Tiêu đề nhóm ở tab Tôi | Hồ sơ và lịch sinh hoạt · Nhắc giờ và hiển thị · Sao lưu · Thông tin | Hồ sơ & Lịch sinh hoạt · Nhắc giờ & Hiển thị · Sao lưu · Quyền riêng tư & Nguồn |
| Giờ trong ngày ở bước xác nhận lần đầu: nút trên thanh | Tiếp tục | Xác nhận và tiếp tục (xuống dòng ở chữ 200%) |
| Tạo bản sao lưu, bấm nút trên thanh khi chưa đánh dấu đã lưu mã | Hãy lưu mã rồi đánh dấu ô này. | (nút bị khóa) |
| Khôi phục, bấm Khôi phục khi thiếu | Chưa chọn tệp sao lưu. · Nhập mã khôi phục hoặc mật khẩu. · Đăng nhập Google để chọn bản sao lưu. | (nút bị khóa) |
| Hộp thoại khôi phục hỏng | Chưa khôi phục được · "Đóng" | (dòng chữ trên màn) |
| Hủy chọn nơi lưu tệp sao lưu | thông báo nhỏ "Chưa lưu được tệp sao lưu." | (dòng chữ dưới nút) |
| Tạo tệp sao lưu bị lỗi (rà soát UX 04/12/2026) | Chưa tạo được tệp sao lưu. Thử lại, hoặc chọn chỗ lưu khác. | chuỗi lỗi kỹ thuật |
| Ghi nước, Sửa món, Ghi bổ sung, "Đánh dấu": chọn giờ sau hiện tại (rà soát UX 04/12/2026) | Giờ này chưa tới. (dưới ô giờ; "Đánh dấu" thì thông báo nhỏ) | (ghi luôn) |
| Chạm "Đã uống" trên thông báo mà không còn lần nào (rà soát UX 04/12/2026) | thông báo nhỏ "Không còn lần uống nào cần ghi." | (không phản hồi) |
| Thêm sản phẩm: có hạn dùng mà trống số còn lại (rà soát UX 04/12/2026) | Nhập số còn lại để lưu hạn dùng. | (bỏ hạn, không báo) |
| Xóa hộp (rà soát UX 04/12/2026) | thông báo nhỏ "Đã xóa hộp" · "Hoàn tác", tự đóng sau 3 giây | (xóa hẳn) |
| Giờ trong ngày: lưu xong (chủ dự án yêu cầu 04/12/2026) | thông báo nhỏ "Đã lưu giờ trong ngày." | (đóng màn, không báo) |
| Hộp thoại lưu trữ: nội dung (rà soát UX 04/12/2026) | Ẩn sản phẩm khỏi danh sách và dừng mọi lịch uống của nó từ hôm nay. Lịch sử đã uống vẫn được giữ. Hiện chưa lấy lại được sản phẩm đã lưu trữ. | Ẩn sản phẩm khỏi danh sách? Dữ liệu lịch sử đã uống vẫn được giữ. |
| Chi tiết chất khi xem ngày khác: ô thứ nhất | Hôm qua · 21/11 | Hôm nay |
| Chi tiết chất khi xem ngày khác: tiêu đề nhóm | Đóng góp hôm qua, 3/12 · 7 ngày đến 21/11 | Đóng góp hôm nay · 7 ngày qua |
| Gợi ý dưới khung quét | Đưa mã vạch vào khung để tìm sản phẩm đã lưu hoặc trong thư viện nhãn. | Đưa mã vạch sản phẩm vào khung … (dòng cuối còn một chữ) |
| Nút kết nối ở thẻ Google Drive | Kết nối Drive | Kết nối Google Drive (xuống dòng ở chữ 200% trong thẻ; tên "Google Drive" đã ở đầu thẻ) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không thêm chữ chuyên môn; "MET" giữ như nay, đổi ở đặc tả riêng)
- [x] Ẩn số calo được tôn trọng (vòng năng lượng, khẩu phần, buổi tập, Ghi món)
- [x] Tối đa 3 lần chạm cho thao tác chính (số lần chạm không đổi)
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (bảng màu đã tính; kiểm lại bằng test)
- [x] Không quảng cáo ở màn cảnh báo (MVP không có quảng cáo)
