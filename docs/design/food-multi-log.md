# Thiết kế UX: Ghi nhiều món trong một bữa

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/food-multi-log.md](../specs/food-multi-log.md)

## Luồng người dùng

```mermaid
flowchart LR
  H[Hôm nay hoặc Nhật ký ngày] -- Ghi, Món ăn --> G[Ghi món]
  G -- chạm món Gần đây --> L[Lưu ngay; phản hồi trên Ghi món; thêm vào Vừa ghi]
  G -- tìm, chọn món --> P[Chọn khẩu phần] -- Lưu --> L
  G -- Nhập theo nhãn --> N[Nhập theo nhãn] -- Lưu --> L
  L --> G
  G -- chạm dòng Vừa ghi --> E[Sửa món] -- Lưu hoặc Xóa --> G
  G -- vuốt dòng Vừa ghi --> X[Xóa; thông báo có Hoàn tác] --> G
  G -- Xong, nút hay cử chỉ quay lại --> H
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Ghi món | Ghi xong không đóng. Thêm mục "Vừa ghi" ở đầu danh sách và nút "Xong" trên thanh trên. Phản hồi sau mỗi lần ghi hiện ở đây. | Ghi → Món ăn (Hôm nay, Nhật ký ngày) | Màn trước (Xong, quay lại) |
| Màn tìm của Ghi món | Ghi xong thì đóng và xóa chữ đã gõ | Ô tìm | Ghi món |
| Chọn khẩu phần | Lưu xong về Ghi món, không về Hôm nay | Ghi món, màn tìm | Ghi món |
| Nhập theo nhãn | Như Chọn khẩu phần | Ghi món, màn tìm | Ghi món |
| Sửa món | Không đổi; nay mở được từ dòng "Vừa ghi" | Dòng "Vừa ghi" | Ghi món |

## Wireframe

### Ghi món, chưa ghi món nào

Như hiện nay ([food-library](food-library.md), màn 1): không có mục "Vừa ghi", không có nút "Xong".

### Ghi món, đã ghi 2 món

```
┌──────────────────────────────────┐
│ ←  Ghi món                  Xong │
│ [Sáng] [Trưa ✓] [Tối] [Phụ]      │
│ [ 🔍 Tìm món...                ] │
├──────────────────────────────────┤
│ Vừa ghi (2)                      │
│ 🍴 Canh chua cá             12:31│
│    1 bát · bữa trưa      120 kcal│
│ 🍴 Cơm trắng                12:30│
│    1 bát · bữa trưa      195 kcal│
│ Gần đây                          │
│ ⊕ Cơm trắng · 1 bát      195 kcal│
│ ⊕ Trà đá · 1 cốc                 │
│ ⊕ Canh chua cá · 1 bát   120 kcal│
│ ⊕ Cá kho tộ · 1 khúc  ước tính   │
│                          180 kcal│
│ Món bạn đã lưu                   │
│   Sữa chua uống (100 ml) tự nhập ⋮ ›│
│ ──────────────────────────────── │
│ Không thấy món?                  │
│ ✎ Nhập theo nhãn               › │
└──────────────────────────────────┘
 ┌────────────────────────────────┐
 │ Đã ghi Canh chua cá, 1 bát     │
 │                   Hoàn tác   ✕ │   ← thông báo nhỏ, trên màn Ghi món
 └────────────────────────────────┘
```

- **Nút "Xong"** là nút chữ ở cuối thanh trên. Nút chỉ hiện khi mục "Vừa ghi" có ít nhất một dòng; hoàn tác hết thì nút ẩn. Bấm "Xong" làm cùng việc với nút quay lại: về màn trước, không hỏi lại, không có phản hồi thêm.
- **Mục "Vừa ghi ({n})"** nằm ở đầu danh sách, trên Gần đây.
  - Tiêu đề mục cùng kiểu "Gần đây". Số trong ngoặc là số món còn trong mục.
  - Mỗi món một dòng, món mới nhất ở trên. Dòng cùng kiểu dòng "Đã ghi hôm nay" ở Hôm nay (`EntryTile`): biểu tượng món, tên, dòng phụ "{lượng} · bữa {bữa}", giờ và kcal ở bên phải. Kcal ẩn khi bật "Ẩn số calo".
  - Chạm dòng mở Sửa món. Lưu hay xóa ở đó thì về Ghi món, dòng cập nhật theo.
  - Vuốt dòng sang trái để xóa ngay, giống Nhật ký ngày: thông báo "Đã xóa {tên}" kèm "Hoàn tác". Trình đọc màn hình có thao tác "Xóa" thay cho vuốt.
  - Mục chỉ sống trong lần mở màn này. Rời màn rồi mở lại thì mục trống; các món đã ghi xem ở "Đã ghi hôm nay".
- **Gần đây giữ thứ tự trong lần mở màn** (khác đặc tả, xem mục "Khác với đặc tả" bên dưới). Chạm lại một món trong Gần đây là ghi thêm một phần.
- **Sau mỗi lần ghi:**
  - Chạm món trong Gần đây: dòng đó có vòng xoay, các dòng khác tắt như hiện nay. Mục "Vừa ghi" thêm dòng xong thì các dòng mới bật lại, để chạm tiếp không trúng dòng đang dịch chỗ. Danh sách không tự cuộn.
  - Ghi từ màn tìm, Chọn khẩu phần hay Nhập theo nhãn: về Ghi món, màn tìm đã đóng và xóa chữ. Danh sách cuộn về đầu để thấy món vừa thêm vào "Vừa ghi".
  - Bữa đang chọn giữ nguyên. Đổi bữa thì món ghi sau vào bữa mới; dòng phụ của từng món ghi đúng bữa của nó.
- **Phản hồi** như hiện nay, chỉ khác là hiện trên Ghi món:
  - Thông báo nhỏ "Đã ghi {món}, {lượng}" có "Hoàn tác" và ✕, tự đóng sau 3 giây (ui-dong-bo, C1). "Hoàn tác" xóa món và bỏ dòng trong "Vừa ghi".
  - Có chất mới vượt giới hạn thì mở bảng cảnh báo trên Ghi món, không có thông báo nhỏ. "Đã hiểu" đóng bảng, vẫn ở Ghi món. "Hoàn tác lần ghi" xóa món và bỏ dòng.
  - Ghi món sau khi thông báo của món trước còn hiện: thông báo mới thay thông báo cũ. Món trước bỏ bằng vuốt xóa trong "Vừa ghi".
  - Quay về Hôm nay: không hiện thêm thông báo.

## Khác với đặc tả (duyệt thiết kế là duyệt cả)

- **Gần đây không đổi thứ tự trong lần mở màn.** Câu hỏi 4 của đặc tả đã chốt "món vừa ghi lên đầu Gần đây như hiện nay". Khi viết thiết kế thấy rằng, nếu ở lại màn mà Gần đây xếp lại sau mỗi lần ghi, thì mỗi lần chạm làm cả danh sách đổi chỗ, cộng thêm một dòng mới ở mục "Vừa ghi". Người ghi 3 món liền phải tìm lại từng món và dễ chạm nhầm.
  - Đề xuất: Gần đây đọc một lần khi mở màn và giữ thứ tự đó tới khi rời màn. Lần mở sau mới xếp lại như hiện nay.
  - Mục đích của câu 4 vẫn giữ: món đã có trong Gần đây vẫn ở đó, chạm lại là ghi thêm một phần.
  - Món ghi từ ô tìm hay Nhập theo nhãn mà chưa có trong Gần đây thì nằm ở "Vừa ghi", lần mở sau mới vào Gần đây.
  - Chủ dự án không đồng ý thì làm đúng câu 4: đọc lại Gần đây sau mỗi lần ghi.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi món | Chưa ghi món nào trong lần mở này: không có mục "Vừa ghi", không có "Xong", như hiện nay | Dòng Gần đây đang ghi có vòng xoay; các dòng khác tắt tới khi mục "Vừa ghi" cập nhật xong | Thông báo nhỏ "Chưa lưu được. Thử lại"; không thêm dòng | Bảng cảnh báo trên Ghi món; đóng bảng vẫn ở Ghi món |
| Mục "Vừa ghi" | Không hiện khi chưa có món (hoặc đã hoàn tác, xóa hết) | — | Xóa lỗi: dòng hiện lại, thông báo lỗi như Nhật ký ngày | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Nút trên thanh trên | Xong |
| Tiêu đề mục | Vừa ghi ({n}) |
| Dòng phụ của món | {lượng} · bữa {bữa} (dùng lại chuỗi dòng món ở Nhật ký) |
| Thông báo sau khi ghi | Đã ghi {món}, {lượng} · Hoàn tác (như hiện nay) |
| Thông báo khi vuốt xóa | Đã xóa {tên} · Hoàn tác (như Nhật ký ngày) |
| Thao tác trợ năng thay vuốt | Xóa (như Nhật ký ngày) |
| Ghi lỗi | Chưa lưu được. Thử lại (như hiện nay) |

Chỉ có hai chuỗi mới: "Xong" (dùng lại chuỗi "Xong" sẵn có nếu cùng nghĩa) và "Vừa ghi ({n})".

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn: không có chữ mới về chuẩn; phản hồi và cảnh báo giữ nguyên.
- [x] Ẩn số calo được tôn trọng: kcal ở "Vừa ghi" dùng cách hiện kcal chung, ẩn khi bật.
- [x] Tối đa 3 lần chạm cho thao tác chính: một món vẫn là 3 lần chạm (Ghi → Món ăn → món); mỗi món Gần đây thêm chỉ một chạm. Bữa 3 món mất 6 lần chạm (kể cả "Xong") thay vì 9.
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA: dòng "Vừa ghi" dùng `EntryTile` (đã xử lý chữ 200%: giờ và kcal xuống dòng phụ); "Xong" là nút chữ của thanh trên, vùng chạm 48 dp.
- [x] Không quảng cáo ở màn cảnh báo: không có quảng cáo.
