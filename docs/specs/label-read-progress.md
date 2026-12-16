# Đặc tả: Báo tiến độ khi đọc nhiều ảnh nhãn

Trạng thái: Nháp  <!-- Nháp | Đã duyệt -->
Thiết kế UX: [docs/design/label-read-progress.md](../design/label-read-progress.md) (viết sau khi đặc tả được duyệt)
Thứ tự MVP: việc còn treo của [rà soát Flutter 08/12/2026](../audit-flutter-best-practices-2026-12-08.md), mục 9.3 ("báo tiến độ OCR nhiều ảnh (`1/n`)").

## Mục tiêu

Khi người dùng bấm "Đọc thông tin" với nhiều ảnh nhãn, app chỉ hiện "Đang đọc chữ trên {n} ảnh..." và một thanh chạy không biết bao giờ xong. Mỗi ảnh đọc hai lần (cả ảnh, rồi vùng bảng phóng to), nên ba, bốn ảnh có thể mất vài giây trên máy tầm trung. Cần cho người dùng thấy app đang ở ảnh thứ mấy, để họ biết app không bị treo.

## Người dùng và tình huống

- Chụp hai, ba mặt lọ (mặt trước, bảng thành phần, phần cảnh báo), bấm "Đọc thông tin", chờ trên màn Thêm sản phẩm.
- Dùng trình đọc màn hình: cần nghe được tiến độ mà không bị đọc dồn dập.

## Hiện trạng

- `ScanProductViewModel.analyzeImages` gọi `OcrService.recognizeLabelFromImages(paths)` một lần; dịch vụ đọc lần lượt từng ảnh (`recognizeLabelFromImage`), rồi nối kết quả (`OcrLabelResult.combine`).
- Trong lúc đọc, thẻ kết quả ở màn Thêm sản phẩm hiện `scanReading` ("Đang đọc chữ trên {count} ảnh...") và `LinearProgressIndicator` không xác định. Nút "Đọc thông tin", nút bỏ ảnh, các cách thêm khác bị khóa (`busy`).
- Không có giới hạn số ảnh.

## Ràng buộc

- Đọc chữ vẫn chỉ trên máy (ML Kit), không đổi cách đọc, cách nối, kết quả.
- ViewModel không import `material_ui`; widget không gọi `OcrService` (luật kiến trúc).
- Không thêm nút hủy trong lần này (xem Ngoài phạm vi).

## Nguồn

Không có số hay quy tắc chuẩn. Đây là quy tắc giao diện của app.

## Thiết kế kỹ thuật

### 1. Đếm ảnh trong ViewModel

- `analyzeImages` tự lặp qua ảnh: với ảnh thứ `i` (đếm từ 1), đặt `readingImage = i`, báo đổi, gọi `recognizeLabelFromImage(path)`; xong mọi ảnh thì `OcrLabelResult.combine(...)` như dịch vụ đang làm. Kết quả giống hệt cách hiện nay.
- Getter mới: `int readingImage` (0 khi không đọc), `int readingTotal` (số ảnh của lần đọc). Giữ `recognizeLabelFromImages` trong interface (dịch vụ khác, test đang dùng) hoặc bỏ nếu không còn nơi gọi.
- Màn bị đóng giữa chừng (`_disposed`): dừng trước ảnh kế tiếp, không đọc tiếp.

### 2. Chữ và thanh tiến độ

- Một ảnh: chữ như hiện nay ("Đang đọc chữ trên ảnh...", sửa chuỗi cho số ít), thanh không xác định.
- Từ hai ảnh: "Đang đọc ảnh {i}/{n}...". Thanh **xác định**, đầy tới `(i - 1) / n` (số ảnh đã xong), nhảy khi xong mỗi ảnh (câu hỏi 1).
- Trình đọc màn hình: dòng chữ là vùng tự đọc khi đổi (`liveRegion`), đọc một lần mỗi ảnh.

### 3. Lỗi và biên

- Một ảnh lỗi: đọc tiếp các ảnh còn lại (như hiện nay, `combine` bỏ ảnh lỗi); tiến độ vẫn đếm ảnh đó.
- Mọi ảnh lỗi: báo lỗi như hiện nay.
- Ảnh cuối xong: thanh và chữ biến mất cùng lúc mở màn xác nhận, như hiện nay.

## Tiêu chí đạt

- [ ] Hai ảnh trở lên: thẻ hiện "Đang đọc ảnh 1/n...", rồi 2/n… theo đúng ảnh đang đọc.
- [ ] Một ảnh: chữ không có "1/1".
- [ ] Kết quả đọc (hàng chữ, hàng không chắc, vùng ảnh) giống hệt cách đọc cũ với cùng ảnh.
- [ ] Đóng màn giữa chừng: không đọc ảnh kế tiếp.
- [ ] Trình đọc màn hình đọc dòng tiến độ khi đổi; chữ 200% không tràn.

## Ngoài phạm vi

- Nút hủy khi đang đọc.
- Đọc song song nhiều ảnh, làm nhanh hơn.
- Giới hạn số ảnh.
- Tiến độ trong từng ảnh (lần đọc thứ hai).

## Câu hỏi còn mở

1. **Thanh tiến độ: xác định hay không?** Đề xuất: **xác định**, nhảy theo số ảnh đã xong (0, 1/3, 2/3), vì cùng với chữ "ảnh 2/3" nó cho thấy còn bao nhiêu. Nhược điểm: lúc đọc ảnh đầu, thanh đứng ở 0. Cách khác: giữ thanh chạy không xác định, chỉ đổi chữ.
