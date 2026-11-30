# AGENTS.md – <Tên app>

<!-- Khuôn AGENTS.md cho app dựng từ khung (docs/framework/README.md). Chép thành AGENTS.md ở gốc repo mới, điền các
chỗ <...>, xóa ghi chú này. CLAUDE.md và GEMINI.md chỉ trỏ về AGENTS.md. -->

Tài liệu ngữ cảnh cho mọi agent. Plan: [docs/plan.md](docs/plan.md). Trạng thái và việc tiếp theo: [docs/status.md](docs/status.md).

## Giao tiếp

- Trả lời chủ dự án bằng <ngôn ngữ>, ngắn gọn, đi thẳng vào việc. Ưu tiên đưa code hoặc tệp hoàn chỉnh thay vì giải thích dài.
- Chữ trên giao diện: <ngôn ngữ, giọng văn>. Mọi chữ nằm trong ARB (`app/lib/l10n/app_<locale>.arb`), không viết cứng trong `lib/ui`.

## Sản phẩm (đã chốt, không tự đổi)

<!-- App làm gì, cho ai, không làm gì; nguồn dữ liệu được phép; quyền riêng tư; phát hành. -->

## Cấu trúc repo

```
pubspec.yaml              Pub Workspace gốc, very_good_analysis
pubspec.lock              lock chung, commit
analysis_options.yaml     lint chung cho mọi package
.fvmrc                    ghim Flutter
docs/                     plan.md, architecture.md, adr/, status.md, specs/ (đặc tả), design/ (thiết kế UX)
tools/new_feature.dart    khuôn tính năng mới
packages/app_core/        Result, Command, AppException (chỉ import flutter/foundation)
packages/design_system/   token, vai trò màu, theme, widget chung (không chứa màu của app)
packages/platform_bridge/ plugin Pigeon: khóa an toàn, lưu/chọn tệp, mở cài đặt
app/                      app Flutter (package:material_ui, không dùng package:flutter/material.dart)
.github/workflows/ci.yml  định dạng, Pigeon, gen-l10n, analyze, test, khuôn tính năng, build
```

## Kiến trúc

Đọc [docs/architecture.md](docs/architecture.md) trước khi viết code; quyết định và lý do trong [docs/adr/](docs/adr/README.md).

- **MVVM:** View → ViewModel (`ChangeNotifier`, `Command`, `Result<T>`) → (use case) → Repository → Service → package. DI bằng `provider`, điều hướng bằng `go_router`, model viết tay, không codegen cho model.
- **Gốc lắp ghép duy nhất:** `app/lib/config/bootstrap.dart` (`AppBootstrap`) tạo và hủy mọi service, repository. `dependencies.dart` gắn chúng vào cây bằng `.value`. ViewModel tạo trong builder của route bằng `ChangeNotifierProvider(create:)`.
- **Luật phụ thuộc** (test kiểm toán `app/test/architecture_rules_test.dart`, danh sách vi phạm chỉ được giảm):
  - repository không import repository khác; service không import repository;
  - ViewModel không import `material_ui`, `flutter/widgets.dart`, `provider`;
  - widget không import `data/`, không gọi plugin hay `MethodChannel`;
  - thư mục tính năng không import `provider`, không import tính năng khác;
  - thời gian chỉ lấy từ `clock.now()`.
- **Đặt tên:** `XViewModel` (`x_view_model.dart`), `XScreen` (`x_screen.dart`), `XRepository`, `XService`, `XUseCase`. Widget dùng chung ở `ui/core/`. Repository và service là `abstract interface class`; bản cài tên theo nguồn.
- **Nền tảng:** giao diện và ViewModel chỉ tới nền tảng qua service (`app/lib/data/services/`). Mỗi service có bản giả `FakeX` cạnh interface; bản giả của repository ở `app/testing/fakes/`.

## Lệnh

```bash
flutter pub get                                   # một lần ở gốc; đổi phụ thuộc thì commit pubspec.lock
dart format app packages                          # CI chạy --set-exit-if-changed
cd packages/<package> && flutter analyze && flutter test
cd app && flutter gen-l10n && dart format lib/l10n   # sau khi sửa ARB; mã sinh commit
cd app && flutter analyze && flutter test
dart run tools/new_feature.dart <thư_mục_tính_năng> <TênPascal>
```

**Flavor:** `dev` (<app id>.dev) để thử trên máy; `prod` (<app id>) ghi rõ khi build. Không dùng `flutter run`, `flutter install` với bản prod trên máy có dữ liệu thật; cài bằng `adb install -r`, không bao giờ gỡ app. Alias khóa và tên tệp khóa (`PbKeyStoreConfig`) không bao giờ đổi sau khi phát hành.

**Test:** màn dựng qua `pumpScreen`, có kiểm trợ năng; danh sách ngoại lệ chỉ được giảm. Golden test chỉ chạy trên Linux. `flutter analyze` trong CI hỏng cả với mức info.

## Quy tắc khi sửa code

1. Không code tính năng khi chưa có đặc tả và thiết kế UX đã duyệt. Chủ dự án duyệt và gộp; agent không tự gộp vào `main`, không tự phát hành.
2. Mỗi lúc chỉ một PR mở. Commit nhỏ, thông điệp <ngôn ngữ>, mô tả việc đã làm.
3. Xong việc nào thì cập nhật `docs/status.md` trong cùng PR.

## Quy trình bắt buộc cho mỗi tính năng

| Bước | Đầu ra | Dừng chờ duyệt |
|---|---|---|
| 1. Đặc tả | `docs/specs/<tính-năng>.md`: mục tiêu, ràng buộc, nguồn, thiết kế kỹ thuật, tiêu chí đạt, ngoài phạm vi | **Có** |
| 2. Thiết kế UX | `docs/design/<tính-năng>.md`: luồng, màn, wireframe, mọi trạng thái (trống, đang tải, lỗi), chữ | **Có** |
| 3. Test | Chuyển tiêu chí đạt thành test | Không |
| 4. Code | Nhánh riêng; bắt đầu bằng `tools/new_feature.dart`; tới khi test và CI qua | Không |
| 5. PR | Mô tả liên kết đặc tả và thiết kế; chủ dự án duyệt và gộp | **Có** |

Việc không cần bước 1–2:
- hạ tầng;
- sửa lỗi nhỏ không đổi giao diện hay hành vi;
- sửa tài liệu.

Ghi rõ loại việc này trong PR.
