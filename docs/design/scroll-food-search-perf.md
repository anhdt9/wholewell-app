# Thiết kế UX khi tối ưu cuộn Hôm nay và tìm món

Trạng thái: Đã duyệt

Đặc tả: [Độ mượt khi cuộn Hôm nay và tìm món](../specs/scroll-food-search-perf.md), đã duyệt ngày 19/12/2026.

## Luồng người dùng

Giữ nguyên các màn hiện có. Khi so hai bản, chú ý vị trí nội dung ngay lúc đảo hướng cuộn và dòng người dùng chạm ngay sau khi đổi từ khóa.

```mermaid
flowchart TD
  A[Hôm nay] -->|Vuốt lên| B[Xem các thẻ phía dưới]
  B -->|Vuốt xuống| C[Thanh tab và nút Ghi hiện lại]
  C -->|Chạm tab Hôm nay| A
  C -->|Ghi → Món ăn| D[Ghi món]
  D -->|Chạm ô tìm| E[Tìm món khi ô trống]
  E -->|Gõ| F[Kết quả tìm]
  D -->|Nói tên món| F
  F -->|Xóa hết| E
  F -->|Chạm món| P[Chọn khẩu phần]
  P -->|Lưu| D
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay | Xem thông tin trong ngày, cuộn đến cuối và trở về đầu | Mở app hoặc chọn tab | Bảng Ghi hoặc tab khác |
| Ghi món | Chọn bữa, ghi lại hoặc tạo món | Ghi → Món ăn | Tìm món, Nhập theo nhãn, Tạo món nhà nấu |
| Tìm món | Tìm và chọn đúng món khi danh sách thay đổi | Ô tìm hoặc micro | Chọn khẩu phần, các màn tạo món hoặc quay lại Ghi món |

## Wireframe

Các khung chỉ minh họa vùng cần đối chiếu. Dấu … đại diện cho nội dung hiện có.

### Hôm nay

```text
Đầu trang                 Đang cuộn xuống           Vừa đảo hướng
┌──────────────────────┐  ┌──────────────────────┐  ┌──────────────────────┐
│ ‹  Hôm nay  ›     ◇  │  │ ‹  Hôm nay  ›     ◇  │  │ ‹  Hôm nay  ›     ◇  │
│                      │  ├──────────────────────┤  ├──────────────────────┤
│ …                    │  │ …                    │  │ …                    │
│                      │  │                      │  │                      │
│ [Hôm nay  ◇  ○]  [+] │  │ …                    │  │ [Hôm nay  ◇  ○]  [+] │
└──────────────────────┘  └──────────────────────┘  └──────────────────────┘
```

- [Vầng sắc đầu trang](giao-dien-sinh-dong.md) nhạt dần theo vị trí cuộn và hiện lại khi về đầu. Giữ chuyển đổi nền và đường viền của thanh ngày. Khi kéo qua lại sát đầu trang, chữ, biểu tượng và thẻ đầu không nhảy vị trí.
- [Thanh tab và nút Ghi](floating-nav.md) cùng trượt và mờ khi vuốt lên, cùng hiện lại khi vuốt xuống. Đảo hướng giữa chừng thì chuyển động tiếp từ vị trí đang thấy. Nút giữ bên trái hoặc phải theo cài đặt.
- Nội dung cuộn phía sau thanh. Khi đến cuối, người dùng vẫn đọc và chạm được dòng cuối. Thanh đã ẩn không chặn chạm. Danh sách ngắn vừa màn hoặc TalkBack đang bật thì thanh luôn hiện. Tắt chuyển động thì đổi trạng thái ngay.

### Ghi món

```text
┌─────────────────────────────────┐
│ ← Ghi món                  Xong │
│ (Sáng) (Trưa ✓) (Tối) (Phụ)     │
│ [ Tìm món                   ]   │
│ Vừa ghi (1)                     │
│ …                               │
│ ⊕ Ghi lại bữa trưa hôm qua      │
│   Tạo món nhà nấu             › │
│   Nhập theo nhãn              › │
│ Gần đây                         │
│ ⊕ Cơm trắng · 1 bát             │
└─────────────────────────────────┘
```

Giữ [thứ tự các nhóm](food-entry-shortcuts.md). “Xong” và “Vừa ghi” chỉ hiện khi có món vừa ghi. Nếu không có bữa nguồn, bỏ dòng ghi lại bữa. Trên khung 360 × 800 dp, chữ 100%, ngay khi mở vẫn chạm được hai lối tạo món và món gần đây đầu tiên dù lịch sử đầy.

### Tìm món

```text
Ô trống                           Đã nhập từ khóa
┌─────────────────────────────┐   ┌─────────────────────────────┐
│ ← Tìm món                   │   │ ← ca kho                ×   │
│ Tạo món nhà nấu           › │   │ Cá kho tộ   ước tính      › │
│ Nhập theo nhãn            › │   │ …                           │
│   Không thấy món?           │   │ Tạo món nhà nấu           › │
│ Gần đây                     │   │ Nhập theo nhãn            › │
│ …                           │   │   Không thấy món?           │
└─────────────────────────────┘   └─────────────────────────────┘
```

- Gõ tiếp hoặc xóa bớt chữ giữ tiêu điểm và bàn phím. Khi kết quả đến khác thứ tự gửi, chỉ kết quả của từ khóa hiện tại được cập nhật. Chạm một dòng mở đúng món đang hiển thị, kể cả khi dòng cùng vị trí vừa đổi món.
- Giữ thứ tự nhóm, khẩu phần, nhãn “ước tính” và tùy chọn ẩn số calo. Chữ lớn thì nhãn xuống dưới tên như hiện tại. Kết quả từ [giọng nói](voice-input.md) dùng cùng cách hiển thị.
- Xóa hết sau khi cuộn sâu đưa danh sách về đầu. Hai lối tạo món hiện đúng một lần trước lịch sử. Nếu còn từ khóa, cả hai ở cuối và Nhập theo nhãn giữ tên đã gõ sau khi bỏ khoảng trắng hai đầu.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Hôm nay | Không ẩn thanh khi nội dung vừa màn | Giữ vị trí cuộn khi thanh chuyển động | Giữ thông báo và thao tác thử lại hiện có | Thẻ cảnh báo vẫn đọc và chạm được khi thanh hiện |
| Ghi món | Hướng dẫn và hai lối tạo món | Có thể tạo món trong lúc đọc lịch sử | Lỗi thư viện vẫn nhập theo nhãn được | Khi ghi phát sinh cảnh báo mới, chỉ hiện bảng cảnh báo |
| Tìm món | Phân biệt chưa gõ với không có kết quả | Giữ vòng xoay khi chờ lâu, không báo trống sớm | Hiện phần đọc được và “Thử lại” nếu có | Chỉ tìm hoặc mở món chưa ghi vào nhật ký |

## Nội dung chữ

Dùng lại [chuỗi tiếng Việt](../../app/lib/l10n/app_vi.arb). Các chỉ số đo chỉ lưu trong báo cáo kỹ thuật.

| Vị trí | Chữ hiển thị |
|---|---|
| Nút và ô tìm | Ghi · Món ăn · Tìm món · Nói tên món |
| Hai lối tạo món | Tạo món nhà nấu · Nhập theo nhãn |
| Xóa chữ | Xóa tìm kiếm |
| Không có kết quả | Không thấy “{query}”. Thử tên khác hoặc nhập theo nhãn. |
| Đọc lỗi một phần | Chưa đọc được một phần kết quả. Thử lại để tìm đủ. |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [ ] Giữ lời lẽ tiếng Việt, nhãn ước tính và đơn vị của đúng món khi đổi kết quả.
- [ ] Khi tắt “Hiện số calo”, kết quả vừa cập nhật không hiện lại số calo.
- [ ] Ghi → Món ăn → món gần đây vẫn ghi ngay sau ba lần chạm.
- [ ] Ở chữ 200%, sáng và tối, giữ vùng chạm tối thiểu 32 dp, tương phản AA, thứ tự đọc và khả năng cuộn khi mở bàn phím.
- [ ] Không quảng cáo. Cảnh báo và hoàn tác giữ nguyên theo [luồng ghi nhiều món](food-multi-log.md).
