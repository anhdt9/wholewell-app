# Bàn giao công việc

Cập nhật 30/11/2026. Dành cho người (hoặc agent) nhận tiếp dự án WholeWell. Đọc theo thứ tự:
1. tệp này;
2. [AGENTS.md](../AGENTS.md): quy tắc bắt buộc;
3. [status.md](status.md): đã xong, việc tiếp theo; mục 65 là mục mới nhất;
4. [architecture.md](architecture.md): kiến trúc hiện tại;
5. [refactor-plan.md](refactor-plan.md): phần còn lại là PR 7, 8;
6. [plan.md](plan.md);
7. [design/mvp-overview.md](design/mvp-overview.md).

## 1. Dự án trong một đoạn

WholeWell là app tham chiếu dinh dưỡng cho người Việt, miễn phí, mọi dữ liệu nằm trên máy. App so lượng vi chất từ thức ăn và thực phẩm bổ sung với chuẩn Mỹ. Chuẩn dùng:
- NASEM: RDA/AI, UL, EER, AMDR;
- Dietary Guidelines 2025–2030 cho đường bổ sung;
- 2024 Compendium;
- Physical Activity Guidelines;
- hệ số đổi đơn vị của FDA.

App cũng quản lý kho và lịch uống bổ sung, và cảnh báo khi vượt giới hạn an toàn.

- **Người dùng MVP:** người khỏe mạnh từ 18 tuổi, không mang thai, không cho con bú. Người dùng thuốc theo chỉ định hoặc có bệnh mạn tính dùng **chế độ thận trọng**.
- Không máy chủ, không SDK phân tích hay báo lỗi, không quảng cáo.
- **AI tạo sinh chỉ chạy trên máy:** Gemini Nano qua Android AICore (`LabelAiService`, `LabelGenAiExtractor.kt`) gợi ý tách thành phần từ chữ OCR trên nhãn; người dùng xác nhận từng dòng. Chủ dự án quyết giữ tính năng này ngày 28/11/2026. Đừng gỡ.

## 2. Trạng thái (30/11/2026)

- **MVP:** mọi việc trong [status.md](status.md) (việc 1–19) đã gộp vào `main`.
- **Tái cấu trúc theo [refactor-plan.md](refactor-plan.md)** (bản 15, đã duyệt 28/11/2026): giai đoạn 0 tới 6 đã xong.
  - App theo MVVM của Flutter App Architecture Guide. Màn trong `app/lib/ui/<tính năng>/` nhận ViewModel (`ChangeNotifier`, `Command`, `Result`) qua constructor.
  - Định tuyến bằng `go_router`. Chữ trên giao diện lấy từ ARB.
  - `AppState`, `DiaryController`, `DbSessionController`, `AppScope` đã xóa (PR #90).
  - Gốc lắp ghép duy nhất là `AppBootstrap` ([app/lib/config/bootstrap.dart](../app/lib/config/bootstrap.dart)): tạo và hủy mọi service, repository, hiện thực `SessionLifecycle`. [dependencies.dart](../app/lib/config/dependencies.dart) gắn chúng vào cây bằng `provider`.
  - Việc ở mức app (vòng đời, thao tác từ thông báo, đồng bộ nhắc giờ, mốc 0 giờ) nằm ở `AppCoordinator`.
- **PR tái cấu trúc gần nhất:** [#92](https://github.com/anhdt9/wholewell-app/pull/92) (6.10) đã gộp, CI qua cả 8 nhóm. PR đổi interface nền tảng cũ thành service:

  | Trước | Sau |
  |---|---|
  | `NotificationScheduler` | `NotificationService` |
  | `OcrEngine` | `OcrService` (bỏ phần AI nhãn) |
  | `BackupFileProvider` | `BackupFileService` |
  | `GoogleAuth`, `BackupProvider`, `DrivePendingDeleteStore` | chuyển vào `data/services/drive/`; `BackupProvider` đổi tên `DriveBackupFiles` |

  Trên máy ảo Android 15, đã thử nhắc giờ, khôi phục tệp với mã sai và mã đúng, màn đồng ý Drive, đổi ngày, Chi tiết chất và các màn cài đặt. Khi từ chối quyền camera ở Thêm sản phẩm, khung quét còn hiện lỗi bằng tiếng Anh. Tìm theo tên vẫn hoạt động. Kết quả chi tiết ở [status.md, mục 65](status.md).
- **Còn thử tay trên máy thật:**
  - status.md việc 1: mở app trước lần mở khóa đầu sau khởi động lại; đổi hoặc xóa khóa màn hình; 2 năm dữ liệu;
  - việc 19: kiểm thử trực quan, chụp ảnh Store;
  - các PR từ 6.8b tới 6.10 chưa thử trên S24, vì mất kết nối adb. 6.9a tới 6.9c đã thử trên máy ảo Android 15 (status.md mục 61–63).

## 3. Việc tiếp theo, theo thứ tự

1. **Thử trên S24** khi chủ dự án báo "đt rảnh": phần còn nợ từ 6.8b tới 6.10. Bản dev trên S24 có thể đang tắt Bữa sáng (do lần thử 6.8b); bật lại trong Giờ trong ngày.
2. **PR 7, hiệu năng** (refactor-plan mục 5): từ thư mục `app/`, chạy `python ../tools/perf/run_perf.py --flavor dev --flutter <flutter> --adb <adb> --device <serial-S24>`. Script gọi Flutter trong thư mục hiện hành và mặc định chọn prod nếu thiếu `--flavor dev`. So kết quả với mốc trong `docs/perf/`, ghi rõ flavor và xử lý chỗ vượt mục tiêu. PR chạm hiệu năng dán bảng số đo trước và sau vào mô tả.
   - Lưu ý: từ PR #90, mốc `today_ready` đánh dấu ngay sau khi mở CSDL, vì không còn lần nạp nhật ký của `DiaryController`; màn Hôm nay tự đọc qua cache. Số đo đầu tiên sau PR này có thể sớm hơn mốc cũ vì lý do đó.
3. **PR 8, rút khung:**
   - `tools/new_feature.dart` tạo `XViewModel`, `XScreen`, bản giả, test, ARB;
   - hướng dẫn tách `app_core`, `design_system`, `platform_bridge`, CI và `AGENTS.md` thành khung cho dự án khác.

   Mục 7.5 của plan (tách repo khung) chủ dự án quyết trước khi làm.
4. **Chủ dự án làm, trước bản phát hành đầu:** tạo khóa tải lên, GitHub secrets, các Android OAuth client, chuyển bản đang cài sang khóa mới. Các bước ở status.md, việc 27.

## 4. Kiến trúc cần biết khi sửa code

Chi tiết ở [architecture.md](architecture.md) và [adr/](adr/README.md). Những điểm dễ làm sai:

- **Luật phụ thuộc** (test kiểm toán `app/test/architecture_rules_test.dart`, danh sách vi phạm chỉ được giảm):
  - Widget không import `data/`.
  - ViewModel không import `material_ui`, `flutter/widgets.dart`, `journal_db.dart`, `provider`.
  - Thư mục tính năng không import `provider`; chỉ `routing/` đọc phụ thuộc bằng `context.read` rồi tạo ViewModel trong `ChangeNotifierProvider(create:)`.
  - Chỉ `config/bootstrap.dart` tạo kết nối CSDL và phiên.
  - `lib/ui` không có chuỗi tiếng Việt viết cứng, trừ 2 giá trị ghi vào CSDL.
  - Thời gian chỉ lấy từ `clock.now()`.
- **Repository không biết nhau:** phần ghép nằm ở use case, ViewModel hoặc `AppCoordinator`. Ngày đang xem ở `ViewedDayRepository`.
- **Làm mới dữ liệu** (ADR 15):
  - `journal_db` phát `Stream<JournalChange>` (`seq`, tập bảng) sau mỗi lần ghi; `JournalDbService` giữ một stream cố định qua mọi kết nối.
  - Repository có cache (`TableCache`) tự đọc lại khi bảng của nó đổi, nên ghi xong không cần gọi "reload".
  - Lỗi đọc giữ trong `CacheHandle.error`; tab Hôm nay báo "Chưa đọc được dữ liệu." kèm "Thử lại".
- **Service** ở `app/lib/data/services/`, mỗi cái có bản giả `FakeX` đặt cạnh interface (vì `AppBootstrap.unsupportedPlatform` cũng dùng). Bản giả của repository ở `app/testing/fakes/`.
- **Chữ mới** vào `app/lib/l10n/app_vi.arb`, rồi trong `app/` chạy `flutter gen-l10n && dart format lib/l10n`. Mã sinh ra phải commit. Nhãn dùng chung là extension `SharedLabels` trên `AppLocalizations` (`ui/labels.dart`).
- **Test:**
  - Dựng app bằng `testApp()` hoặc `testAppWithOpener()` trong `app/test/helpers/pump_app.dart`.
  - Ghi, đọc nhật ký để dựng trạng thái qua `app/test/helpers/test_journal.dart`. Hàm đọc là async: `await app.todayItems()`. Với CSDL thật trong `testWidgets` thì dùng `await tester.runAsync(app.todayWaters)`.
  - Màn MVVM dựng bằng `pumpScreen` với ViewModel dùng bản giả.
  - Golden test chỉ chạy trên Linux (CI).

### 4.1. Khi chủ dự án gửi review

Kiểm từng điểm với code và tài liệu gốc trước khi sửa, không nhận ngay. Nhiều vòng có điểm review chưa đúng, ví dụ:
- "guide không yêu cầu service không giữ state";
- "Session không đọc `settings`";
- "service đánh số `seq` lúc nhận sự kiện".

Chủ dự án muốn kết quả đúng best practice và đúng code hiện tại, không cần làm theo nguyên văn góp ý.

- Nguyên văn guide (trang web hay bị cắt khi đọc tự động):
  `gh api "repos/flutter/website/contents/sites/docs/src/content/app-architecture/guide.md" -H "Accept: application/vnd.github.raw"`
- Mã nguồn package có sẵn trong `~/AppData/Local/Pub/Cache/hosted/pub.dev/`.
- Đếm bằng grep thì escape dấu chấm (`DateTime\.now\b`), nếu không sẽ bắt nhầm.

## 5. Quyết định đã chốt (đừng tự đổi)

Chi tiết và lý do ở AGENTS.md, plan.md, đặc tả. Những điểm hay bị hỏi lại:

- **Chỉ chuẩn Mỹ:** không dữ liệu Việt Nam, không EFSA, WHO. Bài nghiên cứu không làm nguồn cho số liệu. Nguồn không nói rõ thì không có quy tắc.
- **Cảnh báo chỉ ghi số:** lượng, giới hạn, mức vượt (đơn vị và %), phạm vi, nguồn đóng góp, kèm dòng "Hỏi bác sĩ hoặc dược sĩ nếu cần."
- **ODA** (Linus Pauling Institute) chỉ để tham khảo, chỉ bật từ giai đoạn 3.
- **Đường bổ sung** chỉ có giới hạn ≤10 g mỗi bữa, không có giới hạn theo % năng lượng.
- **Dạng chưa rõ:** so mức khuyến nghị lấy số nhỏ nhất, tính giới hạn lấy số lớn nhất, ghi "chưa chắc". Đây là quy tắc của app.
- **AI tạo sinh chỉ trên máy**, chỉ để gợi ý; người dùng xác nhận từng dòng, engine quyết định mọi số và cảnh báo. Không lưu tên bệnh, tên thuốc.
- **Lưu sẵn lượng chất mỗi lần ghi**, kèm dữ liệu gốc và `pack_version`.
- **Sửa lịch** có hiệu lực từ hôm nay; nếu hôm nay đã đánh dấu lần uống theo lịch cũ thì từ ngày mai.
- **Thư viện món và DSLD** mở song song ở isolate nền; màn Hôm nay không chờ chúng (duyệt 29/11/2026).

## 6. Rủi ro và việc treo

- **Nhắc giờ cho lịch đã kết thúc:** khi người dùng không mở app, chuông vẫn kêu theo danh sách khung giờ đã lưu ở phần native, kể cả cho lịch đã kết thúc. Đã ghi ở status.md việc 1; muốn sửa cần đặc tả riêng (ngày hiệu lực ở phần native, hoặc `BackgroundJobs`).
- **Phát hành:**
  - Bản release đang ký bằng khóa debug.
  - Đổi khóa ký thì phải thêm Android OAuth client cho SHA-1 mới.
  - Bản đang cài không cài đè được: tạo `.wwbackup`, gỡ, cài bản mới, khôi phục. Việc này chủ dự án tự làm.
- **Google Drive:** trên máy ảo mới kiểm tra màn đồng ý. Sao lưu và khôi phục trên Drive thật cần tài khoản thử.
- Chưa có iOS (Keychain, Application Support).
- **Dữ liệu tiếng Việt còn trong code:** tên đơn vị khẩu phần trên nhãn và tên mặc định "Bổ sung" của lần uống được ghi vào CSDL. Đây là dữ liệu, không phải chữ giao diện; test kiểm toán cho phép 2 chỗ này.

## 7. Cách làm việc (thực tế trên máy này)

- **Giao tiếp:** tiếng Việt, ngắn gọn. Giao diện dùng lời thường, không hiện tên viết tắt của chuẩn. Chủ dự án không thích hộp chọn bật lên; chọn mặc định hợp lý rồi liệt kê để duyệt.
- **Nhịp làm việc với chủ dự án:**
  - Mỗi PR: tạo nhánh, commit tiếng Việt, đẩy, mở PR, theo dõi CI, báo ngắn bằng tiếng Việt.
  - Chủ dự án gộp và nói "merged". Trước khi xóa nhánh, kiểm `gh pr view <n> --json state` là `MERGED`; xóa nhánh của PR còn mở sẽ đóng PR đó.
  - "ok" là bắt đầu PR kế tiếp. "đt rảnh" là thử trên S24.
  - Chủ dự án có thể gộp trước khi CI xong; khi đó vẫn theo dõi CI tới hết và báo.
- **Git:**
  - Mỗi lúc chỉ một PR mở.
  - Không đẩy thẳng vào `main`; agent không tự gộp.
  - Commit tiếng Việt, kết bằng dòng `Co-Authored-By` mà phiên làm việc yêu cầu.
- **Máy phát triển (Windows):**
  - Flutter 3.50.1 ở `C:\setup\flutterSDK`, đúng bản ghim trong `.fvmrc`; chưa cài FVM. Trong bash, chạy `export PATH="/c/setup/flutterSDK/bin:$PATH"` trước.
  - `flutter analyze` toàn app mất khoảng 12 giây; bộ test app khoảng 4–5 phút, nên chạy nền.
  - `gh` ở `C:\Program Files\GitHub CLI\gh.exe`; `adb` trong `%LOCALAPPDATA%\Android\Sdk\platform-tools`.
- **Python:** script sửa nhiều dòng thì ghi ra tệp rồi chạy (heredoc trong bash hay lỗi với dấu nháy và dấu `\`). Tệp nguồn dùng CRLF; `core.autocrlf=true` nên ghi LF cũng được.
- **Thử trên máy:**
  - **Chỉ bản dev** (`vn.wholewell.app.dev`). Build bằng `flutter build apk --release --flavor dev`: máy ảo thêm `--target-platform android-x64`, S24 dùng `android-arm64`. Cài bằng `adb install -r`.
  - **Không bao giờ gỡ app**, không chạm bản prod `vn.wholewell.app` (dữ liệu thật của chủ dự án).
  - Máy ảo: `emulator-5554`, Android 15. Không mở camera hay thư viện ảnh, không xem ảnh của chủ dự án, không bấm cho phép quyền Android.
  - Không thao tác S24 khi chủ dự án đang dùng; không nhắc lại nội dung riêng tư trên màn hình.
  - Đọc giao diện bằng `uiautomator dump`. Với đường dẫn `/sdcard` trong Git Bash, đặt `MSYS_NO_PATHCONV=1`.
  - Ẩn bàn phím bằng cách chạm vào chỗ trống, không dùng `KEYCODE_BACK`: khi bàn phím đã đóng, phím này thoát app.
  - `adb shell input text` không gõ được chữ có dấu (vd. "XÓA"), nên thử xóa dữ liệu bằng "Rút đồng ý".
  - Mật khẩu sao lưu chủ dự án đưa trong chat không ghi vào tệp, không nhắc lại. Muốn thử khôi phục mà không cần mật khẩu đó: tạo tệp sao lưu mới bằng mã 24 ký tự hiện trên màn, xóa dữ liệu, khôi phục bằng mã đó, rồi xóa tệp thử khỏi Downloads.
- **Kiểm nguồn:** đọc NIH ODS bằng Claude in Chrome, vì trang chặn truy cập tự động. Ghi ngày tra.
- **CI:** xem log bằng `gh api --allow-escape-sequences repos/anhdt9/wholewell-app/actions/jobs/<id>/logs`. CI không chạy lại trên `main` sau khi gộp; kết quả là lần chạy của PR.
