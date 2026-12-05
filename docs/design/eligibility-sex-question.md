# Thiết kế UX: Hỏi giới tính ở bước Điều kiện, nam không bị hỏi mang thai

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt; chủ dự án duyệt 05/12/2026 -->
Đặc tả: [docs/specs/eligibility-sex-question.md](../specs/eligibility-sex-question.md)
Bổ sung cho: [thiết kế điều kiện dùng app](eligibility-caution-water.md). Chỗ nào khác nhau thì theo tệp này.

## Luồng người dùng

```mermaid
flowchart TD
  W[Chào mừng] --> E[Điều kiện 1/3]
  E -->|từ 18 tuổi; Nam, hoặc Nữ trả lời Không| C[Đồng ý 2/3]
  E -->|dưới 18 tuổi, hoặc Nữ trả lời Có| N[Chưa dùng được]
  N -->|Quay lại| E
  C --> H[Hồ sơ cơ thể 3/3, không hỏi lại giới tính]
  H --> T[Hôm nay]
```

## Danh sách màn hình

| Màn | Thay đổi | Vào từ | Ra tới |
|---|---|---|---|
| Điều kiện (1/3) | Thêm "Giới tính sinh học"; câu mang thai chỉ hiện khi chọn Nữ | Chào mừng | Đồng ý, Chưa dùng được |
| Xác nhận điều kiện (nâng cấp dữ liệu cũ) | Như trên, điền sẵn tuổi và giới tính đã khai | Mở app | Đồng ý, Chưa dùng được |
| Chưa dùng được | Nam: câu chữ không nhắc mang thai | Điều kiện | Điều kiện |
| Hồ sơ cơ thể (3/3) | Bỏ ô giới tính | Đồng ý | Hôm nay |

Màn Đồng ý không đổi.

## Wireframe

### Điều kiện (1/3): chưa chọn giới tính

```
┌──────────────────────────────┐
│ ←                        1/3 │
├──────────────────────────────┤
│ Vài câu để chọn mức tham     │
│ chiếu phù hợp.               │
│                              │
│ [ Tuổi                     ] │
│                              │
│ Giới tính sinh học           │
│ [     Nam     |     Nữ     ] │
│                              │
│ Đang dùng thuốc theo chỉ     │
│ định của bác sĩ, hoặc có     │
│ bệnh mạn tính (…)?           │
│ [     Có      |    Không   ] │
│                              │
│ [        Tiếp tục          ] │  ← tắt
└──────────────────────────────┘
```

### Điều kiện (1/3): đã chọn Nữ

```
┌──────────────────────────────┐
│ ←                        1/3 │
├──────────────────────────────┤
│ Vài câu để chọn mức tham     │
│ chiếu phù hợp.               │
│                              │
│ [ Tuổi              30     ] │
│                              │
│ Giới tính sinh học           │
│ [     Nam     |   ✓ Nữ     ] │
│                              │
│ Đang mang thai hoặc cho      │  ← chỉ khi chọn Nữ
│ con bú?                      │
│ [     Có      |    Không   ] │
│                              │
│ Đang dùng thuốc theo chỉ     │
│ định của bác sĩ, hoặc có     │
│ bệnh mạn tính (…)?           │
│ [     Có      |    Không   ] │
│                              │
│ [        Tiếp tục          ] │
└──────────────────────────────┘
```

- Thứ tự: Tuổi → Giới tính sinh học → (Nữ) mang thai, cho con bú → thuốc, bệnh mạn tính.
- "Giới tính sinh học" là thanh hai ô "Nam | Nữ", giống ô ở Tôi → Hồ sơ; không chọn sẵn.
- Chọn Nữ: câu mang thai hiện ngay dưới, đẩy câu cuối xuống. Chọn Nam: câu đó ẩn và câu trả lời không được xét.
- Đổi Nữ → Nam → Nữ trong cùng lần làm: câu trả lời mang thai đã chọn vẫn còn.
- "Tiếp tục" bật khi đã có tuổi hợp lệ, giới tính, câu thuốc và bệnh mạn tính; nếu là Nữ thì thêm câu mang thai.
- Quay lại từ Đồng ý hoặc Chưa dùng được: giữ nguyên mọi ô đã chọn.

### Xác nhận điều kiện (nâng cấp dữ liệu cũ)

- Cùng bố cục, tiêu đề "Xác nhận điều kiện", không có số bước.
- Tuổi và giới tính điền sẵn từ hồ sơ cũ (nếu có), sửa được. Hai câu Có/Không không chọn sẵn.

### Chưa dùng được: Nam dưới 18 tuổi

```
┌──────────────────────────────┐
│                              │
│ WholeWell hiện dành cho      │
│ người từ 18 tuổi. Hãy hỏi    │
│ bác sĩ hoặc dược sĩ về dinh  │
│ dưỡng và thực phẩm bổ sung.  │
│                              │
│ [        Quay lại          ] │
└──────────────────────────────┘
```

- Nữ (dưới 18 tuổi, mang thai hoặc cho con bú): giữ câu chữ hiện có.
- Luồng nâng cấp giữ dòng "Trên máy vẫn còn dữ liệu cũ." và nút "Xóa toàn bộ dữ liệu".

### Hồ sơ cơ thể (3/3)

```
┌──────────────────────────────┐
│                          3/3 │
├──────────────────────────────┤
│ [ Chiều cao             cm ] │
│ [ Cân nặng              kg ] │
│                              │
│ Mức vận động                 │
│ ○ …                          │
│ ○ …                          │
│ ○ …                          │
│ ○ …                          │
│ Phút vận động mạnh tính gấp  │
│ đôi. …                       │
│ Mặc định hiện số calo; …     │
│                              │
│ [          Xong            ] │
└──────────────────────────────┘
```

- Không có ô giới tính và không hiện lại giá trị đã chọn. Chọn nhầm thì sửa ở Tôi → Hồ sơ.
- "Xong" bật khi chiều cao, cân nặng, mức vận động hợp lệ.
- Dữ liệu tạo trước bản này, dừng ở 3/3, chưa có giới tính: hiện ô giới tính như hiện nay (đầu màn) và "Xong" cần cả ô đó.

### Tôi → Hồ sơ

Không đổi thêm. Khung "Nếu bạn mang thai hoặc cho con bú…" chỉ hiện khi giới tính đang chọn là Nữ (đã làm).

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Điều kiện | Chưa chọn đủ: "Tiếp tục" tắt | Không có | Tuổi sai: "Nhập tuổi từ 1 đến 120." dưới ô (như cũ) | Không có |
| Xác nhận điều kiện | Dữ liệu cũ chưa có giới tính: hai ô không chọn | Như cũ | Như cũ | Không có |
| Chưa dùng được | Không có | Nâng cấp, đang xóa: nút khóa (như cũ) | Như cũ | Không có |
| Hồ sơ cơ thể | Chưa nhập đủ: "Xong" tắt | Đang lưu: các ô khóa (như cũ) | "Chưa lưu được. Thử lại" (như cũ) | Chiều cao, cân nặng ngoài khoảng thường gặp: dòng nhắc dưới ô (như cũ) |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Điều kiện, nhãn giới tính | "Giới tính sinh học" (chuỗi có sẵn) |
| Điều kiện, hai ô | "Nam", "Nữ" (chuỗi có sẵn) |
| Điều kiện, câu mang thai | "Đang mang thai hoặc cho con bú?" (giữ) |
| Chưa dùng được, Nam | "WholeWell hiện dành cho người từ 18 tuổi. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung." (mới) |
| Chưa dùng được, Nữ | "WholeWell hiện dành cho người từ 18 tuổi, không mang thai, không cho con bú. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung." (giữ) |

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn
- [x] Ẩn số calo được tôn trọng (các màn này không hiện số calo)
- [x] Số lần chạm: Nam bớt một câu; Nữ không thêm, vì giới tính chỉ chuyển từ 3/3 lên 1/3
- [x] Cỡ chữ 200%, vùng chạm 48 dp, tương phản AA (`ui_m3_layout_test.dart` dựng các màn này ở chữ 200%, `pumpApp` kiểm trợ năng)
- [x] Không quảng cáo
