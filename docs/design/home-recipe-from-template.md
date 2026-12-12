# Thiết kế UX: Chỉnh món Việt mẫu thành Món nhà nấu, nhân bản Món nhà nấu

Trạng thái: Đã duyệt (chủ dự án 12/12/2026)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/home-recipe-from-template.md](../specs/home-recipe-from-template.md)

Chỉ thêm hai lối vào màn **Tạo món nhà nấu** đã có ([home-recipes](home-recipes.md)). Không có màn mới.

## Luồng người dùng

```mermaid
flowchart LR
  G[Ghi món] -- chọn món mẫu --> P[Chọn khẩu phần]
  P -- Chỉnh nguyên liệu cho nhà mình --> T[Tạo món nhà nấu, điền sẵn]
  G -- ⋮ Nhân bản trên dòng món nhà nấu --> T
  T -- Lưu --> P2[Ghi món nhà nấu vừa tạo]
  T -- ✕ --> G
```

## Danh sách màn hình

| Màn | Đổi gì | Vào từ | Ra tới |
|---|---|---|---|
| Chọn khẩu phần (đổi) | Món mẫu có thêm dòng "Chỉnh nguyên liệu cho nhà mình" cuối nội dung | Ghi món | Tạo món nhà nấu |
| Ghi món (đổi) | Menu ⋮ của dòng món nhà nấu thêm "Nhân bản" | Ghi → Món ăn | Tạo món nhà nấu |
| Tạo món nhà nấu (không đổi bố cục) | Mở với tên, nguyên liệu, số phần điền sẵn | Hai lối trên, "Tạo món nhà nấu" như cũ | Ghi món nhà nấu vừa tạo |

## Wireframe

### Chọn khẩu phần của món mẫu

```
┌───────────────────────────────────────┐
│ ✕  Khẩu phần                    [Lưu] │
├───────────────────────────────────────┤
│ ┌ khoảng dinh dưỡng (như cũ) ───────┐ │
│ Phở bò · ước tính                     │
│ Vietnamese beef noodle soup (Pho bo)  │
│ [Bát vừa] [Bát lớn] [g]               │
│ [ − ]   1   [ + ]      550 g          │
│                                       │
│ │ 🍲 Chỉnh nguyên liệu cho nhà mình ›│  ← ListRow, IconBadge AppDuotone.homeRecipe
│ │    Chép công thức sang Món nhà nấu │
│ │    để sửa gam.                     │
└───────────────────────────────────────┘
```

- Dòng chỉ có ở món mẫu (`recipe:`), nằm cuối nội dung, dưới thẻ báo trước vượt giới hạn (nếu có).
- Chạm: đóng màn khẩu phần, không ghi, không hỏi (số lượng đang chọn không giữ lại), rồi mở Tạo món nhà nấu điền sẵn. Đang đọc nguyên liệu thì chạm thêm không làm gì.

### Tạo món nhà nấu, điền sẵn từ món mẫu

```
┌───────────────────────────────────────┐
│ ✕  Tạo món nhà nấu              [Lưu] │
├───────────────────────────────────────┤
│ Tên món                               │
│ [ Phở bò nhà mình                 ]   │
│ Nguyên liệu (6)                       │
│ │ Bánh phở …            180 g     ⋮ │
│ │ Thịt bò …              75 g     ⋮ │
│ │ …                                 │
│ │ + Thêm nguyên liệu                │
│ Tổng 550 g nguyên liệu sống           │
│ Chia mấy phần                         │
│ [ − ]   1   [ + ]                     │
│ Một phần (550 g) · ước tính           │
│ │ Năng lượng … (như cũ)               │
└───────────────────────────────────────┘
```

- Bố cục, hành vi, Lưu như màn Tạo hiện nay. Lưu bật ngay (đã có tên và nguyên liệu).
- Lưu xong: mở màn ghi món vừa tạo, như "Tạo món nhà nấu".
- ✕ khi chưa sửa gì so với bản điền sẵn: đóng luôn. Đã sửa: hỏi bỏ thay đổi (như hiện nay).

### Menu ⋮ của dòng món nhà nấu

```
│ 🍲 Canh chua nhà mình               ⋮ │
│    4 phần · ước tính    ┌───────────┐ │
│                         │ Sửa món   │ │
│                         │ Nhân bản  │ │  ← mới
│                         │ Bỏ lưu    │ │
│                         └───────────┘ │
```

- "Nhân bản" mở Tạo món nhà nấu điền sẵn: tên "{tên} (bản sao)", cùng nguyên liệu, gam, số phần. Lưu ra món mới; món gốc không đổi.
- Món gốc có nguyên liệu không còn trong thư viện: màn tạo hiện nguyên liệu đó như màn Sửa món đang hiện; Lưu tắt tới khi bỏ nguyên liệu đó.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Chọn khẩu phần | — | Đọc nguyên liệu: chạm thêm bị bỏ qua, các ô khác giữ nguyên | Đọc lỗi: thanh báo "Chưa đọc được món này." (chuỗi có sẵn), ở lại màn | Như cũ |
| Tạo món nhà nấu | Như cũ | Như cũ | Như cũ | Nguyên liệu không còn trong thư viện (khi nhân bản), như màn Sửa món |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Dòng ở Chọn khẩu phần | Chỉnh nguyên liệu cho nhà mình |
| Dòng phụ | Chép công thức sang Món nhà nấu để sửa gam. |
| Tên điền sẵn từ món mẫu | {tên món mẫu} nhà mình |
| Menu ⋮ | Nhân bản |
| Tên điền sẵn khi nhân bản | {tên} (bản sao) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- Chỉ dùng thành phần có sẵn (`ListRow`, `IconBadge`, menu ⋮ của dòng); không thêm màu, cỡ chữ.
- Không gợi ý chỉnh công thức; dòng phụ chỉ nói việc app làm.
- Vùng chạm của dòng mới ≥ 48 dp; trình đọc màn hình đọc "Chỉnh nguyên liệu cho nhà mình, Chép công thức sang Món nhà nấu để sửa gam., nút".
- Không làm mờ ô khác trong lúc đọc nguyên liệu.
