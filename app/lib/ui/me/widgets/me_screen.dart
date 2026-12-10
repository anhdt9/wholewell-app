import 'dart:async';

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/app_theme_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
import '../../core/system_bar_padding.dart';
import '../../core/text_measure.dart';
import '../view_models/me_view_model.dart';
import 'display_settings_screen.dart';

/// Tab Tôi: bốn nhóm dòng (Hồ sơ và lịch sinh hoạt, Nhắc giờ và hiển thị, Sao lưu, Thông tin).
class MeScreen extends StatefulWidget {
  const MeScreen({super.key, required this.viewModel});

  final MeViewModel viewModel;

  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  // Quay lại từ cài đặt của máy thì đọc lại quyền cho dòng "Nhắc giờ" (đặc tả exact-reminder-notice).
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.viewModel.activate();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(widget.viewModel.refreshReminderAccess()));
    widget.viewModel.setThemeMode.addListener(_onThemeModeResult);
  }

  @override
  void dispose() {
    widget.viewModel.setThemeMode.removeListener(_onThemeModeResult);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Đổi giao diện lỗi thì báo như mọi lần ghi khác, rồi xóa kết quả để không báo lại.
  void _onThemeModeResult() {
    final command = widget.viewModel.setThemeMode;
    if (!command.error || !mounted) return;
    command.clearResult();
    AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
  }

  static String _mealSummary(AppLocalizations l10n, DayTimesSettings s) {
    final parts = <String>[
      if (s.hasBreakfast) l10n.meMealBreakfast(formatMinutesHhMm(s.breakfast)),
      if (s.hasLunch) l10n.meMealLunch(formatMinutesHhMm(s.lunch)),
      if (s.hasDinner) l10n.meMealDinner(formatMinutesHhMm(s.dinner)),
    ];
    // Dấu cách không ngắt giữa bữa và giờ: xuống dòng chỉ giữa các bữa, không để giờ rơi một mình.
    return parts.isEmpty ? l10n.meMealSnacksOnly : parts.map((p) => p.replaceAll(' ', ' ')).join(' · ');
  }

  static String _profileSummary(AppLocalizations l10n, Profile? p) {
    if (p == null) return l10n.meProfileEmpty;
    final h = p.heightCm.round();
    final w = p.weightKg.round();
    return p.sex == Sex.female
        ? l10n.meProfileSummaryFemale(p.ageYears, h, w)
        : l10n.meProfileSummaryMale(p.ageYears, h, w);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final l10n = AppLocalizations.of(context);

    void push(String location) => context.pushOnce<void>(location);
    void pushScreen(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        // Lần sao lưu gần nhất của cả tệp và Drive (đặc tả audit-decisions-2026-12, T1).
        final backup = vm.backupStatus;
        final lastBackup = backup.lastAt;
        return ListView(
          // Đáy chừa thanh tab nổi của màn chính (MediaQuery, thiết kế floating-nav).
          padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
          children: [
            SectionHeader(l10n.meGroupProfile),
            _MeRow(
              icon: Symbols.person,
              title: l10n.meProfile,
              subtitle: _profileSummary(l10n, vm.profile),
              onTap: () => push(AppRoutes.profile),
            ),
            _MeRow(
              icon: Symbols.schedule,
              title: l10n.meDayTimes,
              subtitle: _mealSummary(l10n, vm.dayTimes),
              onTap: () => push(AppRoutes.dayTimes),
            ),
            SectionHeader(l10n.meGroupReminders),
            _MeRow(
              icon: Symbols.notifications,
              title: l10n.meReminders,
              subtitle: !vm.notificationsEnabled
                  ? l10n.meRemindersOff
                  : vm.remindersMayBeLate
                  ? l10n.meRemindersMayBeLate
                  : l10n.meRemindersOn,
              onTap: () => push(AppRoutes.reminders),
            ),
            _MeRow(
              icon: Symbols.visibility,
              title: l10n.meDisplay,
              subtitle: vm.hideCalories ? l10n.meCaloriesHidden : l10n.meCaloriesShown,
              onTap: () => pushScreen(DisplaySettingsScreen(viewModel: vm)),
            ),
            // Giao diện ra ngoài, một chạm: theo máy, sáng hay tối (chủ dự án yêu cầu 06/12/2026).
            _ThemeRow(mode: vm.themeMode, onChanged: vm.setThemeMode.execute),
            SectionHeader(l10n.meGroupBackup),
            _MeRow(
              icon: Symbols.backup,
              title: l10n.meBackup,
              subtitle: lastBackup == null
                  ? l10n.meBackupNone
                  : l10n.meBackupLastAt(
                      fmtBackupDateTime(lastBackup),
                      backup.place == BackupPlace.drive ? l10n.meBackupPlaceDrive : l10n.meBackupPlaceFile,
                    ),
              warning: backup.shouldRemind,
              onTap: () => push(AppRoutes.backup),
            ),
            SectionHeader(l10n.meGroupPrivacy),
            _MeRow(icon: Symbols.lock, title: l10n.mePrivacy, onTap: () => push(AppRoutes.privacy)),
            _MeRow(icon: Symbols.menu_book, title: l10n.meSources, onTap: () => push(AppRoutes.sources())),
          ],
        );
      },
    );
  }
}

/// Dòng Giao diện ngay ở tab Tôi: tên và ba nút biểu tượng (theo máy, sáng, tối) chọn bằng một chạm. Nút chỉ có biểu
/// tượng nên chữ 200% không làm xuống dòng; mỗi nút có tên đọc cho trình đọc màn hình.
///
/// Đủ chỗ thì ba nút nằm cùng dòng với tên, sát lề phải, mỗi nút đúng vùng chạm 48 dp (chủ dự án 10/12/2026: một dòng);
/// nút đang chọn tô nền nên không cần dòng phụ ghi giá trị. Không đủ chỗ cho tên trên một dòng (chữ lớn) thì như trước:
/// tên, giá trị đang chọn ở dòng phụ, ba nút hết bề ngang bên dưới.
class _ThemeRow extends StatelessWidget {
  const _ThemeRow({required this.mode, required this.onChanged});

  final AppThemeMode mode;
  final ValueChanged<AppThemeMode> onChanged;

  static const _besidePickerWidth = 3 * kMinInteractiveDimension;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = switch (mode) {
      AppThemeMode.system => l10n.displayThemeSystem,
      AppThemeMode.light => l10n.displayThemeLight,
      AppThemeMode.dark => l10n.displayThemeDark,
    };
    ButtonSegment<AppThemeMode> segment(AppThemeMode value, IconData icon, String name) =>
        ButtonSegment(value: value, icon: Icon(icon), tooltip: name);
    final picker = SegmentedButton<AppThemeMode>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      segments: [
        segment(AppThemeMode.system, Symbols.brightness_auto, l10n.displayThemeSystem),
        segment(AppThemeMode.light, Symbols.light_mode, l10n.displayThemeLight),
        segment(AppThemeMode.dark, Symbols.dark_mode, l10n.displayThemeDark),
      ],
      selected: {mode},
      onSelectionChanged: (s) => onChanged(s.first),
    );
    const leading = Icon(Symbols.contrast);
    return LayoutBuilder(
      builder: (context, box) {
        // Đo bằng đúng kiểu chữ tên dòng của theme (15 sp, đậm 500).
        final theme = Theme.of(context);
        final title = measureTextWidth(
          l10n.displayThemeHeader,
          theme.listTileTheme.titleTextStyle ?? theme.textTheme.bodyLarge,
          scaler: MediaQuery.textScalerOf(context),
          direction: Directionality.of(context),
        );
        // Phần tên là dòng danh sách của app (lề 16, biểu tượng, khoảng `AppSize.rowGap` trước tên); sau tên cách 8 rồi ba nút, lề 16.
        // Khoảng 8 thay cho 16 của dòng danh sách để màn 320 dp vẫn đủ chỗ cho "Giao diện".
        final iconSize = IconTheme.of(context).size ?? 24;
        final room =
            box.maxWidth -
            (AppSpacing.lg + iconSize + AppSize.rowGap) -
            (AppSpacing.sm + _besidePickerWidth + AppSpacing.lg);
        if (title <= room) {
          return Row(
            children: [
              Expanded(
                child: ListTile(
                  contentPadding: const EdgeInsetsDirectional.only(start: AppSpacing.lg, end: AppSpacing.sm),
                  leading: leading,
                  title: Text(l10n.displayThemeHeader),
                ),
              ),
              SizedBox(width: _besidePickerWidth, child: picker),
              const SizedBox(width: AppSpacing.lg),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(leading: leading, title: Text(l10n.displayThemeHeader), subtitle: Text(current)),
            Gutter(bottom: AppSpacing.sm, child: picker),
          ],
        );
      },
    );
  }
}

/// Một dòng mở màn con. Dòng phụ cần nhắc (vd. lâu chưa sao lưu) có biểu tượng và màu cảnh báo.
class _MeRow extends StatelessWidget {
  const _MeRow({required this.icon, required this.title, this.subtitle, this.warning = false, required this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool warning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = subtitle;
    final color = context.wwColors.warning;
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: text == null
          ? null
          : !warning
          ? Text(text, style: tabularNumberStyle(null))
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(child: Icon(Symbols.warning, size: 16, color: color)),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(text, style: tabularNumberStyle(null).copyWith(color: color)),
                ),
              ],
            ),
      trailing: const Icon(Symbols.chevron_right),
      onTap: onTap,
    );
  }
}
