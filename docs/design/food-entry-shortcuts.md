# Thiết kế UX cho hai lối vào tạo món trên màn Ghi món

Trạng thái: Đã duyệt

Đặc tả: [Lối vào Nhập theo nhãn và Tạo món nhà nấu](../specs/food-entry-shortcuts.md) (đã duyệt ngày 19/12/2026)

## Luồng người dùng

Khi chưa gõ tên món, người dùng có thể tạo món trước khi xem lịch sử. Khi đã gõ hoặc nói tên món, kết quả tìm đứng trước hai lựa chọn này.

```mermaid
flowchart TD
  G[Ghi món] -->|Chạm ô tìm| T[Ô tìm trống]
  T -->|Gõ tên món| K[Có từ khóa]
  G -->|Nói tên món| K
  K -->|Xóa hết chữ| T
  G -->|Trước Gần đây| A{Chạm một trong hai dòng}
  T -->|Trước Gần đây| A
  K -->|Cuối kết quả| A
  A --> N[Nhập theo nhãn]
  A --> C[Tạo món nhà nấu]
  C -->|Lưu công thức| P[Chọn khẩu phần]
  N -->|Lưu món| V[Ghi món · Vừa ghi]
  P -->|Lưu khẩu phần| V
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Ghi món | Chọn bữa rồi tạo món, tìm món hoặc ghi lại món cũ | Ghi → Món ăn | Màn tìm, Tạo món nhà nấu, Nhập theo nhãn hoặc Chọn khẩu phần |
| Tìm món | Tìm theo tên hoặc chuyển sang tự nhập | Ô tìm hoặc micro ở Ghi món | Cùng các màn tạo và ghi món, hoặc quay lại Ghi món |

Hai màn trên chỉ đổi vị trí hai dòng. Các màn đích giữ thiết kế [món nhà nấu](home-recipes.md) và [nhập theo nhãn, chọn khẩu phần](food-library.md).

## Wireframe

Khung minh họa rộng 360 dp, chữ 100%, đang ẩn số calo. Ký hiệu ♨ chỉ biểu tượng nồi, ✎ chỉ bút. Cả dòng có dấu › đều mở màn khác. Dòng có ⊕ ghi ngay khi chạm.

### Ghi món

```text
┌──────────────────────────────────────┐
│ ←  Ghi món                           │
│ (Sáng) (Trưa ✓) (Tối) (Phụ)          │
│ [ Tìm món                    ]   🎙   │
│                                      │
│ ┌──────────────────────────────────┐ │
│ │ ⊕  Ghi lại bữa trưa hôm qua      │ │
│ │    Cơm trắng, Cá kho             │ │
│ └──────────────────────────────────┘ │
│ ┌──────────────────────────────────┐ │
│ │ ♨  Tạo món nhà nấu             › │ │
│ │    ──────────────────────────────│ │
│ │ ✎  Nhập theo nhãn              › │ │
│ │    Không thấy món?               │ │
│ └──────────────────────────────────┘ │
│ Gần đây                              │
│ ┌──────────────────────────────────┐ │
│ │ ⊕  Cơm trắng · 1 bát             │ │
│ │    …                             │ │
│ └──────────────────────────────────┘ │
│ Món bạn đã lưu                       │
│ …                                    │
└──────────────────────────────────────┘
```

- Giữ bộ chọn bữa và ô tìm. Nút [Nói tên món](voice-input.md) chỉ hiện khi máy hỗ trợ. Hai lối vào nằm trong một thẻ nhóm cuộn cùng danh sách. Dùng hai `ListRow` hiện có trong `GroupCardSlice`, vạch chia thẳng đầu chữ theo [thiết kế chung](dai-tu-giao-dien.md).
- Nếu đã ghi món trong lần mở này, [Vừa ghi](food-multi-log.md) nằm đầu danh sách, nút “Xong” hiện trên thanh trên. Dòng [Ghi lại bữa](food-repeat-meal.md) nằm ngay sau “Vừa ghi” nếu có bữa nguồn. Tiếp theo là thẻ hai lối vào. Bỏ qua mục vắng dữ liệu và khoảng trống của mục đó.
- Khi mới mở và không có bữa nguồn, thẻ đứng trước các nhóm món. Nếu cả “Gần đây” và “Món bạn đã lưu” đều trống, giữ lời hướng dẫn ngay trên thẻ. Bỏ thẻ cũ ở cuối danh sách.
- Trên khung 360 × 800 dp khi vừa mở, kể cả có bữa nguồn và danh sách dài, người dùng phải chạm được cả hai dòng và món gần đây đầu tiên mà không cuộn.

### Tìm món khi ô trống

```text
┌──────────────────────────────────────┐
│ ←  [ Tìm món                       ] │
├──────────────────────────────────────┤
│ ♨  Tạo món nhà nấu                 › │
│ ✎  Nhập theo nhãn                  › │
│    Không thấy món?                   │
│ Gần đây                              │
│ ⊕  Cơm trắng · 1 bát                 │
│ …                                    │
├──────────────────────────────────────┤
│               Bàn phím               │
└──────────────────────────────────────┘
```

Hai dòng trải ngang đầu danh sách theo khung tìm K7. Giữ tiêu điểm ở ô gõ. Người dùng có thể chạm trực tiếp từng dòng và cuộn danh sách phía trên bàn phím. Chỉ hiện các nhóm “Gần đây” và “Món bạn đã lưu” có dữ liệu. Ô chỉ có khoảng trắng cũng tính là trống.

### Tìm món khi có từ khóa

Ví dụ khi tìm không thấy món.

```text
┌──────────────────────────────────────┐
│ ←  [ Sữa hạt                     × ] │
├──────────────────────────────────────┤
│ Không thấy “Sữa hạt”. Thử tên khác   │
│ hoặc nhập theo nhãn.                 │
│                                      │
│ ♨  Tạo món nhà nấu                 › │
│ ✎  Nhập theo nhãn                  › │
│    Không thấy món?                   │
├──────────────────────────────────────┤
│               Bàn phím               │
└──────────────────────────────────────┘
```

- Nếu có món khớp, danh sách kết quả thay lời báo không tìm thấy. Hai dòng vẫn ở cuối, theo cùng thứ tự. Xóa hết chữ hoặc chạm × đưa hai dòng về trước lịch sử. Mỗi thao tác chỉ có một dòng trên màn đang mở.
- **Nhập theo nhãn** điền sẵn “Sữa hạt” sau khi bỏ khoảng trắng hai đầu. Nếu mở từ ô trống, tên để trống. **Tạo món nhà nấu** luôn mở công thức trống từ lối này.
- Quay lại khi chưa lưu sẽ trở về nơi vừa mở, giữ từ khóa nếu đang tìm. Lưu công thức rồi quay lại từ Chọn khẩu phần vẫn giữ công thức, nhật ký chưa có thêm món.
- Sau khi ghi món thành công, đóng màn tìm nếu có, xóa từ khóa và về đầu Ghi món. “Vừa ghi” hiện món mới nhất trước. Ngày, bữa, thứ tự Gần đây, phản hồi và hoàn tác theo [Ghi nhiều món](food-multi-log.md).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Ghi món | Hiện hướng dẫn và hai dòng. Ẩn tiêu đề nhóm rỗng. | Hai dòng dùng được trong lúc đọc lịch sử. Chờ tải xong mới kết luận danh sách trống. | Giữ thông báo lỗi thư viện trên ô tìm hoặc lỗi đọc một phần kèm “Thử lại” cuối danh sách. Vẫn mở được Nhập theo nhãn. | Khi ghi làm phát sinh cảnh báo mới, mở một bảng trên Ghi món. “Hoàn tác lần ghi” bỏ món vừa ghi. |
| Tìm món | Ô trống đặt hai dòng ở đầu. Không khớp thì hiện lời báo trước hai dòng. | Giữ vòng xoay dưới ô tìm khi tìm lâu. Đợi có kết quả mới báo không thấy. | Giữ kết quả đọc được. Khi có từ khóa, báo lỗi và “Thử lại” nếu có nằm trước hai dòng. Khi ô trống, hai dòng vẫn ở trên các nhóm món. | Mở biểu mẫu chưa tạo cảnh báo ghi món. Sau khi ghi, phản hồi hiện trên Ghi món. |

Khi thư viện hỏng, người dùng vẫn mở được màn tạo công thức và ghi được món theo nhãn. Họ cần khôi phục thư viện để tìm nguyên liệu.

## Nội dung chữ

Dùng lại [chuỗi tiếng Việt hiện có](../../app/lib/l10n/app_vi.arb).

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề hôm nay | Ghi món |
| Tiêu đề ngày khác | Ghi món · {day}/{month} |
| Ô tìm | Tìm món |
| Dòng thứ nhất | Tạo món nhà nấu |
| Dòng thứ hai | Nhập theo nhãn |
| Dòng phụ dưới Nhập theo nhãn | Không thấy món? |
| Lần đầu chưa có món | Gõ tên món để tìm trong thư viện hoặc tự nhập từ nhãn. |
| Không có kết quả | Không thấy “{query}”. Thử tên khác hoặc nhập theo nhãn. |
| Đọc thiếu kết quả | Chưa đọc được một phần kết quả. Thử lại để tìm đủ. |
| Nút thử lại | Thử lại |
| Thư viện hỏng | Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng. |
| Nhãn trợ năng của micro | Nói tên món |
| Nhãn trợ năng của nút × | Xóa tìm kiếm |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

Chủ dự án duyệt thiết kế ngày 19/12/2026. Các mục dưới đây cần kiểm trên bản triển khai.

- [ ] Lời lẽ dùng tiếng Việt, không có tên viết tắt chuẩn. Mỗi dòng có tên riêng, biểu tượng và mũi tên cùng thuộc một vùng chạm. Trình đọc màn hình chỉ đọc các dòng của màn đang mở.
- [ ] Tắt “Hiện số calo” thì dòng ghi lại bữa và món gần đây đều ẩn số calo. Hai lối vào luôn giữ đủ tên.
- [ ] Từ Hôm nay, chạm Ghi → Món ăn → một trong hai dòng để mở biểu mẫu. Chạm món gần đây ở bước thứ ba vẫn ghi ngay.
- [ ] Trên màn 320 dp, chữ 200%, tên tự xuống dòng, có thể cuộn tới cả hai dòng khi bàn phím mở. Vùng chạm mỗi dòng ít nhất 32 dp. Màu chữ đạt tương phản AA ở cả giao diện sáng và tối.
- [ ] Không có quảng cáo. Khi có cảnh báo mới, chỉ hiện bảng cảnh báo, không hiện thêm thông báo nhỏ.
