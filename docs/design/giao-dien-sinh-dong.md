# Thiết kế UX: Nâng cấp sắc thái sinh động (không ảnh nền)

Trạng thái: Đã duyệt (19/12/2026, chủ dự án duyệt Đợt 1 và Đợt 2)  <!-- Nháp | Đã duyệt -->
Đặc tả: không có đặc tả tính năng (kế thừa [dai-tu-giao-dien.md](dai-tu-giao-dien.md): chỉ nâng cấp trình bày thị giác, không đổi tính năng, số liệu, lời lẽ, luồng hay số lần chạm).

## Mục tiêu & phạm vi

Tăng cảm giác sống động, hiện đại tương tự nhóm app dữ liệu sức khỏe (Apple Health, Cronometer, Oura) mà **không dùng ảnh nền hay asset raster nặng**, giữ nguyên mật độ cao, tương phản WCAG AA, cỡ chữ tới 200%, và chạy offline 100%.

Ba hạng mục gọn, tách rời nhau, không thay đổi bố cục thẻ hay nội dung chữ:

1. **Vầng sắc nhẹ vùng đầu màn `Hôm nay`** (`AmbientTopGlow` / vầng gradient mảnh): tạo điểm nhấn thị giác ngay khi mở app nhưng vẫn giữ nền phẳng `#F4F6F5` / `#0B0E0D` cho phần số liệu và danh sách bên dưới.
2. **Minh họa vector cho `EmptyState` và màn `Chào mừng` (`WelcomeView`)**: thay cụm `IconBadge` đơn lẻ của trạng thái trống bằng cụm minh họa vector nhẹ (vẽ bằng `CustomPainter` + màu trụ cột `DsTone`), đồng thời làm sinh động hơn mảng đồ họa đầu màn `Chào mừng`.
3. **Chuyển động mượt khi cập nhật thanh tiến độ**: mở rộng chuyển động ngắn (`240 ms`, `Curves.easeOutCubic`) vốn đã có ở `EnergyArcGauge` sang `TwoSegmentProgressBar`, `RangeProgressBar` (`design_system`) và `MacroShareBar` (`app`), **chỉ chạy hiệu ứng khi số liệu thay đổi** (lần dựng đầu hiển thị ngay giá trị thật để giữ ổn định khung hình và golden).

## Luồng người dùng

```mermaid
flowchart LR
  A[Mở tab Hôm nay] --> B[Thấy vầng sắc mint nhẹ trên đỉnh màn]
  B --> C[Cuộn xem vi chất / ghi món, bổ sung, tập]
  C --> D[Thanh tiến độ trượt mượt từ mức cũ sang mức mới]
  E[Màn trống / Chào mừng] --> F[Thấy cụm minh họa vector theo tông trụ cột]
```

## Danh sách màn hình & thành phần

| Thành phần / Màn | Thay đổi hình thức | Vào từ | Không đổi |
|---|---|---|---|
| `HomeScreen` / `TodayScreen` | Vầng gradient `brand.color` rất nhẹ phía sau vùng đỉnh màn `Hôm nay`, tan hết vào `ds.canvas` trong `~180 dp` đầu và trôi/tắt theo cuộn | Mở app (tab `Hôm nay`) | Thanh ngày `DsAppBar.tab`, thứ tự và cấu trúc thẻ, màu chữ, ranh giới cuộn |
| `EmptyState` (`packages/design_system`) | Quanh `IconBadge(large: true)` có lớp nền đồ họa vector nhẹ (`CustomPaint` vẽ 2 vòng đồng tâm mờ + điểm nhấn nhỏ theo `tone ?? brand`), tự co theo `textScale` hoặc ẩn phụ tiết khi màn hẹp | Mọi màn trống (`Nhật ký`, `Bổ sung`, `Lịch tập`, `Lịch nước`, v.v.) | Cỡ `IconBadge`, tiêu đề, câu mô tả, nút hành động, vùng chạm |
| `WelcomeView` (`Chào mừng`) | Mở rộng `_WelcomeEmblemPainter` / khối đỉnh thành minh họa vector 2–3 lớp gọn (giữ chiều cao gọn ~72–80 dp để 3 cam kết và nút vẫn vừa màn `360×592` ở cỡ chữ 200%) | Mở app lần đầu | Chữ tên app, tagline, 3 cam kết, nút Bắt đầu / Khôi phục |
| `TwoSegmentProgressBar`, `RangeProgressBar`, `MacroShareBar` | Dùng implicit animation (`TweenAnimationBuilder` khởi tạo từ giá trị cũ hoặc `ImplicitlyAnimatedWidget`) khi `foodAmount` / `supplementAmount` / `value` / `segments` thay đổi | `Hôm nay`, `Chi tiết chất`, `Vận động tuần` | Hình dáng thanh, vạch mốc 100%, họa tiết `BarPattern`, nhãn Semantics |

## Thiết kế chi tiết từng hạng mục

### 1. Vầng sắc nhẹ đầu màn `Hôm nay` & màn `Chào mừng`

```
┌──────────────────────────────────┐  ─┐
│░░░░░ (vầng mint 14–18% mờ dần) ░░│   │ AppBar trong suốt khi ở đỉnh
│ Hôm nay          ‹ 19/12 ▾ › 🔔 │   │ cuộn xuống -> nền đặc + vạch 1px
├──────────────────────────────────┤   │
│  ┌────────────────────────────┐  │   │ phủ dịu tới vùng thẻ đầu (~260 dp)
│  │ Lần uống / Cảnh báo / Kcal │  │   ▼ mờ dần về 0% (ds.canvas)
│  └────────────────────────────┘  │
│  ── Nền phẳng hoàn toàn ───────  │
│  Vitamin & khoáng chất (nền phẳng)│
└──────────────────────────────────┘
```

- **Màu & độ mờ (từ token `DsColors.brand.color`):**
  - `RadialGradient` tâm trên-trái (`Alignment(-0.55, -1.0)`), bán kính `1.85` trong khung cao `status bar + 260 dp` (`stops: [0.0, 0.52, 1.0]`).
  - Chế độ sáng (`#059669` trên `#F4F6F5`): alpha **`0.14` -> `0.059` -> `0.00`** vào `ds.canvas`. Khi xem ngày quá khứ (`!today.viewingToday`), dùng tông trung tính `ds.sectionTitle` để phân biệt tinh tế với hôm nay.
  - Chế độ tối (`#34D399` trên `#0B0E0D`): alpha **`0.18` -> `0.076` -> `0.00`**.
  - Kiểm tra tương phản tại vùng đỉnh: chữ chính (`#111815` / `#F2F5F3`) > 12:1 và chữ phụ (`#52605B` / `#96A39D`) > 5,0:1 (đạt WCAG AA 4,5:1).
- **Áp dụng:**
  - Tab `Hôm nay` (`HomeScreen`): hiện khi ở đỉnh danh sách và mờ dần về `0` khi cuộn qua `120 dp` (giữ nguyên cấu trúc cây `AmbientScaffold` để không mất vị trí cuộn giữa các tab).
  - Màn `Chào mừng` (`WelcomeView` via `StepScaffold(ambientGlow: true)`): đặt vầng mint ở đỉnh màn để ngay lần mở app đầu tiên đã thấy điểm nhấn đồng bộ với biểu trưng halo.
  - Các màn danh sách và biểu mẫu khác giữ nguyên nền phẳng.
- **Cuộn & hiệu năng:**
  - Đặt trong `IgnorePointer` dưới `Scaffold` trong suốt, không dùng `BackdropFilter` / blur; lúc `extentBefore > 0`, `DsAppBar` bật lại nền `ds.canvas` và viền `borderSubtle`.

### 2. Minh họa vector `EmptyState` & `WelcomeView`

```
        ·   ╭───╮  ◦
      ╭─────┤ 💧 ├───╮      <- quầng 2 lớp + họa tiết hình học mảnh (CustomPaint)
      │     ╰───╯    │         dùng tone.container / tone.color (alpha 10–18%)
      └──────────────┘
      Chưa có lịch uống     <- giữ nguyên Text & spacing
     [   Đặt lịch   ]       <- giữ nguyên Button & tối thiểu 32 dp
```

- **Quy tắc cho `EmptyState`:**
  - Chỉ vẽ bằng `CustomPaint` hình học thuần Flutter quanh `IconBadge` (`104 × 80 dp`), không nhúng `.png`/`.svg` từ ngoài -> `+0 KB` asset, sắc nét mọi DPI, đổi màu tự động theo `Brightness` và `DsTone` của từng trụ cột (`series2` bổ sung, `series4` nước, `series5` tập luyện, `brand` mặc định).
  - Bọc `ExcludeSemantics` cho lớp vẽ nền để TalkBack chỉ đọc đúng biểu tượng/tiêu đề/nút như hiện tại.
- **Quy tắc cho `WelcomeView`:**
  - Nâng cấp `_WelcomeEmblemPainter` thành cụm biểu tượng + vòng hào quang mềm & điểm nhấn hình học gọn (`72 dp` chiều cao, canh trái đồng bộ), vẫn giữ nguyên các bài test `360×592` ở cỡ chữ `200%` không tràn màn.

### 3. Chuyển động mượt cho thanh tiến độ

- Áp dụng cho:
  - `TwoSegmentProgressBar` (animate `foodAmount` & `supplementAmount` mượt khi cập nhật)
  - `RangeProgressBar` (animate `value` mượt khi vừa ghi buổi tập)
  - `MacroShareBar` (animate tỷ lệ `segments` của đạm / béo / bột đường)
- **Nguyên tắc kỹ thuật (rất quan trọng với test & trợ năng):**
  - Thời lượng **`240 ms`**, đường cong **`Curves.easeOutCubic`**.
  - **Không animate từ `0` khi mount lần đầu:** khởi tạo giá trị animation bằng đúng số liệu truyền vào lúc đầu, chỉ chạy tween từ `oldValue -> newValue` trong `didUpdateWidget` khi số liệu đổi (nhờ vậy màn vừa mở không giật lại từ 0, và golden test chụp ở frame đầu/`100 ms` không bị lệch pixel vì giá trị ban đầu chưa đổi).
  - Tôn trọng **`MediaQuery.disableAnimationsOf(context)`**: khi người dùng bật "Tắt hiệu ứng động" ở Android Accessibility, thời lượng chuyển về `Duration.zero`.

## Trạng thái

| Hạng mục | Khi bình thường | Chế độ tối | Cỡ chữ 200% | Tắt hiệu ứng động (A11y) |
|---|---|---|---|---|
| Vầng sắc `Hôm nay` | Mờ 7% tan vào `#F4F6F5` | Mờ 9% tan vào `#0B0E0D` | Không chiếm chiều cao, không ảnh hưởng reflow | Giữ tĩnh, không nhấp nháy |
| Minh họa `EmptyState` | Vòng + điểm vector theo `tone` | Tự đổi sang màu tối của `DsTone` | Tự xếp dọc trong `SingleChildScrollView`, không cắt chữ | Tĩnh |
| Thanh tiến độ | Trượt mượt `240 ms` khi giá trị đổi | Giữ đúng màu sáng/tối & `BarPattern` | Giữ nguyên kích thước thanh và vạch mốc | Nhảy tức thì (`0 ms`) |

## Ảnh hưởng Golden & Test cần lưu ý trước khi làm

1. `EmptyState` có mặt trong bộ golden `packages/design_system/test/design_system_test.dart` (`widgets_{light|dark}_{1|2}x.png`): nếu đổi hình nền sau `IconBadge` của `EmptyState`, bộ ảnh golden của `design_system` sẽ cần sinh lại trên Linux CI (`workflow_dispatch` với `update_goldens`).
2. Các thanh tiến độ (`TwoSegmentProgressBar`, `RangeProgressBar`, `MacroShareBar`) chạy từ giá trị ban đầu -> không đổi ảnh golden hiện có, nhưng sẽ có thêm unit/widget test xác nhận cập nhật mượt theo `pump(Duration)` và tôn trọng `disableAnimations`.
3. Kiểm tra bằng `architecture_rules_test.dart` và đo lại thời gian khung hình đầu (`TodayScreen`) để bảo đảm không ảnh hưởng hiệu năng khởi động.

## Đợt 2: Chuyển động đồng bộ, vầng sắc các màn trụ cột & vi tương tác

Tiếp nối Đợt 1 (đã hoàn tất vầng mint ở `Hôm nay` + `Chào mừng`, minh họa `EmptyState` / `WelcomeView`, highlight nhóm vi chất khi mở, căn thẻ `Nước uống` và trượt mượt cho `TwoSegmentProgressBar`, `RangeProgressBar`, `MacroShareBar`). Đợt 2 đồng bộ phần chuyển động và điểm nhấn còn lại mà **không đổi dữ liệu, lời lẽ, số chạm hay nền phẳng của danh sách dài**.

### Luồng & tương tác Đợt 2

```mermaid
flowchart LR
  A[Vừa ghi món / bổ sung / tập] --> B[Số kcal + vòng EnergyArcGauge, TargetRangeBar, thanh kho trượt khớp 240 ms]
  C[Mở tab Bổ sung / Nước / Lịch tập / Vận động] --> D[Thấy vầng sắc nhẹ đúng màu trụ cột trên đỉnh, mờ hết khi cuộn]
  E[Chạm gập/mở nhóm hoặc Chi tiết chất] --> F[Khối con mở mượt 200 ms, mũi tên xoay 180°, chế độ Hôm nay/7/30 ngày chuyển nhẹ + rung chọn]
```

### Danh sách màn hình & thành phần Đợt 2

| Hạng mục / Thành phần | Thay đổi hình thức | Phạm vi áp dụng | Không đổi |
|---|---|---|---|
| `EnergyArcGauge` (`app/lib/ui/common/data_viz.dart`) | Thay `TweenAnimationBuilder` khởi chạy từ `0` bằng `AnimatedNumericValues(values: [rawRatio, safeConsumed])` (`240 ms`, `Curves.easeOutCubic`): số `kcal` ở giữa đếm mượt khớp với vòng cung khi giá trị đổi, dựng lần đầu đứng yên ngay giá trị thật | Thẻ `Năng lượng` (chỉ khi hiện calo) | Bố cục vòng `112`/`128 dp`, màu cảnh báo, Semantics |
| `TargetRangeBar` (`packages/design_system`) | Bọc họa sĩ thanh bằng `AnimatedNumericValues(values: [safePct, safeMin, safeMax])` (`240 ms`) để chấm tròn trượt mượt khi tỷ lệ Đạm/Béo/Carb đổi | Bảng đa lượng trong `Năng lượng` (`MacroTable`) | Nhãn `%`, màu ngoài khoảng, vạch khoảng |
| Thanh mức kho (`supplements_screen.dart`) | Bọc `LinearProgressIndicator(value: ratio)` trong `AnimatedNumericValues(values: [ratio])` (`240 ms`) khi số đơn vị còn lại cập nhật | Tab `Bổ sung` (thẻ sản phẩm trong kho) | Chiều cao `6 dp`, bo tròn, màu `warning`/`supplementSource` |
| Mở/đóng mượt + `Chevron.expand` xoay 180° (`200 ms`, `Curves.easeOutCubic`) | (1) `Chevron.expand` (`design_system`): xoay liên tục 180° qua nửa hành trình khi đổi trạng thái, **kết thúc ở đúng icon `chevronUp`/`chevronDown` không xoay** và đứng yên ở lần dựng đầu; (2) Dùng helper `AnimatedExpand` (`AnimatedSize`, `200 ms`, gắn ở `NutrientGroupList`, `EnergyAndMacroCard` bảng đa lượng, `ActivityWeeklyScreen` danh sách buổi tuần, `NutrientDetailScreen` danh sách chất cùng ngày; `ExpandRow` giữ `ExpansionTile` có sẵn) | Mọi nhóm gập/mở ở `Hôm nay`, `Vận động`, `Chi tiết chất`, `Chi tiết sản phẩm` | Nội dung khi gập (chỉ gắn vào cây khi mở), màu chọn `ds.selected`, `find.byIcon(chevronUp/Down)` |
| Vầng sắc nhẹ theo tông trụ cột (`AmbientScaffold` + `DsAppBar(transparentWhenAtTop: true)`) | Mở rộng cơ chế mờ dần theo `120 dp` cuộn đầu của `HomeScreen` (dùng helper chung `ScrollGlowOpacity`, không lặp code): tab `Bổ sung` (`ds.series2.color`, xanh dương), `WaterScheduleScreen` (`ds.series4.color`, xanh trời), `WorkoutPlansScreen` & `ActivityWeeklyScreen` (`ds.series5.color`, hồng); độ đậm giữ nhẹ (`0.11` sáng / `0.14` tối, hoặc `opacity: 0.8` trên `AmbientTopGlow`) để các màn phụ vẫn thanh thoát; **giữ `MeScreen` nền phẳng** | `HomeScreen` (tab 0 & 1), `WaterScheduleScreen`, `WorkoutPlansScreen`, `ActivityWeeklyScreen` | Độ tương phản chữ đầu trang, viền vạch `DsAppBar` khi đã cuộn |
| Chuyển chế độ & vi tương tác `HapticFeedback` | (1) `NutrientDetailScreen`: bọc vùng thẻ nội dung dưới `PillSegmented<NutrientDetailMode>` trong `AnimatedSwitcher` (`180 ms`, fade nhẹ, `0 ms` khi tắt animation); (2) Thêm `unawaited(HapticFeedback.selectionClick())` khi chạm đổi chế độ `Hôm nay / 7 ngày / 30 ngày`, chạm chọn cột ngày trên `DailyBarChart`, bấm chip lọc vi chất trên `Hôm nay` (`NutrientFilterBar`), và bấm `<` / `>` / `»` đổi ngày trên thanh đầu `Hôm nay` | `NutrientDetailScreen`, `HomeScreen`, `NutrientGroups` | Dữ liệu 30 ngày, Semantics, tốc độ cuộn |

### Chi tiết kỹ thuật & trạng thái Đợt 2

```
1. Thanh đầu có vầng trụ cột (Bổ sung: xanh dương · Nước: xanh trời · Tập: hồng)
┌──────────────────────────────────┐  ─┐
│░░░░ (vầng tông series, ~80% Hôm nay) │ DsAppBar(transparentWhenAtTop: true)
│ ← Bổ sung / Thời gian biểu nước  │   │ cuộn > 0 px -> AppBar đặc + viền mờ
├──────────────────────────────────┤   ▼ mờ dần theo 120 dp cuộn -> ds.canvas phẳng
```

| Hạng mục | Bình thường & Tối | Cỡ chữ 200% | Tắt hiệu ứng động (`disableAnimations`) |
|---|---|---|---|
| `EnergyArcGauge`, `TargetRangeBar`, thanh kho | Trượt mượt `240 ms` khi giá trị đổi; dựng lần đầu đứng ngay đích | Không đổi bố cục chữ | Nhảy tức thì (`Duration.zero`) |
| `AnimatedExpand` & `Chevron.expand` | Mở/đóng mượt `200 ms`; khi dừng luôn giữ đúng `AppIcons.chevronUp`/`chevronDown` | Không kẹt chiều cao (`AnimatedSize` cập nhật động) | Mở/đóng tức thì (`Duration.zero`) |
| Vầng sắc màn trụ cột | Chỉ ở vùng đỉnh ~`260 dp`, mờ hết sau `120 dp` cuộn; `MeScreen` luôn phẳng | Không chiếm chiều cao dọc | Vẫn mờ tĩnh theo cuộn, không tự nhấp nháy |
| `AnimatedSwitcher` 30 ngày + Haptic | Fade nhanh `180 ms`; rung `selectionClick` ngắn trên Android | Cuộn bình thường | Chuyển tức thì (`Duration.zero`) |

### Ảnh hưởng Golden & Test cần lưu ý trước khi làm Đợt 2

1. Mọi animation mới (`EnergyArcGauge`, `TargetRangeBar`, thanh kho, `Chevron.expand`, `AnimatedExpand`, `AnimatedSwitcher`) đều bắt đầu ở **trạng thái đã ổn định** khi dựng lần đầu → **không làm đổi ảnh golden** của `design_system` hay `app`.
2. `Chevron.expand` khi kết thúc animation (và lúc dựng đầu) luôn dựng đúng `Icon(AppIcons.chevronUp)` / `Icon(AppIcons.chevronDown)` nên mọi test tìm `find.byIcon(AppIcons.chevronUp/Down)` giữ nguyên kết quả.
3. Với `AnimatedExpand`, kiểm lại các test chạm mở nhóm vi chất (`nutrient_groups_screen_test.dart`, `nutrients_7_day_test.dart`, `activity_weekly_test.dart`) đang dùng `pump()` hay `pumpAndSettle()` khi đo kích thước/tọa độ ngay sau lúc chạm.
4. Viết helper chung cho `ScrollFadeGlow` (hoặc tái sử dụng `AmbientScaffold` + controller gắn `ScrollController` / `NotificationListener`) thay vì chép lại logic mờ `120 dp` ở nhiều màn.

## Kiểm theo nguyên tắc (`docs/design/README.md`)

- [x] Đã rà Đợt 2 sau khi code: không đổi chữ/thuật ngữ, giữ nguyên `Ẩn số calo`, giữ vùng chạm ≥ 32 dp, không ảnh nền hay quảng cáo.
- [x] Đợt 1 đã đạt toàn bộ mục kiểm dưới đây:
- [x] Lời lẽ đúng vai tham chiếu, không đổi chữ hay thêm thuật ngữ/viết tắt chuẩn
- [x] Ẩn số calo vẫn giữ nguyên (khi ẩn calo, thẻ Năng lượng vẫn ẩn như cũ)
- [x] Không đổi luồng thao tác, giữ tối đa 3 lần chạm cho thao tác chính
- [x] Cỡ chữ 200%, vùng chạm tối thiểu 32 dp, độ tương phản ≥ 4,5:1 sáng/tối
- [x] Không ảnh nền toàn màn hình, không thư viện ngoài, 100% offline
- [x] Không đặt quảng cáo hay chừa chỗ quảng cáo

## Đổi ngày 21/12/2026: vầng phủ cả màn ở tab Hôm nay, Bổ sung

Chủ dự án thấy màu nền ở tab Hôm nay và Bổ sung "chỉ có nửa màn hình", muốn đậm hơn và phủ cả màn; chọn "đứng yên, luôn
hiện" và "gấp đôi".

- Tab Hôm nay, Bổ sung: vầng sắc phủ cả màn (`AmbientScaffold(glowFill: true)`), đậm ở đỉnh, nhạt dần xuống đáy nhưng
  đáy vẫn còn một phần tư độ đậm, không về hẳn nền phẳng. Cuộn không làm mờ vầng.
- Độ đậm gấp đôi (`glowIntensity: 2`; Bổ sung 0,8 lần của Hôm nay). Độ đậm ở tâm vầng bị chặn theo từng màu
  (`AmbientTopGlow.maxAlpha`): chữ tiêu đề nhóm (`sectionTitle`, cỡ 13) và chữ phụ đè trên vầng phải giữ tương phản
  4,5:1. Nền sáng với màu thương hiệu: gấp đôi (0,28) chỉ còn 4,32:1 nên dừng ở khoảng 0,24; xem ngày cũ (màu trung
  tính) dừng thấp hơn.
- Thanh trên: trong suốt khi ở đầu trang; nội dung cuộn dưới thì nền đặc cùng tông với vầng (`AmbientTopGlow.topTint`)
  kèm vạch viền mờ.
- Màn Nước uống, Lịch tập, Vận động 7 ngày, Chào mừng giữ vầng đỉnh màn mờ dần khi cuộn như cũ. Tab Tôi giữ nền phẳng.

## Đổi ngày 02/01/2027: tab Hôm nay, Bổ sung về nền phẳng

Chủ dự án thấy nền màu làm màn khó nhìn hơn và chọn nền phẳng. Phần này thay mục ngày 21/12/2026 và mục 1 của Đợt 1 cho
hai tab.

- Ba tab Hôm nay, Bổ sung, Tôi cùng nền phẳng (`canvas`), cả khi cuộn và khi xem ngày cũ. Màu chỉ còn ở chỗ có ý nghĩa:
  thanh lượng chất, "Vượt", nút chính. Chữ xám ngoài thẻ đo trên S24 từ 4,8:1 lên 5,7:1.
- Màn Nước uống, Lịch tập, Vận động 7 ngày, Chào mừng giữ vầng đỉnh màn. Ở mọi màn có thanh trên trong suốt, giờ và pin
  của máy phải theo nền: tối trên nền sáng, sáng trên nền tối.
