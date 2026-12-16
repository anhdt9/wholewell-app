# Thiết kế UX: Giữ calo buổi tập theo cân nặng lúc ghi

Trạng thái: Đã duyệt  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/workout-weight.md](../specs/workout-weight.md)

Không thêm màn, ô, hộp thoại hay chữ. Chỉ đổi **số calo** ở những chỗ đang hiện calo buổi tập: số của buổi đã ghi không đổi khi người dùng sửa cân nặng trong Hồ sơ.

## Luồng người dùng

```mermaid
flowchart LR
  A[Ghi buổi tập] -->|lưu cân nặng lúc ghi| B[(Buổi tập)]
  C[Tôi → Hồ sơ: sửa cân nặng] -->|không đụng| B
  B --> D[Nhật ký, thẻ Năng lượng, sửa buổi tập: calo theo cân nặng đã lưu]
  C --> E[Buổi ghi sau, xem trước khi chọn hoạt động: theo cân nặng mới]
```

## Màn hình bị ảnh hưởng

| Màn | Chỗ hiện calo | Sau khi sửa cân nặng |
|---|---|---|
| Hôm nay (mọi ngày) | thẻ Năng lượng, dòng "Vận động" | buổi đã ghi giữ số cũ; mục tiêu calo vẫn theo Hồ sơ mới (như hiện nay) |
| Nhật ký | dòng buổi tập, "{n} kcal" | giữ số cũ |
| Ghi buổi tập, khi sửa một buổi đã ghi | số calo cạnh hoạt động | theo cân nặng đã lưu của buổi đó |
| Ghi buổi tập, khi thêm buổi mới | số calo cạnh hoạt động | theo cân nặng mới |

Wireframe không đổi. Ví dụ dòng ở Nhật ký, buổi ghi lúc nặng 70 kg, sau đó sửa Hồ sơ còn 66 kg:

```
Trước:  ▸ Đạp xe · 30 phút · 245 kcal   →  sửa cân nặng  →  ▸ Đạp xe · 30 phút · 231 kcal
Sau:    ▸ Đạp xe · 30 phút · 245 kcal   →  sửa cân nặng  →  ▸ Đạp xe · 30 phút · 245 kcal
```

## Trạng thái

- **Buổi ghi trước khi cập nhật app:** nhận cân nặng của Hồ sơ lúc cập nhật, nên số không đổi khi cập nhật.
- **Chưa có Hồ sơ:** như hiện nay (không hiện calo của hoạt động theo thư viện).
- **Hoạt động tự thêm:** như hiện nay (theo số calo một giờ người dùng nhập).

## Chữ

Không thêm chữ mới.
