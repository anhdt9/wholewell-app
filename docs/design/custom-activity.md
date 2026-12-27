# Thiết kế UX: Hoạt động tự thêm

Trạng thái: Đã duyệt (11/12/2026, chủ dự án duyệt)  <!-- Nháp | Đã duyệt -->
Đặc tả: [docs/specs/custom-activity.md](../specs/custom-activity.md)

Ảnh mẫu dựng bằng chính thành phần của app (biểu mẫu toàn màn hình, dòng chọn, công tắc). Số calo trong ảnh là ví dụ.

![Màn Thêm buổi tập: chưa có, đã có hoạt động của bạn, tìm không thấy, nền tối](custom-activity/man-them-buoi-tap.png)

![Biểu mẫu thêm, tên trùng, sửa, đang bật Ẩn số calo](custom-activity/bieu-mau.png)

![Máy hẹp 320 dp, chữ 200%](custom-activity/kiem-co-chu.png)

## Khác đặc tả (chủ dự án duyệt 11/12/2026, đã ghi vào đặc tả)

1. **Chỗ đặt "Thêm hoạt động":** dòng này là dòng cuối của nhóm **"Hoạt động của bạn"**, nằm ngay dưới "Gần đây", không nằm ở cuối cả màn.
   - Đặc tả ghi "cuối danh sách". Nhưng danh sách có 57 hoạt động, đặt ở cuối thì phải cuộn rất xa mới thấy.
   - Nhóm "Hoạt động của bạn" luôn hiện, kể cả khi chưa có hoạt động nào; lúc đó nhóm chỉ có dòng "Thêm hoạt động".
2. **Đang bật "Ẩn số calo":** biểu mẫu không có ô calo, danh sách không hiện số calo. Hoạt động thêm lúc đó không có số calo, sửa lại sau được.

## Luồng người dùng

```mermaid
flowchart LR
  A[Thêm buổi tập] -->|Thêm hoạt động| F[Biểu mẫu Thêm hoạt động]
  A -->|tìm, không thấy| S[Màn tìm: Thêm “chữ đang gõ”] --> F
  F -->|Lưu| A2[Thêm buổi tập: hoạt động mới đã chọn]
  A -->|⋮ trên dòng của bạn → Sửa| E[Biểu mẫu Sửa hoạt động]
  E -->|Lưu| A
  E -->|Xóa hoạt động| A3[Thêm buổi tập: báo Đã xóa, Hoàn tác]
  A -->|⋮ → Xóa| A3
```

## Danh sách màn hình

| Màn | Mục đích | Vào từ | Ra tới |
|---|---|---|---|
| Thêm buổi tập (đã có) | Thêm nhóm "Hoạt động của bạn", dòng "Thêm hoạt động" | Nút + ở Hôm nay, Nhật ký | Biểu mẫu thêm, sửa |
| Màn tìm hoạt động (đã có) | Tìm cả hoạt động của bạn; không thấy thì có nút thêm | Ô tìm của màn Thêm buổi tập | Biểu mẫu thêm (điền sẵn tên) |
| Thêm hoạt động (mới) | Tên, mức gắng sức, calo của 1 giờ, tập tăng cơ | Dòng "Thêm hoạt động", nút ở màn tìm | Thêm buổi tập |
| Sửa hoạt động (mới) | Như trên, thêm "Xóa hoạt động" | ⋮ → Sửa | Thêm buổi tập |

## Wireframe

### Thêm buổi tập

```
│ ✕  Thêm buổi tập                    Lưu │
│ [Thời lượng  60                   phút] │
│ [🔍 Tìm hoạt động                      ] │
│ Pickleball: 400 kcal (số bạn nhập)       │  ← dòng tóm tắt khi chọn hoạt động của bạn
│ [🕒 Giờ                         17:30 ✎] │
│ Gần đây                                  │
│ ○ Đi bộ nhanh · 230 kcal               🚶│
│ Hoạt động của bạn                        │
│ ● Pickleball · 400 kcal                ⋮ │
│ ○ Bơi ở hồ gần nhà · Chưa có số calo   ⋮ │
│ [+] Thêm hoạt động                     › │
│     Hoạt động chưa có trong danh sách    │
│ Hoạt động khác                           │
│ ○ Cầu lông phong trào · 358 kcal …       │
```

- Dòng hoạt động của bạn giống dòng thư viện: chạm để chọn, dòng phụ là calo theo thời lượng đang nhập. Đuôi dòng là nút ⋮ với hai việc "Sửa" và "Xóa", thay cho biểu tượng loại hoạt động.
- Dòng phụ ghi "Chưa có số calo" khi hoạt động không có số calo.
- Khi chọn hoạt động của bạn, dòng tóm tắt ghi thêm "(số bạn nhập)".
- Màn tìm có cả hoạt động của bạn. Không có kết quả thì dưới câu "Không có hoạt động khớp." có nút "Thêm “{chữ đang gõ}”".
- Màn Sửa buổi tập (đã có): ô chọn hoạt động cũng có hoạt động của bạn.

### Biểu mẫu Thêm hoạt động, Sửa hoạt động

```
│ ✕  Thêm hoạt động                   Lưu │
│ [Tên hoạt động  Pickleball             ] │
│ Mức gắng sức                             │
│ ○ Nhẹ   Không tính vào phút vận động     │
│ ● Vừa   Tính vào phút vận động vừa       │
│ ○ Mạnh  Mỗi phút tính bằng 2 phút vận    │
│         động vừa                         │
│ [Calo của 1 giờ  400              kcal] │
│  Không bắt buộc. Số bạn tự nhập, app     │
│  không kiểm; để trống thì buổi tập không │
│  có số calo.                             │
│ [Tập tăng cơ                        ( )] │
│  Ngày có buổi tập này được đếm vào số    │
│  ngày tập tăng cơ                        │
│ [Có cả vận động liên tục            ( )] │ ← chỉ khi bật Tập tăng cơ (27/12/2026)
│  Như đi nhanh, đạp xe. Tắt thì không     │
│  cộng vào phút vận động                  │
│ [🗑 Xóa hoạt động]          ← chỉ khi sửa │
```

- Mặc định khi thêm: mức Vừa, ô calo trống, công tắc tắt. Tên điền sẵn chữ đang gõ nếu mở từ màn tìm.
- "Lưu" luôn bật. Bấm Lưu mà ô nào sai thì báo lỗi ngay dưới ô đó, không đóng biểu mẫu.
- Lưu xong quay lại màn Thêm buổi tập, hoạt động vừa thêm được chọn sẵn. Khi sửa, màn Thêm buổi tập giữ hoạt động đang chọn.
- Đóng bằng ✕ khi đã sửa gì đó thì hỏi "Bỏ thay đổi?" như mọi biểu mẫu.
- Xóa (từ biểu mẫu hay ⋮): xóa ngay, không hỏi. Màn Thêm buổi tập hiện "Đã xóa Pickleball" kèm "Hoàn tác", như xóa mục ở Nhật ký.
  - Hoạt động đã có buổi tập thì chỉ ẩn khỏi danh sách; Nhật ký vẫn hiện tên và số calo.
  - Hoạt động đang được chọn mà bị xóa thì bỏ chọn.

## Trạng thái

| Màn | Trống | Đang xử lý | Lỗi | Cảnh báo |
|---|---|---|---|---|
| Thêm buổi tập | Chưa có hoạt động của bạn: nhóm chỉ có dòng "Thêm hoạt động" | Như hiện nay | Như hiện nay | — |
| Biểu mẫu | Mặc định như trên | "Lưu" thành vòng quay, ✕ tắt | Dưới ô: tên trống, tên trùng, calo sai; lưu lỗi: hộp thoại "Chưa lưu được" như các biểu mẫu khác | — |

## Nội dung chữ

| Vị trí | Chữ hiển thị |
|---|---|
| Tiêu đề nhóm | "Hoạt động của bạn" |
| Dòng thêm | "Thêm hoạt động"; dòng phụ "Hoạt động chưa có trong danh sách" |
| Nút ở màn tìm | "Thêm “{chữ}”" |
| Menu ⋮ | "Sửa", "Xóa"; nhãn trợ năng "Việc khác với {tên}" |
| Dòng phụ không có calo | "Chưa có số calo" |
| Dòng tóm tắt | "{tên}: {kcal} kcal (số bạn nhập)" |
| Tiêu đề biểu mẫu | "Thêm hoạt động", "Sửa hoạt động" |
| Ô tên | "Tên hoạt động"; lỗi "Nhập tên hoạt động", "Đã có hoạt động tên này" |
| Mức gắng sức | "Nhẹ: Không tính vào phút vận động"; "Vừa: Tính vào phút vận động vừa"; "Mạnh: Mỗi phút tính bằng 2 phút vận động vừa" |
| Ô calo | "Calo của 1 giờ", hậu tố "kcal"; gợi ý "Không bắt buộc. Số bạn tự nhập, app không kiểm; để trống thì buổi tập không có số calo."; lỗi "Nhập số lớn hơn 0, tối đa 2.000" |
| Công tắc | "Tập tăng cơ"; dòng phụ "Ngày có buổi tập này được đếm vào số ngày tập tăng cơ" |
| Công tắc thứ hai (27/12/2026, [kiem-toan-dinh-duong-quyet-dinh](kiem-toan-dinh-duong-quyet-dinh.md)) | "Có cả vận động liên tục"; dòng phụ "Như đi nhanh, đạp xe. Tắt thì không cộng vào phút vận động". Đang tắt thì dòng phụ của Vừa và Mạnh là "Chỉ tính ngày tập tăng cơ" |
| Nút xóa | "Xóa hoạt động"; báo "Đã xóa {tên}" kèm "Hoàn tác" |

## Thành phần

Dùng lại `FormDialog`, `RadioRow`, `SwitchRow`, `RowMenuButton`, `ListRow`, `DestructiveCard`, `GroupCardSlice`, ô nhập như ô "Thời lượng". Không thêm thành phần mới.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Lời lẽ đúng vai tham chiếu, không viết tắt chuẩn (không hiện MET; mức gắng sức giải thích bằng cách app đếm phút)
- [x] Ẩn số calo được tôn trọng (không có ô calo, không hiện số calo)
- [x] Tối đa 3 lần chạm cho thao tác chính (Thêm hoạt động → nhập → Lưu; hoạt động mới được chọn sẵn)
- [x] Cỡ chữ 200%, vùng chạm 32 dp, tương phản AA (ảnh thứ ba)
- [x] Không quảng cáo ở màn cảnh báo
