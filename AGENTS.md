# AGENTS.md – WholeWell

Tài liệu ngữ cảnh cho mọi agent (Claude Code, Gemini, Antigravity). `CLAUDE.md` và `GEMINI.md` chỉ trỏ về đây.
Plan đầy đủ: [docs/plan.md](docs/plan.md). Trạng thái và việc tiếp theo: [docs/status.md](docs/status.md).

## Giao tiếp

- Trả lời chủ dự án bằng **tiếng Việt, ngắn gọn, đi thẳng vào việc**. Ưu tiên đưa code hoặc tệp hoàn chỉnh thay vì giải thích dài.
- Giao diện app viết bằng tiếng Việt, dùng lời thường ("mục tiêu calo", "giới hạn an toàn"), không hiện tên viết tắt của chuẩn (RDA, UL, EER, AMDR) cho người dùng.

## Sản phẩm (đã chốt, không tự đổi)

- App tham chiếu dinh dưỡng cá nhân hóa cho người Việt, hướng tới **người khỏe mạnh** vì mức khuyến nghị và giới hạn của NASEM dành cho người khỏe mạnh. **MVP:** từ 18 tuổi, không mang thai, không cho con bú; người dùng thuốc theo chỉ định của bác sĩ hoặc có bệnh mạn tính vẫn dùng được ở **chế độ thận trọng** (dòng nhắc chung, ẩn ODA, không điều chỉnh số). **Giai đoạn 2:** trẻ em từ 1 tuổi, mang thai, cho con bú. Dưới 1 tuổi không hỗ trợ. App: so lượng nạp vi chất từ thực phẩm và thực phẩm bổ sung với chuẩn Mỹ, quản lý kho và lịch uống bổ sung, thời gian biểu uống nước có nhắc ([đặc tả](docs/specs/water-schedule.md), chốt 10/12/2026: không gợi ý lượng, không mục tiêu), lập lịch buổi tập (không lập lịch món ăn, chốt 16/12/2026; chỉ để nhắc và xem trước, chưa đánh dấu thì không tính vào số liệu; [đặc tả lịch kế hoạch](docs/specs/planner.md), chốt 05/12/2026), cảnh báo khi vượt mức tối đa an toàn. Không gợi ý giáo án hay thực đơn.
- **Không** chẩn đoán, kê đơn, gợi ý liều; không bán, gợi ý hay quảng cáo nhãn hàng bổ sung. Không kiểm tương tác thuốc, xét nghiệm, CGM, gen, vi sinh.
- **Miễn phí toàn bộ.** **Mọi việc liên quan quảng cáo làm ở giai đoạn sau:** MVP không có quảng cáo, không SDK, không chừa chỗ trong bố cục, không interface. Khi làm: chỉ AdMob không cá nhân hóa; **không bao giờ** đặt ở màn Hôm nay, màn cảnh báo, chi tiết chất, thông báo, widget; yêu cầu quảng cáo không chứa dữ liệu sức khỏe.
- Thị trường đầu tiên: Việt Nam. Không thuê chuyên gia, không thuê luật sư: tự đối chiếu văn bản gốc, chỗ không chắc thì bỏ hoặc thu hẹp tính năng.

## Chuẩn tham chiếu (chỉ những chuẩn này)

| Nhóm | Chuẩn | Nguồn |
|---|---|---|
| Vi chất | RDA; chất chưa có RDA dùng AI và ghi "ước tính" | NASEM (báo cáo DRI gốc); NIH ODS để đối chiếu |
| Vi chất | UL (giới hạn an toàn), đúng phạm vi từng chất; cảnh báo khi **vượt** (lớn hơn UL) | NASEM (báo cáo DRI gốc); NIH ODS để đối chiếu |
| Vi chất | ODA, chỉ tham khảo, chỉ bật sau cổng 3 | Linus Pauling Institute |
| Năng lượng | Mục tiêu calo = EER (mức giữ cân), không có mục tiêu giảm cân | NASEM 2023 |
| Năng lượng | Tỷ lệ đạm, béo, bột đường = AMDR | NASEM |
| Năng lượng | Đường bổ sung ≤10 g/bữa (không có giới hạn theo % năng lượng/ngày) | Dietary Guidelines 2025–2030 |
| Vi chất | Natri: giới hạn 2.300 mg/ngày (từ 14 tuổi), tính mọi nguồn, cảnh báo như giới hạn an toàn (NASEM không đặt UL cho natri; chủ dự án duyệt 07/12/2026) | Dietary Guidelines 2025–2030 |
| Vận động | MET | 2024 Adult Compendium |
| Vận động | Người lớn: 150–300 phút vận động vừa hoặc 75–150 phút vận động mạnh mỗi tuần (1 phút mạnh ≈ 2 phút vừa); tập tăng cơ ≥2 ngày/tuần | Physical Activity Guidelines for Americans, bản 2 (HHS) |
| Nhãn | Hệ số đổi đơn vị trên nhãn (IU, DFE, NE, RAE) | FDA (hướng dẫn đổi đơn vị 2019; 21 CFR 101.9, 101.36) |
| Nhãn | Daily Value (bảng hiện hành và bảng trước năm 2016), **chỉ để bắt số đọc sai trên nhãn**: so với số % in cạnh lượng, chọn giữa các cách đọc của cùng chữ số trên nhãn (dòng vẫn cần kiểm), không hiện cho người dùng, không so với mức khuyến nghị (chủ dự án duyệt 12/12/2026, mở rộng 13/12/2026) | FDA (21 CFR 101.9(c)(8)(iv), (c)(9)) |

**Không thêm chuẩn khác** (EAR, CDRR, mức đạm 1,2–1,6 g/kg của Dietary Guidelines…), không dùng dữ liệu Việt Nam, **chỉ theo chuẩn Mỹ**: không dùng EFSA, WHO/FAO hay bộ chuẩn nước khác, kể cả khi giới hạn của họ thận trọng hơn (đã cân nhắc và chốt 23/11/2026). Muốn thêm thì hỏi chủ dự án trước.

## Nguồn và pháp lý

- Chỉ nguồn uy tín, **miễn phí, dùng hợp pháp trong app có quảng cáo**. Nhãn A: cơ quan chính phủ Mỹ (NIH ODS, FDA, USDA, CDC, HHS), số liệu trong báo cáo DRI của NASEM, 2024 Compendium. Nhãn B: LPI (chỉ cho ODA). Không dùng nguồn trả phí, giấy phép NC, dữ liệu cộng đồng (vd. Open Food Facts), ý kiến, video, nội dung quảng cáo.
- **Bài nghiên cứu (PubMed, PMC) không làm nguồn** cho quy tắc hay con số trong app; chỉ để hiểu, giải thích quyết định. **Nguồn không nói rõ thì không có quy tắc** (vd. không có quy tắc canxi–magie).
- **Ngoại lệ duy nhất: danh sách dạng vitamin B được làm nổi bật** (chủ dự án chốt 23/12/2026). Danh sách do chủ dự án chọn theo các video về vitamin nhóm B, ghi ở [đặc tả dạng chất](docs/specs/dang-chat-hap-thu.md). App chỉ làm nổi bật tên dạng, không kèm lời khuyên, không nêu tên người hay video. Chỉ gọi "dạng hoạt động" khi NIH ODS gọi vậy; câu giải thích kèm theo vẫn chỉ lấy từ NIH ODS. Ngoại lệ này không mở cho số liệu, quy tắc hay lời khuyên khác.
- **Ngoại lệ cho "không gợi ý liều, không nội dung về gen": hai câu về folate** (chủ dự án chốt 23/12/2026, ghi thành quy tắc 27/12/2026). Chi tiết folate hiện cả hai câu trong cùng một mục: 5-MTHF hấp thu bằng hoặc hơn axit folic (NIH ODS); CDC khuyên người có thể mang thai dùng 400 µg axit folic mỗi ngày, kể cả khi có đột biến MTHFR. Không tách hai câu, không mở cho câu nào khác.
- **Chỉ lưu con số** theo cấu trúc riêng, kèm nguồn và link. Không chép văn bản hay bố cục bảng của NASEM, LPI. Tự viết lời giải thích.
- **Kiểm nguồn bằng Claude in Chrome** (trình duyệt thật), vì NIH ODS chặn truy cập tự động: mỗi khi thêm hay đổi số, quy tắc, và mỗi quý, agent mở trang nguồn, đối chiếu câu gốc, ghi ngày tra. CI không kiểm link; CI chỉ kiểm mỗi số và quy tắc có đủ link, câu gốc ngắn, ngày tra.
- **Quy tắc lịch là dữ liệu** trong `build_pack.py` (loại, chất, ngưỡng, nguồn); thêm quy tắc cùng loại không sửa code.
- Không dùng tên hay nội dung NIH ODS trong quảng cáo.
- Dữ liệu thực phẩm: USDA FoodData Central (CC0), NIH DSLD (CC0).

## Dữ liệu người dùng và quyền riêng tư

- Mọi dữ liệu ở trên máy, SQLite mã hóa (SQLite3MultipleCiphers qua drift, khóa trong kho khóa của hệ điều hành: Android Keystore, iOS Keychain; xem đặc tả CSDL mã hóa). Không máy chủ, không iCloud, không thiết bị đeo, không Health Connect / HealthKit. Hoạt động do người dùng tự nhập.
- Sao lưu: tệp mã hóa (mặc định); Google Drive appDataFolder là tùy chọn, mã hóa Argon2id, khóa chỉ người dùng giữ. Mọi client OAuth (Android, iOS, desktop) phải nằm trong **một dự án Google Cloud duy nhất**.
- **Gói dữ liệu (số liệu, quy tắc) đi kèm bản cài đã ký**, cập nhật qua cửa hàng ứng dụng; không tải từ máy chủ.
- **Không nhúng SDK phân tích hay báo lỗi** của bên thứ ba. Theo dõi crash qua Play Console / App Store Connect.
- **Không dùng AI tạo sinh.** Chủ dự án quyết 12/12/2026 bỏ Gemini Nano trên máy (thay quyết định 28/11/2026). Đọc nhãn chỉ bằng OCR trên máy và bộ đọc theo quy tắc; người dùng xác nhận từng dòng; engine quyết định mọi số và cảnh báo. Lời giải thích viết sẵn theo mẫu. App chỉ dựa vào chuẩn (mức khuyến nghị, giới hạn, ODA), không thêm lưu ý chuyên môn y tế riêng (bệnh, gen, hút thuốc, dị ứng); người nhạy cảm chỉ có dòng nhắc chung của chế độ thận trọng.
- Chỉ dùng dữ liệu giả lập khi phát triển và kiểm thử.

## Cấu trúc repo

```
pubspec.yaml              Pub Workspace gốc (app + packages/*), hooks sqlite3mc, very_good_analysis
pubspec.lock              lock chung, commit
analysis_options.yaml     lint chung cho mọi package
.fvmrc                    ghim Flutter 3.50.1
docs/                     plan.md, refactor-plan.md, architecture.md, adr/, status.md, handoff.md, specs/ (đặc tả), design/ (thiết kế UX + nguyên tắc)
tools/                    Python: nguồn số liệu và kiểm tra
  build_pack.py           NGUỒN SỐ LIỆU DUY NHẤT → sinh reference_pack.json (engine + app)
  verify_pack.py          kiểm cấu trúc + ô đối chiếu bảng NASEM gốc + phiên bản gói
  pack_history.json       lịch sử phiên bản gói: đổi nội dung gói hay cách tính của engine thì tăng PACK_VERSION, thêm một dòng
  reference_engine.py     engine viết lại bằng Python → packages/health_engine/test/fixtures/cases.json
packages/health_engine/   engine thuần Dart (không I/O, không Flutter, không mạng) + test
packages/journal_db/      CSDL mã hóa thuần Dart (drift + SQLite3MultipleCiphers); models.dart chỉ chứa model
packages/food_library/    thư viện món chỉ đọc (SQLite FTS5)
packages/dsld_library/    thư viện bổ sung NIH DSLD chỉ đọc (SQLite FTS5)
app/                      app Flutter (dùng package:material_ui, không dùng package:flutter/material.dart)
.github/workflows/        ci.yml (pack, analyze, test, format, golden), release.yml (tag v*)
```

Cấu trúc đích (thêm `app_core`, `design_system`, `platform_bridge`; `app/lib/` chia `data/`, `domain/`, `ui/<feature>/`): [docs/architecture.md](docs/architecture.md).

## Kiến trúc

Đọc [docs/architecture.md](docs/architecture.md) trước khi viết code; quyết định và lý do trong [docs/adr/](docs/adr/README.md). Đang chuyển dần theo [docs/refactor-plan.md](docs/refactor-plan.md) (đã duyệt 28/11/2026): code mới viết theo kiến trúc đích, code cũ chỉ chuyển trong PR của giai đoạn tương ứng.

- **MVVM:** View → ViewModel (`ChangeNotifier`, `Command`, `Result<T>`) → (use case) → Repository → Service → package. DI bằng `provider`, điều hướng bằng `go_router`, model viết tay, không codegen cho model.
- **Luật phụ thuộc:** repository không import repository khác; service không import repository; ViewModel không import `material_ui`; widget và ViewModel chỉ import `package:journal_db/models.dart`, không import `journal_db.dart`; widget không import `data/`, `mobile_scanner`, `google_mlkit_*`, `image_picker`, không dùng `MethodChannel`; feature không import feature khác. Test kiểm toán `app/test/architecture_rules_test.dart`: danh sách vi phạm chỉ được giảm, không thêm.
- **Giao diện:** màn chỉ ghép thành phần của `packages/design_system`, `ui/common`, `ui/core`; không dùng thẳng `ListTile`, `Card`, `AppBar`, `SegmentedButton`… của Flutter, không viết tay màu, cỡ chữ, độ đậm, bo góc. Biểu tượng lấy từ `AppIcons`, `AppDuotone`, khai một chỗ ở `packages/design_system/lib/src/icons.dart`. Thiếu thành phần thì thêm vào `design_system` kèm test. Cùng test kiểm toán trên kiểm các luật này.
- **Đặt tên:** `XViewModel` (`x_view_model.dart`), `XScreen` (`x_screen.dart`), `XRepository`, `XService`, `XUseCase`; widget dùng chung ở `ui/core/`; không trùng tên lớp đã có trong package.

## Lệnh

Repo là **Pub Workspace** (`pubspec.yaml` gốc, một `pubspec.lock` chung ở gốc, commit vào repo). Flutter ghim trong `.fvmrc` (3.50.1); máy dev dùng FVM (`fvm flutter …`, `fvm dart …`) hoặc Flutter đúng bản đó. Package thuần Dart cũng dùng `dart` đi kèm Flutter, không dùng Dart SDK riêng.

```bash
# Phụ thuộc: chạy MỘT lần ở gốc repo, không chạy `dart pub get` trong từng package
flutter pub get

# Gói dữ liệu (chạy mỗi khi sửa tools/ hoặc logic engine)
python tools/build_pack.py && python tools/verify_pack.py && python tools/reference_engine.py

# Định dạng (CI chạy --set-exit-if-changed; độ rộng 120 khai trong analysis_options.yaml)
dart format app packages

# Engine, CSDL mã hóa (test cần SQLite3MultipleCiphers qua build hook), thư viện món, thư viện DSLD
cd packages/health_engine && dart analyze && dart test
cd packages/journal_db && dart analyze && dart test
cd packages/food_library && dart analyze && dart test
cd packages/dsld_library && dart analyze && dart test
cd packages/app_core && flutter analyze && flutter test   # khung: chỉ import flutter/foundation
cd packages/design_system && flutter analyze && flutter test   # khung: theme, widget chung; không chứa màu của app
cd packages/platform_bridge && flutter analyze && flutter test   # khung: plugin Pigeon (khóa, tệp, cài đặt)
# Sửa pigeon/messages.dart thì sinh lại: dart run pigeon --input pigeon/messages.dart && dart format lib/src/messages.g.dart
# Kênh riêng của app (nhắc giờ, AI nhãn): sửa app/pigeons/messages.dart rồi (trong app/) dart run pigeon --input pigeons/messages.dart && dart format lib/platform/messages.g.dart
# Chuỗi mới của app vào app/lib/l10n/app_vi.arb rồi (trong app/) flutter gen-l10n && dart format lib/l10n (mã sinh commit; CI sinh lại và so)
# Khung tính năng mới (repository + bản giả, ViewModel, màn, test, chuỗi ARB; không ghi đè; in các bước còn lại)
dart run tools/new_feature.dart <thư_mục_tính_năng> <TênPascal>

# App (flavor mặc định là dev: app id vn.wholewell.app.dev, "WholeWell Dev", dữ liệu riêng)
cd app && flutter analyze && flutter test && flutter run
# Bản thật (vn.wholewell.app) phải ghi rõ flavor; ra app-prod-release.apk
cd app && flutter build apk --release --flavor prod --target-platform android-arm64
# Test trên máy Android (app/integration_test; CI: integration.yml). Chỉ máy ảo mới hoặc máy ảo bản dev, không chạy trên máy có dữ liệu thật
cd app && flutter test integration_test --flavor dev
# "Đã uống" khi app đã đóng, chuông khi máy khóa (từ Android 12; chỉ máy ảo: gỡ bản dev, đặt rồi xóa mã PIN)
cd app && bash ../tools/device_flows.sh
# CSDL mã hóa khi khởi động lại máy, đổi hay xóa khóa màn hình (chỉ máy ảo: gỡ bản dev, đặt rồi xóa mã PIN, khởi động lại máy)
cd app && bash ../tools/device_lock_flows.sh

# Đo hiệu năng trên máy thật (chạy từ app/, chỉ cài đè bản dev)
python ../tools/perf/run_perf.py --flavor dev --flutter <flutter> --adb <adb> --device <serial>
# Thêm đo khi ghi nước, bấm "Đã uống" ở Hôm nay (ghi vào nhật ký: chỉ máy ảo bản dev; Windows: --flutter là tệp .bat/.exe)
python ../tools/perf/run_perf.py --flavor dev --target-platform android-x64 --write-rounds 3 --flutter <flutter> --adb <adb> --device emulator-5554
```

**Flavor và khóa ký (ADR 0012, 0014):** thử trên máy thì dùng dev, không đụng dữ liệu của bản thật. Không dùng `flutter run`/`flutter install`/`flutter drive` với bản prod trên máy có dữ liệu thật: khi cài đè lỗi, các lệnh này tự gỡ app (mất khóa Keystore và CSDL); cài bản prod bằng `adb install -r`. Máy có user phụ (Dual Messenger, Secure Folder) thì thêm `--user 0` để chỉ cài cho user chính. Bản release ký bằng khóa tải lên khi có biến môi trường `WW_KEYSTORE_PATH`, `WW_KEYSTORE_PASSWORD`, `WW_KEY_ALIAS`, `WW_KEY_PASSWORD` hoặc `app/android/key.properties` (không commit); thiếu thì ký bằng khóa debug, chỉ để thử. `release.yml` dừng nếu thiếu secrets, APK ký bằng khóa debug, hoặc APK prod arm64 vượt ngân sách kích thước (CI của PR không build APK nữa; bước Android/Kotlin và kiểm khuôn chỉ chạy khi tệp liên quan đổi).

Test app: dựng trạng thái và màn qua `app/test/helpers/pump_app.dart` (`testApp`, `testAppWithOpener`, `pumpApp`; ghi và đọc nhật ký để dựng trạng thái qua `test_journal.dart`), không tự dựng `AppBootstrap`; nhật ký mặc định là CSDL drift thật trong bộ nhớ (`memoryJournalRepository()` của `journal_db`, bản CSDL giả đã bỏ); `pumpApp` kiểm trợ năng, danh sách ngoại lệ chỉ được giảm. Golden test (tag `golden`) chỉ chạy trên Linux; sinh lại ảnh mẫu bằng workflow CI chạy tay với `update_goldens`. Lint: một `analysis_options.yaml` ở gốc cho mọi package (`very_good_analysis` + strict), không thêm tệp lint riêng trong package. `flutter analyze` trong CI thất bại cả với mức info (vd. API đã ngừng dùng), nên phải sạch hoàn toàn. Đổi phụ thuộc thì chạy lại `flutter pub get` ở gốc và commit `pubspec.lock`; CI dùng `--enforce-lockfile`.

## Quy tắc khi sửa code

1. **Số liệu chỉ sửa trong `tools/build_pack.py`**, không sửa tay `reference_pack.json` hay `cases.json`. Mỗi số mới phải có nguồn kiểm được; thêm ô đối chiếu vào `verify_pack.py`. Không đoán số: nếu nguồn chưa rõ, để engine trả `NotComputed` kèm lý do.
2. **Đổi logic engine thì đổi cả `tools/reference_engine.py`** và sinh lại fixtures; test Dart so với kết quả Python.
3. Tiêu chí bắt buộc: **0 vi phạm UL, 0 lỗi đơn vị**. UL đúng phạm vi: magie chỉ tính bổ sung; niacin, vitamin E chỉ tính từ bổ sung + thực phẩm tăng cường (theo nguồn, kể cả vitamin E tự nhiên trong viên); vitamin A chỉ retinol; folate chỉ axit folic. Thành phần bổ sung tính theo từng chất và dạng; dạng chưa rõ thì tính giới hạn theo cách thận trọng nhất.
4. Engine không gọi nền tảng. Giao diện và ViewModel chỉ tới phần phụ thuộc nền tảng qua service (`app/lib/data/services/`): `JournalDbService`, `NotificationService`, `OcrService`, `BarcodeService`, `DriveService`, `BackupFileService`, `WebLinkService` (mở trang nguồn bằng trình duyệt), `ScreenPrivacyService` (chặn chụp màn hình, chép nhạy cảm khi hiện mã khôi phục), `ErrorLogService` (đọc, xóa nhật ký lỗi trên máy), `AppInfoService` (phiên bản app và Android cho tệp nhật ký lỗi), `SpeechInputService` (nhận giọng nói tiếng Việt chỉ trên máy, điền ô tìm Ghi món), `TextScaleService` (các mức của thanh cỡ chữ trong Cài đặt và cách Android phóng chữ ở từng mức, cho cỡ chữ riêng của app), `SpeechOutputService` (đọc to lời nhắc uống bằng giọng có sẵn trên máy, không dùng giọng cần mạng); khóa an toàn, lưu/chọn tệp, mở cài đặt, bảo vệ chữ bí mật trên màn qua plugin `platform_bridge`. Chạy nền chỉ có hai việc: nút "Đã uống" trên thông báo nhắc uống bổ sung và nhắc uống nước ghi bằng engine không giao diện (ADR 0016); đọc to lời nhắc uống bằng dịch vụ nền chỉ chạy trong lúc đọc (ADR 0017). Widget màn hình chính dùng `HomeWidgetService` (đặc tả home-widget, chủ dự án đưa vào MVP 18/12/2026); `BackgroundJobs` chưa có việc cần (đặc tả background-jobs) (`AdService` chỉ thêm ở giai đoạn có quảng cáo). Mỗi interface có bản giả để test: service để bản giả `FakeX` cạnh interface (vì `AppBootstrap.unsupportedPlatform` cũng dùng), repository để ở `app/testing/fakes/`. `DriveService` dùng ba phần trong ở `data/services/drive/` (`GoogleAuth`, `DriveBackupFiles`, `DrivePendingDeleteStore`); khóa CSDL là `SecureKeyStore` của `journal_db`, bản Android `AndroidDbKeyStore` (`app/lib/platform/`) đi qua `platform_bridge`. `app/lib/platform/` chỉ còn khóa CSDL, tệp thư viện đóng gói, đo hiệu năng và mã Pigeon của app.
5. **Không code tính năng khi chưa có đặc tả và thiết kế UX đã duyệt** (xem mục "Quy trình bắt buộc" bên dưới). Chủ dự án duyệt và gộp; agent không tự gộp vào `main`, không tự phát hành.
6. Commit nhỏ, thông điệp tiếng Việt, mô tả việc đã làm.
7. Xong việc nào thì cập nhật `docs/status.md` trong cùng PR.

## Quy trình bắt buộc cho mỗi tính năng

Agent **dừng lại chờ chủ dự án duyệt** ở cuối bước 1 và bước 2. Không gộp các bước, không làm trước bước sau.

| Bước | Đầu ra | Dừng chờ duyệt |
|---|---|---|
| 1. Đặc tả | `docs/specs/<tính-năng>.md` theo `_template.md`: mục tiêu, ràng buộc, nguồn, thiết kế kỹ thuật (dữ liệu, interface, luồng xử lý), tiêu chí đạt, ngoài phạm vi | **Có** |
| 2. Thiết kế UX | `docs/design/<tính-năng>.md` theo `docs/design/_template.md`: luồng người dùng, danh sách màn hình, wireframe từng màn (ASCII hoặc Mermaid), mọi trạng thái (trống, đang tải, lỗi, cảnh báo), nội dung chữ tiếng Việt; tuân `docs/design/README.md` | **Có** |
| 3. Test | Chuyển tiêu chí đạt thành test (engine: thêm vào `reference_engine.py` và fixtures) | Không |
| 4. Code | Trên nhánh riêng, tới khi test và CI qua | Không |
| 5. PR | Mô tả liên kết đặc tả và thiết kế; chủ dự án duyệt và gộp | **Có** |

- Đặc tả và thiết kế được coi là đã duyệt khi dòng `Trạng thái` ở đầu tệp là `Đã duyệt` (chủ dự án đổi, hoặc agent đổi sau khi chủ dự án nói rõ "duyệt").
- Việc không cần bước 1–2: hạ tầng (CI, thư mục nền tảng, nâng phiên bản gói), sửa lỗi nhỏ không đổi giao diện hay hành vi, sửa tài liệu. Ghi rõ trong PR là việc loại này.
- Màn hình trong `app/lib/ui/` hiện tại là **khung tạm** để thử engine, chưa qua thiết kế UX; sẽ làm lại theo thiết kế đã duyệt.
- Khi được giao một tính năng mà chưa có đặc tả, câu trả lời đầu tiên của agent là bản nháp đặc tả, không phải code.

## Giới hạn đã biết

- **MVP chỉ dùng nhóm người lớn.** NASEM xếp người 18 tuổi vào nhóm 14–18, nên app giữ RDA/UL của nhóm này cho người 18 tuổi, nhưng **không có mục tiêu calo** cho tuổi 18 (phương trình EER trẻ em làm ở giai đoạn 2).
- **Đối tượng mở rộng được bằng dữ liệu:** nhóm tham chiếu (tuổi, giới, mang thai, cho con bú) và việc nhóm nào có mục tiêu calo, khoảng AMDR, cách tính đạm được định nghĩa trong gói dữ liệu, không viết cứng mốc tuổi trong engine. Thêm đối tượng = thêm số liệu có nguồn, ô đối chiếu, ca test, chủ dự án duyệt, phát hành bản cập nhật. Hồ sơ dưới 18 tuổi, mang thai, cho con bú: từ giai đoạn 2 (trẻ em do phụ huynh quản lý, sau khi rà pháp lý dữ liệu trẻ em).
- Mang thai, cho con bú: số liệu có sẵn trong gói và engine; MVP không dùng, mở ở giai đoạn 2 với chế độ thận trọng (chốt 24/11/2026).
- Số MET của Compendium là cho người **19–59 tuổi**: người 18 tuổi và từ 60 tuổi vẫn có số calo của buổi tập, kèm câu nói rõ (chốt 27/12/2026).
- Gợi ý mức vận động từ buổi tập là **quy tắc của app**, không phải chuẩn (phút tương đương vừa/ngày: ≥30 nhẹ, ≥60 vừa, ≥120 nhiều); người dùng tự xác nhận.
