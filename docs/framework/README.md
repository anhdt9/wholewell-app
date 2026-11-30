# Khung app Flutter (rút từ WholeWell)

Cập nhật 30/11/2026 (refactor-plan PR 8b). Dành cho người dựng một app Flutter mới theo cùng kiến trúc với WholeWell.

**Mục 7.5 của refactor-plan:** đặt khung ngay trong repo này hay tách thành repo template riêng.
- **Đang chọn:** để khung trong repo này. Lý do:
  - hiện chỉ có một app dùng khung;
  - repo riêng phải đồng bộ hai nơi mỗi khi `app_core`, `design_system`, `platform_bridge` hay CI đổi.
- **Tách** khi có app thứ hai (mục 5).
- Đây là đề xuất của agent; chủ dự án xác nhận hoặc đổi trong PR 8b.

Kiến trúc đầy đủ: [architecture.md](../architecture.md). Quyết định và lý do: [adr/](../adr/README.md).

## 1. Khung gồm gì

| Thành phần | Ở đâu | Dùng lại nguyên | Ghi chú |
|---|---|---|---|
| `Result`, `Command`, `AppException` | `packages/app_core/` | Có | Chỉ import `flutter/foundation` |
| Token, vai trò màu `DsColors`, `buildAppTheme`, widget chung (`SurfaceCard`, `EmptyState`, `ErrorState`, `LoadingSkeletonBox`), biểu đồ nhỏ | `packages/design_system/` | Có | Không chứa màu của app; app truyền bảng màu vào |
| Khóa an toàn (Android Keystore), lưu/chọn tệp (SAF), mở cài đặt | `packages/platform_bridge/` (plugin, Pigeon) | Có | App truyền alias và tên tệp khóa qua `PbKeyStoreConfig` |
| Workspace, khóa phiên bản | `pubspec.yaml` gốc, `pubspec.lock`, `.fvmrc` | Sửa danh sách `workspace:` | Một `flutter pub get` ở gốc |
| Lint | `analysis_options.yaml` gốc | Có | `very_good_analysis` + strict; CI hỏng cả với mức info |
| CI | `.github/workflows/ci.yml` | Lấy job `app-core`, `design-system`, `platform-bridge`, `app`, `ci-ok` | Bỏ job của package riêng WholeWell |
| Khuôn tính năng | `tools/new_feature.dart` | Có | Sinh repository + bản giả, ViewModel, màn, test, chuỗi ARB |
| Gốc lắp ghép | `app/lib/config/bootstrap.dart`, `dependencies.dart`, `app_coordinator.dart` | Viết lại theo service của app mới | Giữ cách làm: một `AppBootstrap` tạo, hủy mọi service và repository |
| Cache theo bảng | `app/lib/data/repositories/table_cache.dart` | Có, nếu dữ liệu ở CSDL phát `Stream` thay đổi theo bảng | ADR 0015 |
| Định tuyến, ngôn ngữ | `app/lib/routing/app_router.dart`, `app/lib/config/app_locale.dart`, `app/l10n.yaml` | Viết lại route | ViewModel tạo trong builder của route bằng `ChangeNotifierProvider(create:)` |
| Test helper | `app/test/helpers/pump_app.dart` (phần `pumpScreen`, `expectA11yGuidelines`), `a11y_exceptions.dart`, `golden.dart` | Lấy phần chung | `testApp`, `test_journal.dart` là riêng WholeWell |
| Test kiểm toán kiến trúc | `app/test/architecture_rules_test.dart` | Có, sửa danh sách cho app mới | Danh sách vi phạm chỉ được giảm |
| Tài liệu | `docs/architecture.md`, `docs/adr/` | Lấy ADR 1–6, 9–15; sửa phần riêng | ADR 7 (CSDL drift + SQLite3MultipleCiphers), 8 (thư viện chỉ đọc ở isolate) chỉ khi app mới cũng dùng |
| Hướng dẫn cho agent | [AGENTS.template.md](AGENTS.template.md) | Điền phần sản phẩm | Thành `AGENTS.md` của app mới |

**Riêng WholeWell, không mang sang:**
- `packages/health_engine`, `journal_db`, `food_library`, `dsld_library`;
- `tools/*.py` (gói số liệu);
- `docs/plan.md`, `specs/`, `design/`;
- bảng màu `WholeWellPalette` (`app/lib/ui/design_system/tokens.dart`);
- `app/lib/ui/<tính năng>/`.

## 2. Dựng app mới từ khung

1. **Repo và workspace:**
   - chép `pubspec.yaml` gốc, `.fvmrc`, `analysis_options.yaml`, `packages/app_core`, `packages/design_system`, `packages/platform_bridge`;
   - sửa danh sách `workspace:`, bỏ `hooks.user_defines` nếu không dùng SQLite3MultipleCiphers;
   - chạy `flutter pub get` ở gốc rồi commit `pubspec.lock`.
2. **App:** `flutter create` trong `app/`, đổi `package:flutter/material.dart` thành `package:material_ui/material_ui.dart`. Chia thư mục `lib/` theo [architecture.md](../architecture.md), mục 2:
   - `config/`: `bootstrap.dart`, `dependencies.dart`, `app_coordinator.dart`, `app_locale.dart`;
   - `data/repositories/`, `data/services/`;
   - `domain/`;
   - `routing/`;
   - `ui/<tính năng>/{view_models,widgets}/`, `ui/core/`;
   - `l10n/`.
3. **Flavor và mã định danh** (ADR 0012): đặt app id cho `dev` và `prod` ngay từ đầu, thử trên máy chỉ bằng bản `dev`.
4. **Bảng màu:** viết `XPalette.light`, `XPalette.dark` (`DsColors`) trong `app/lib/ui/design_system/tokens.dart`, rồi dựng theme bằng `buildAppTheme`. Màu không đưa vào `design_system`.
5. **Khóa an toàn:** chọn alias Keystore và tên tệp khóa riêng của app mới, truyền qua `PbKeyStoreConfig`, kèm test khóa cứng hai giá trị này (xem `app/lib/platform/android_db_key_store.dart` của WholeWell).
   - **Đã phát hành thì không bao giờ đổi:** đổi là mất dữ liệu trên máy đã cài (ADR 0009).
   - Tệp khóa nằm trong `noBackupFilesDir`, kèm luật loại khỏi sao lưu trong manifest.
6. **Ngôn ngữ:** chép `l10n.yaml` và `config/app_locale.dart`. Chuỗi vào ARB ngay từ đầu, rồi chép test kiểm toán "không có chuỗi viết cứng trong `lib/ui`".
7. **Gốc lắp ghép:** `AppBootstrap` tạo service (bọc nền tảng, mỗi cái có bản giả `FakeX` cạnh interface) và repository; `AppDependencies` gắn chúng bằng `provider` (`.value`). `main.dart` chỉ dựng router và `AppCoordinator`.
8. **Test:**
   - chép `pumpScreen`, `expectA11yGuidelines`, `a11y_exceptions.dart`, `golden.dart`;
   - viết `testApp()` riêng cho `AppBootstrap` của app mới;
   - chép `architecture_rules_test.dart`, sửa cho đúng app mới.
9. **CI:**
   - chép các job `app-core`, `design-system`, `platform-bridge`, `app`, `ci-ok`;
   - trong job `app`, giữ đủ các bước: kiểm định dạng, so mã Pigeon và gen-l10n, phân tích, test, kiểm khuôn tính năng, build APK và kiểm kích thước.
10. **Tính năng đầu tiên:** `dart run tools/new_feature.dart <thư_mục> <TênPascal>`, làm theo các bước script in ra.

## 3. Giữ khung sạch

- `app_core` chỉ import `flutter/foundation`.
- `design_system` không chứa màu hay chữ của app.
- `platform_bridge` không chứa giá trị riêng của app (alias, tên tệp, chữ).
- Package khung không import `app/`. Code chỉ đúng cho một app thì để trong `app/`.
- Sửa khung thì sửa ở `packages/`, chạy test của package đó và test của app.
- Đổi lớn (API của `Command`, `Result`, theme) thì thêm ADR.

## 4. Lệnh

```bash
flutter pub get                                   # một lần ở gốc
dart format app packages                          # độ rộng 120
cd packages/app_core && flutter analyze && flutter test
cd packages/design_system && flutter analyze && flutter test
cd packages/platform_bridge && flutter analyze && flutter test
# sửa pigeon/messages.dart thì sinh lại:
#   dart run pigeon --input pigeon/messages.dart && dart format lib/src/messages.g.dart
cd app && flutter gen-l10n && flutter analyze && flutter test
dart run tools/new_feature.dart <thư_mục_tính_năng> <TênPascal>
```

## 5. Khi tách thành repo template riêng

Làm khi có app thứ hai dùng khung.

- Repo mới chỉ gồm các thành phần "Dùng lại nguyên" ở mục 1, một `app/` mẫu tối thiểu (một màn sinh bằng `tools/new_feature.dart`) và [AGENTS.template.md](AGENTS.template.md).
- Giữ lịch sử bằng `git subtree split --prefix packages/app_core` (tương tự cho từng package), hoặc chép một lần rồi ghi commit gốc vào README của repo mới.
- App dùng khung trỏ tới package bằng `git:` (kèm `ref` là tag) trong `pubspec.yaml`, thay cho đường dẫn workspace. Nâng phiên bản khung qua PR riêng.
