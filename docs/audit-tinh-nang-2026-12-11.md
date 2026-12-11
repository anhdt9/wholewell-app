# Rà soát tính năng 11/12/2026: thêm, sửa, bỏ gì

Rà theo plan, AGENTS.md, status.md, đặc tả, mã nguồn và dữ liệu đóng gói của `main` sau PR #224. Không chạy app trên máy; các rà soát giao diện, hiệu năng, logic đã có báo cáo riêng (bảng "Đang mở" của [status.md](status.md)).

## Tóm tắt

| Ưu tiên | Việc | Loại |
|---|---|---|
| 0 | Ô nhập số hiểu "1.500" là 1,5 (ghi nước 1.500 ml thành 1,5 ml) | Sửa lỗi; đã sửa (status mục 196) |
| 1 | Tên tiếng Việt cho thư viện món: nay chỉ 90/7.553 món có tên tiếng Việt | Thêm (dữ liệu) |
| 2 | Chuẩn bị thử nghiệm kín: icon, 11 bài thử trên máy thật, Store | Thêm |
| 3 | Quyết các tính năng plan hứa mà chưa làm: giọng nói, mã vạch món, lịch tập, lịch món, "một hộp nhiều người" | Bỏ hoặc dời |
| 4 | Món tự soạn từ nguyên liệu (công thức nấu ở nhà) | Thêm |
| 5 | Tài liệu lệch thực tế: plan, handoff, status | Sửa |

## 1. Thêm

### 1.1 Tên tiếng Việt cho thư viện món (ưu tiên cao nhất)

Hiện trạng (`app/assets/food_library.db`, bản 2026.12.09-2):

- 7.553 món, trong đó chỉ **90 món có tên tiếng Việt** (1,2%) và **34 món Việt tự soạn**. Còn lại hiện tên tiếng Anh của USDA ("Milk, NFS", "Egg, whole, dried").
- Gõ không dấu ra rất ít: "sua" khớp 6 món, "trung" 8, "pho" 6, trong khi thư viện có hàng trăm loại sữa, trứng.
- Món quen thiếu hẳn: chả giò, rau muống (USDA có "egg roll" nhưng không có tên Việt).

Người dùng Việt ghi món bằng tiếng Việt, nên đây là chỗ dễ bỏ app nhất. Việc ghi món là dữ liệu nền của mọi con số vi chất.

Đề xuất:
- Dịch tên cho khoảng 500–1.000 món hay ăn nhất (rau, thịt, cá, trứng, sữa, gạo, trái cây, đồ uống), kèm tên gọi khác Bắc/Nam (đã có cột `aliases_vi`).
- Thêm món Việt tự soạn từ nguyên liệu USDA, mục tiêu khoảng 100 món (plan mục 6: "30 món Việt đầu" chưa làm).
- Số liệu vẫn chỉ từ USDA; tên là bản dịch tự viết nên không vướng nguồn. Làm trong `tools/build_food_library.py`, cần đặc tả ngắn (danh sách, cách chọn món, cách kiểm).

### 1.2 Chuẩn bị thử nghiệm kín

- **Icon:** vẫn là logo mặc định của Flutter (đang chờ chủ dự án).
- **[Checklist thử nghiệm kín](closed-beta-checklist.md):** 11 bài thử trên máy thật chưa đánh dấu. Gồm mở app trước lần mở khóa đầu, đổi khóa màn hình, 2 năm dữ liệu, 30 nhãn thật, 50 mã vạch hàng mua ở Việt Nam, nhắc giờ 7 ngày trên vài hãng, Google Drive với OAuth thật. Một số đã thử rải rác trên máy ảo, S24 (status.md), nhưng checklist chưa cập nhật.
- **Store:** phiên bản còn `0.1.0+1`, chưa có ảnh Store, mô tả, chính sách quyền riêng tư đăng trên web (Play bắt buộc cho app sức khỏe).
- Google Play cần ít nhất 12 người thử liên tục 14 ngày: nên tìm người từ bây giờ.

### 1.3 Món tự soạn từ nguyên liệu

Hiện chỉ "Nhập theo nhãn" (gõ số trên bao bì). Món nấu ở nhà (canh, kho, xào) không có nhãn, nên người dùng phải chọn món gần giống hoặc ghi từng nguyên liệu. Đề xuất: tạo món từ nhiều nguyên liệu trong thư viện, mỗi nguyên liệu kèm gam, lưu để ghi lại. Cần đặc tả và thiết kế. Nên làm sau 1.1, vì nguyên liệu phải tìm được bằng tiếng Việt.

### 1.4 Việc đã có trong bảng "Đang mở"

Không lặp lại chi tiết, chỉ nhắc còn mở: nút xuất nhật ký lỗi (cần đặc tả), lọc thư viện DSLD, đo khung hình trên máy, test bằng drift thật, chỉ build arm64 (chờ quyết).

## 2. Bỏ hoặc dời (cần chủ dự án quyết)

Plan mục 2 ghi những việc sau ở giai đoạn 1, nhưng chưa có mã nào:

| Tính năng | Hiện trạng | Đề xuất | Lý do |
|---|---|---|---|
| Ghi món bằng giọng nói | Chưa có | **Bỏ khỏi giai đoạn 1** | ML Kit tiếng Việt còn beta (plan mục 6); thư viện chưa có tên Việt thì nói ra cũng không tìm thấy |
| Quét mã vạch món ăn | Chỉ có cho bổ sung (DSLD) | **Bỏ** | Thư viện không có nhóm hàng đóng gói của USDA (Branded, rất lớn); hàng bán ở Việt Nam hầu như không có trong USDA. Đã có "Nhập theo nhãn" |
| Lịch kế hoạch đợt 4 (lịch tập) | Chưa làm, chưa có bảng | **Dời sau thử nghiệm kín** | Cần bảng mới, nhắc giờ, trạng thái từng ngày; giá trị thấp hơn ghi món |
| Lịch kế hoạch đợt 5 (lịch món ăn) | Chưa làm | **Dời sau thử nghiệm kín** | Như trên; dễ bị hiểu là gợi ý thực đơn, trong khi app không gợi ý thực đơn |
| Gia đình: một hộp nhiều người | Chưa có | **Dời sang giai đoạn 2**, làm cùng nhiều hồ sơ | Một hộp chia nhiều người đổi cách trừ kho và ngày hết; tách lẻ thì làm hai lần |

Bỏ hay dời thì sửa plan mục 2 và đặc tả planner (mục "Chia đợt") cho khớp.

## 3. Sửa

### 3.1 Tài liệu lệch thực tế

- **Plan mục 4, "Nhắc giờ":** còn ghi "Đã uống" trên thông báo mở app, không ghi trong nền. Thực tế từ ADR 0016: ghi nền trên Android 12 trở lên.
- **Plan mục 6, bảng kiểm sớm:** còn "chưa làm, chưa thử" cho các bài đã thử một phần (nhắc giờ khi app đóng, ghi nền). Nên ghi kết quả hoặc trỏ sang status.md.
- **[handoff.md](handoff.md):** cập nhật 30/11/2026, trỏ "mục 65 là mục mới nhất" (nay là 195); việc tiếp theo trong đó (PR 7, PR 8) đã xong hoặc đổi. Người mới đọc sẽ hiểu sai.
- **[status.md](status.md):** mục "Việc tiếp theo (theo thứ tự)" thực ra là nhật ký 195 việc đã xong, dài khoảng 1.000 dòng. Đề xuất đổi tên thành "Đã làm (nhật ký)", và đặt một danh sách ngắn việc tiếp theo thật ở đầu tệp.

### 3.2 Lỗi trong app: dấu chấm phân cách nghìn

Mọi ô nhập số đổi dấu phẩy thành dấu chấm rồi đọc dấu chấm là dấu thập phân. Người Việt viết "1.500" nghĩa là một nghìn năm trăm, nhưng app hiểu là 1,5:

- **Ghi nước:** gõ "1.500" ml thì ghi 1,5 ml (`water_log_screen.dart`).
- **Calo của 1 giờ:** lỗi "Nhập số lớn hơn 0, tối đa 2.000" tự mời gõ "2.000", và app lưu 2 kcal (`custom_activity_form_screen.dart`, vừa làm ở PR #224).
- Cùng cách đọc ở: thời lượng buổi tập, lượng uống khi đặt lịch, nhập theo nhãn món, chiều cao, cân nặng.

Đề xuất một hàm đọc số dùng chung: dấu phẩy là thập phân; dấu chấm theo sau đúng 3 chữ số (vd. "1.500", "2.000") là phân cách nghìn; còn lại như cũ. Là sửa lỗi, không đổi giao diện, không cần đặc tả. **Nên làm ngay**, trước cả mục 1.1, vì ghi sai lượng mà không báo gì.

## 4. Giữ nguyên

Không thấy tính năng nào nên gỡ khỏi app hiện có. Các tính năng có vẻ thừa đều do chủ dự án đã chốt có lý do: AI tách nhãn trên máy (quyết 28/11/2026), hai chiều đặt lịch uống (planner), nước vừa ghi nhanh vừa có thời gian biểu (quyết 10/12/2026).
