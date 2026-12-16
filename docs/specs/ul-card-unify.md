# Đặc tả: Thống nhất cách hiện chất vượt giới hạn an toàn

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/ul-card-unify.md](../design/ul-card-unify.md)
Thứ tự MVP: việc còn treo của [rà soát Flutter 08/12/2026](../audit-flutter-best-practices-2026-12-08.md), mục 9.3 ("thống nhất 3 kiểu thẻ cảnh báo UL giữa `UlBanner` / `_UlCard` / `ScheduleUlCard`") và mục 10.2.2.

## Mục tiêu

Một chất vượt giới hạn an toàn hiện ở bốn chỗ, với bốn cách bày khác nhau: thứ tự thông tin, cách ghi giới hạn và mức vượt, màu của phần vượt, có hay không "/ngày". Người dùng phải đọc lại từ đầu mỗi khi gặp một kiểu mới. Cần **một cách bày cho một chất vượt**, dùng ở cả bốn chỗ. Mỗi chỗ chỉ khác nhau ở khung chứa và các dòng thêm hợp với ngữ cảnh.

## Người dùng và tình huống

- Ăn uống trong ngày làm vượt giới hạn: thấy khung "Cảnh báo hôm nay" ở Hôm nay, chạm chuông xem bảng tổng hợp.
- Đặt lịch bổ sung có tổng vượt giới hạn: thấy bảng cảnh báo lúc lưu lịch, thấy thẻ ở đầu màn Lần uống hôm nay.

## Hiện trạng

| Chỗ | Mã | Khung | Dòng đầu | Dòng giới hạn | Màu phần vượt | Dòng thêm |
|---|---|---|---|---|---|---|
| A. Hôm nay, khung "Cảnh báo hôm nay" | `UlWarningRow` (`today/widgets/warnings_box.dart`) | thẻ nhóm, mỗi chất một dòng, ✕ đóng cả khung | tên · lượng (đỏ, bên phải) › | "Giới hạn 2.500 mg · vượt 20%" | đỏ | phạm vi (nối vào dòng giới hạn) |
| B. Bảng chuông | `_UlCard` (`today/widgets/today_alerts_sheet.dart`) | mỗi chất một thẻ lưu ý | tên · lượng (đỏ) › | hai dòng: "Vượt 500 mg (20%)", "Giới hạn 2.500 mg" | đỏ | phạm vi, nguồn của lượng, câu về món ăn |
| C. Đầu Lần uống hôm nay | `ScheduleUlCard` (`common/schedule_ul_card.dart`) | một thẻ lưu ý có tiêu đề "Lịch hôm nay vượt giới hạn an toàn", cả thẻ chạm được | "Canxi theo lịch: 3.000 mg/ngày" | "Giới hạn: 2.500 mg/ngày · Vượt: 500 mg (20%)" | không đỏ | không |
| D. Bảng cảnh báo lịch (lưu lịch, cho uống lại, chạm C) | `_UlWarningList` (`common/ul_warning_sheet.dart`) | mỗi chất một thẻ lưu ý | "Canxi theo lịch: 3.000 mg/ngày" (tiêu đề thẻ) | như C | không đỏ | "Vào: thứ…", chưa tính thức ăn, hỏi bác sĩ |

Không đụng tới: nhãn "Vượt giới hạn an toàn" ở Chi tiết chất (`StatusTag`, màu `error`), dòng đường bổ sung quá mức mỗi bữa, huy hiệu chuông.

## Ràng buộc

- Không đổi chất nào bị cảnh báo, thứ tự (vượt nhiều nhất trước), lúc nào hiện, đọc rồi ẩn: chỉ đổi cách bày.
- Không viết tên chuẩn viết tắt; dùng "giới hạn an toàn" (AGENTS.md).
- Màn chỉ ghép thành phần của `design_system`, `ui/common`, `ui/core` (luật giao diện, test kiểm toán).
- Chữ 200% ở 360 dp không mất chữ; trợ năng đọc đủ tên, lượng, giới hạn, phần trăm vượt.

## Nguồn

Không thêm số hay quy tắc. Giới hạn và phạm vi vẫn từ gói dữ liệu.

## Thiết kế kỹ thuật

### 1. Một cách bày cho một chất

Thứ tự mọi chỗ:

1. **Dòng đầu:** tên chất bên trái; lượng bên phải, màu đỏ (`danger.text`), số canh cột; chữ to thì lượng xuống dưới tên (`ResponsiveStatRow`, như A hiện nay). Mũi tên › ở đuôi khi chạm được.
2. **Dòng giới hạn:** "Giới hạn {ul} {đơn vị}/ngày · vượt {mức} {đơn vị} ({%}%)". Phần "vượt …" màu đỏ. Cùng một chuỗi ở cả bốn chỗ.
3. **Dòng thêm** (chữ nhỏ, màu thường), tùy chỗ:
   - phạm vi khi giới hạn chỉ tính một phần ("Chỉ tính từ thuốc, thực phẩm bổ sung"): A, B như hiện nay; C, D thêm mới (hiện D chỉ ghi "Chưa tính thức ăn…" khi giới hạn tính mọi nguồn);
   - nguồn của lượng, câu về món ăn: B (như hiện nay);
   - "Vào: thứ…", "Chưa tính thức ăn…", "Hỏi bác sĩ…": D (như hiện nay).

Ở lịch (C, D), lượng là lượng theo lịch; tiêu đề khung đã nói "Lịch…", nên dòng đầu chỉ còn tên chất, bỏ chữ "theo lịch" và "/ngày" ở dòng đầu.

### 2. Hai kiểu khung

- **Khung tóm tắt** (A, C): thẻ nhóm tông nguy hiểm, hàng đầu có biểu tượng cảnh báo và tiêu đề, mỗi chất một dòng theo mục 1 (chỉ dòng 1, 2 và phạm vi). A giữ tiêu đề "Cảnh báo hôm nay ({số})", ✕ đóng, câu khuyên cuối khung, dòng đường bổ sung. C dùng cùng khung với tiêu đề "Lịch hôm nay vượt giới hạn an toàn", không ✕; chạm một dòng mở bảng D (như chạm cả thẻ hiện nay).
- **Thẻ chi tiết** (B, D): mỗi chất một thẻ lưu ý tông nguy hiểm; tiêu đề thẻ là tên chất, lượng đỏ ở đuôi tiêu đề, rồi dòng 2 và các dòng thêm. D không chạm được (không có mũi tên).

### 3. Mã

- Tệp mới `app/lib/ui/common/ul_flag_views.dart`: `UlFlagRow` (một dòng trong khung tóm tắt), `UlFlagCard` (thẻ chi tiết), dùng chung phần dựng dòng 1, 2 và nhãn trợ năng. Tham số: `UlFlag`, `ReferencePack`, `onTap` (null: không chạm được), danh sách dòng thêm.
- Khung tóm tắt: tách phần khung của `WarningsBox` thành thành phần dùng chung (tiêu đề, ✕ tùy chọn, câu cuối tùy chọn) để C dùng lại.
- Bỏ `UlWarningRow`, `_UlCard`, `ScheduleUlCard`; `_UlWarningList` dùng `UlFlagCard`.
- Chuỗi: thêm một chuỗi dòng giới hạn (hai phần để tô đỏ phần vượt) và một chuỗi trợ năng; xóa các chuỗi không còn dùng (`todayUlLimitPart`, `todayUlExcessPct`, `todayUlSheetExcess`, `todayUlSheetLimit`, `scheduleUlAmount`, `scheduleUlLimit`, nếu không nơi nào khác dùng).
- Không đổi ViewModel, repository, engine, CSDL.

### 4. Lỗi và biên

- Chất không có trong gói (không xảy ra với gói đi kèm): dùng mã chất làm tên, như D hiện nay.
- Nhiều chất ở chữ 200%: khung tóm tắt dài ra, không cắt chữ; lượng xuống dòng dưới tên.

## Tiêu chí đạt

- [ ] Cả bốn chỗ hiện cùng thứ tự: tên, lượng đỏ; "Giới hạn … /ngày · vượt … (…%)" với phần vượt đỏ.
- [ ] A và C dùng cùng khung tóm tắt; B và D dùng cùng thẻ chi tiết.
- [ ] Các dòng thêm của từng chỗ giữ như hiện nay (nguồn và câu món ăn ở B; thứ, thức ăn, hỏi bác sĩ ở D); dòng phạm vi có ở cả bốn chỗ.
- [ ] Chạm: A mở Chi tiết chất và ghi đã đọc như cũ; B mở Chi tiết chất; C mở bảng D; D không chạm.
- [ ] Trợ năng: mỗi chất một nút (A, B, C) đọc tên, lượng, giới hạn, phần trăm vượt, phạm vi.
- [ ] Chữ 200% ở 360 dp: không tràn, không cắt chữ ở cả bốn chỗ.
- [ ] Test kiểm toán kiến trúc và giao diện qua; chuỗi không dùng bị xóa.

## Ngoài phạm vi

- Đổi nội dung câu khuyên, câu hỏi bác sĩ, câu về món ăn.
- Nhãn ở Chi tiết chất, dòng đường bổ sung, thẻ năng lượng.
- Đổi màu nguy hiểm, biểu tượng.

## Câu hỏi đã chốt

Chủ dự án duyệt 16/12/2026, hai câu theo đề xuất:

1. Khung tóm tắt ở Hôm nay **thêm mức vượt** (số và đơn vị) cạnh phần trăm, để bốn chỗ cùng một câu. Việc này đảo một điểm của [thiết kế today-compact](../design/today-compact.md) (khung chỉ ghi phần trăm).
2. Thẻ ở Lần uống hôm nay **đổi sang khung tóm tắt** như Hôm nay; chạm từng dòng mở bảng cảnh báo lịch.

## Bổ sung 16/12/2026: bảng sau khi ghi (E) và thẻ xem trước (F)

Chủ dự án giao sửa sau khi thử trên S24 16/12/2026 ("làm hết trong 1 PR, sửa lỗi nữa"). Hai chỗ còn kiểu cũ:

- **E. Bảng sau khi ghi** (món, lần uống): "Đã ghi: 500 mg · Giới hạn: 350 · Vượt: 150 (43%)" thiếu đơn vị ở giới hạn và phần vượt, không có "/ngày"; tiêu đề thẻ "Magie vượt giới hạn an toàn". Mới có một ngày dữ liệu thì hiện thêm thẻ "(trung bình 1 ngày)" trùng số.
- **F. Thẻ xem trước** trên nút Lưu (Ghi lần uống, Khẩu phần món): "Magie 1000 / 350 mg (vượt 186%)".

Sửa:
- E dùng `UlFlagCard` (mỗi chất một thẻ) dưới tiêu đề bảng "Vừa vượt giới hạn an toàn"; dòng cuối "Hỏi bác sĩ hoặc dược sĩ nếu cần." giữ. Câu phạm vi theo mục 1 (tính mọi nguồn thì không ghi).
- Mỗi chất một thẻ: có cờ trong ngày thì thẻ theo ngày; cờ trung bình cùng chất tính trên 1 ngày thì bỏ (trùng số), từ 2 ngày thì thêm dòng "Trung bình {n} ngày qua cũng vượt: {lượng}". Chỉ có cờ trung bình thì thẻ theo cờ đó, dòng đầu "Tính theo trung bình {n} ngày qua".
- F giữ thẻ chung và tiêu đề ("Sau lần này…", "Sau món này…"); mỗi chất bày như mục 1 (`UlFlagLines`: tên, lượng đỏ, dòng giới hạn kèm phạm vi), không chạm.
- Không đổi khi nào bảng hay thẻ hiện, không đổi số.

Tiêu chí đạt thêm:
- [x] Bảng sau khi ghi: giới hạn và phần vượt có đơn vị, "/ngày"; không có thẻ trung bình trùng số khi mới có một ngày.
- [x] Thẻ xem trước: "Giới hạn 40 mg/ngày · vượt 40 mg (100%)".
