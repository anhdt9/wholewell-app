# Thiết kế UX: Sửa trải nghiệm theo rà soát 03/12/2026

Trạng thái: Đã duyệt
Đặc tả: [docs/specs/audit-ux-2026-12.md](../specs/audit-ux-2026-12.md)

## Luồng người dùng

```mermaid
flowchart TB
  subgraph A[A. Ghi nhiều lần]
    A1[Hôm nay: Đã uống cả 3] --> A2{Chỉ còn hộp hết hạn?}
    B1[Bảng nhắc giờ: Ghi đã chọn 3] --> A2
    A2 -->|có| A3[Hộp thoại hộp hết hạn, hỏi một lần]
    A3 -->|đóng| A0[Không ghi]
    A3 -->|Trừ / Không trừ| A4{Vượt giới hạn mới?}
    A2 -->|không| A4
    A4 -->|không| A5[Thông báo nhỏ: Đã ghi 3 lần uống · Hoàn tác]
    A4 -->|có| A6[Bảng cảnh báo cả nhóm · Hoàn tác lần ghi]
  end
  subgraph B[B. Nút Quay lại]
    B2[Tab Nhật ký / Bổ sung / Tôi] -->|Quay lại| B3[Tab Hôm nay]
    B3 -->|Quay lại| B4[Thoát app]
    B5[Form đã sửa] -->|Quay lại, vuốt, ←| B6[Hộp thoại Bỏ thay đổi?]
    B6 -->|Ở lại| B5
    B6 -->|Bỏ thay đổi| B7[Màn trước]
  end
```

Onboarding: Đồng ý → (Quay lại) → Điều kiện → (Quay lại) → Chào mừng → (Quay lại) → thoát app. Chưa đủ điều kiện → (Quay lại) → Điều kiện.

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Hôm nay, thẻ lần uống kế tiếp (đã có) | Ghi cả khung giờ | Màn chính | Thông báo nhỏ hoặc bảng cảnh báo |
| Bảng nhắc giờ (đã có) | Ghi các lần đã chọn | Thông báo, Lần uống hôm nay | Như trên |
| Hộp thoại "Bỏ thay đổi?" (mới) | Hỏi trước khi bỏ dữ liệu đang nhập | Bốn form ở đặc tả, mục B | Ở lại form hoặc về màn trước |
| Màn chờ lúc mở app (đổi màu) | Hiện khi app đang khởi động | Mở app | Hôm nay |
| Ghi món khi thư viện hỏng (đổi) | Vẫn ghi được món gần đây, món tự tạo | Bảng Ghi → Món ăn | Như thường |
| Thêm sản phẩm, khung quét (thêm đèn pin, khung ngắm) | Quét mã ở chỗ tối, đúng hộp | Tab Bổ sung → Thêm sản phẩm | Như thường |

## Wireframe

### A. Sau khi ghi nhiều lần: thông báo nhỏ

```
┌────────────────────────────────┐
│  Hôm nay                       │
│  …                             │
│ ┌────────────────────────────┐ │
│ │ Đã ghi 3 lần uống          │ │
│ │                   Hoàn tác │ │
│ └────────────────────────────┘ │
└────────────────────────────────┘
```

- Thông báo hiện 7 giây như các thông báo sau khi ghi khác. Hoàn tác gỡ cả 3 lần uống và trả lại kho.
- **Có sản phẩm hết kho:** "Đã ghi 3 lần uống · Kho đã hết". Nếu đúng một sản phẩm hết kho thì thêm nút "Thêm hộp" mở Quản lý hộp của sản phẩm đó. Từ hai sản phẩm trở lên thì không có nút.
- **Vẫn vượt** (chất đã vượt từ trước): thêm tối đa 2 dòng "vẫn vượt" như hiện nay.

### A. Sau khi ghi nhiều lần: vượt giới hạn mới

Dùng bảng cảnh báo đã có. Bảng liệt kê mọi chất vừa vượt của cả nhóm, mỗi chất một khối như hiện nay. Nút "Hoàn tác lần ghi" gỡ cả nhóm; nút "Đã hiểu" đóng bảng. Không có thông báo nhỏ.

### B. Hộp thoại "Bỏ thay đổi?"

```
┌────────────────────────────────┐
│ Bỏ thay đổi?                   │
│                                │
│ Những gì vừa nhập sẽ không     │
│ được lưu.                      │
│                                │
│          Ở lại   Bỏ thay đổi   │
└────────────────────────────────┘
```

- **Nút:** "Ở lại" là nút chữ. "Bỏ thay đổi" là nút chữ màu lỗi, vì đây là thao tác làm mất dữ liệu. Mỗi nút cao 48 dp.
- **Chạm ngoài hộp thoại** hay bấm Quay lại thì giống "Ở lại".
- **Chữ 200%:** hai nút xuống hai dòng; hộp thoại cuộn được.

### B. Màn chính và onboarding

Không thêm phần tử. Chỉ đổi việc nút Quay lại làm.

### C. Lúc mở app

```
 Android 12+                       Android 9–11
┌──────────────────┐             ┌──────────────────┐
│                  │             │                  │
│      [icon]      │  nền        │                  │  nền
│                  │  #F7F9F8    │                  │  #F7F9F8
│                  │  (tối:      │                  │  (tối:
│                  │  #111413)   │                  │  #111413)
└──────────────────┘             └──────────────────┘
          ↓ (không hiệu ứng)               ↓
┌──────────────────┐
│ Hôm nay          │   Mở chậm hơn 300 ms thì giữa màn hiện vòng xoay
│ …số liệu thật…   │   trên cùng màu nền, rồi vào thẳng Hôm nay.
└──────────────────┘
```

### D. Ghi món khi thư viện món hỏng

```
┌────────────────────────────────┐
│ ←  Ghi món                     │
├────────────────────────────────┤
│ [Bữa: Trưa ▾]                  │
│ ┌────────────────────────────┐ │
│ │ 🔍 Tìm món                 │ │
│ └────────────────────────────┘ │
│ ✎ Nhập theo nhãn             › │
│                                │
│ Gần đây                        │
│ Phở bò · 1 Bát vừa       450   │
│ Sữa chua · 1 hộp         100   │
│ Món tự tạo                     │
│ Bánh mì nhà làm          320   │
└────────────────────────────────┘

Khi đang tìm "phở":
│ Món tự tạo                     │
│ Phở gà nhà làm           380   │
│ ┌────────────────────────────┐ │
│ │ ⚠ Không đọc được thư viện  │ │  ← dải báo lỗi ở chỗ kết quả thư viện
│ │ món ăn. Hãy cài lại        │ │     (nền màu cảnh báo nhạt, icon,
│ │ WholeWell từ cửa hàng ứng  │ │     chữ cỡ thường, không có nút)
│ │ dụng.                      │ │
│ └────────────────────────────┘ │
```

- Bố cục và thứ tự giữ như màn Ghi món hiện nay. Chỉ chỗ kết quả thư viện thay bằng dải báo lỗi.
- **Trình đọc màn hình:** dải lỗi đọc như một khối chữ.

### E. Khung quét: đèn pin và khung ngắm

```
┌────────────────────────────────┐
│ ←  Thêm sản phẩm               │
├────────────────────────────────┤
│ ┌────────────────────────────┐ │
│ │  camera            ( 🔦 )  │ │  ← nút tròn 48 dp, góc trên phải
│ │    ┌──────────────────┐    │ │
│ │    │                  │    │ │  ← khung ngắm: viền trắng 2 dp, bo góc,
│ │    └──────────────────┘    │ │     ngoài khung tối đi 40%
│ │                            │ │
│ └────────────────────────────┘ │
│ Đưa mã vạch vào khung          │  ← dòng gợi ý (chữ nhỏ, dưới khung)
│ …các lựa chọn khác như cũ…     │
└────────────────────────────────┘
```

- **Khung ngắm:** nằm giữa, rộng theo khung camera: chừa 16 dp hai bên, 56 dp trên và dưới (từ 04/12/2026, thay 80% × 45%; bố cục thẻ quét ở [ui-dong-bo](ui-dong-bo.md)). Chỉ mã nằm trong khung được nhận.
- **Nút đèn pin:**
  - Đèn tắt: icon đèn pin viền, trình đọc màn hình đọc "Bật đèn pin".
  - Đèn bật: icon đèn pin đặc, nền sáng, đọc "Tắt đèn pin".
  - Máy không có đèn thì không có nút.
- **Đèn tự tắt** khi khung camera đóng: màn khác che lên, đang tra mã, rời màn.
- **Khung camera tạm dừng hay lỗi quyền:** giữ như hiện nay, không có nút đèn, không có khung ngắm.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thẻ lần uống kế tiếp, bảng nhắc giờ | Như hiện nay | Nút ghi tắt, như hiện nay | "Chưa lưu được. Thử lại", không ghi lần nào | Bảng cảnh báo cả nhóm |
| Form có hộp thoại Bỏ thay đổi | Chưa sửa: Quay lại đóng ngay | Đang lưu: Quay lại không hỏi (lưu xong tự đóng) | Không đổi | Không có |
| Màn chờ lúc mở app | Không có | Vòng xoay sau 300 ms | Màn trạng thái lỗi như hiện nay | Không có |
| Ghi món, thư viện hỏng | Gợi ý "Gõ tên món…" như hiện nay | Như hiện nay | Dải báo lỗi ở chỗ kết quả thư viện | Không có |
| Khung quét | Không có | Tra mã: khung tạm dừng, đèn tắt | Lỗi quyền camera như hiện nay | Không có |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Thông báo nhỏ sau khi ghi nhiều lần | Đã ghi {N} lần uống |
| Như trên, có sản phẩm hết kho | Đã ghi {N} lần uống · Kho đã hết |
| Như trên, các sản phẩm thiếu kho đều chưa có hộp | Đã ghi {N} lần uống · Chưa có hộp |
| Hộp thoại, tiêu đề | Bỏ thay đổi? |
| Hộp thoại, nội dung | Những gì vừa nhập sẽ không được lưu. |
| Hộp thoại, nút | Ở lại · Bỏ thay đổi |
| Dải lỗi thư viện món | Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng. (giữ nguyên) |
| Nút đèn pin, trình đọc màn hình | Bật đèn pin · Tắt đèn pin |
| Gợi ý dưới khung quét | Đưa mã vạch vào khung |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] **Lời lẽ:** không có số hay lời về liều. Phản hồi chỉ báo việc đã ghi.
- [x] **Ẩn số calo:** dòng món gần đây ở mục D theo cài đặt như hiện nay.
- [x] **Số lần chạm:** ghi cả khung giờ vẫn là 1 lần chạm từ Hôm nay. Hoàn tác là 1 lần chạm.
- [x] **Trợ năng:**
  - chữ 200% không tràn;
  - nút 48 dp;
  - đèn pin có nhãn đọc theo trạng thái;
  - hộp thoại cuộn được;
  - dải lỗi đọc thành chữ.
- [x] **Quảng cáo:** không có; bảng cảnh báo giữ nguyên.
