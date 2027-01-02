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
import '../view_models/me_view_model.dart';
import 'text_size_row.dart';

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

  /// Thanh cỡ chữ đứng yên dưới ngón tay khi cả trang đổi cỡ chữ.
  final _textSizeKey = GlobalKey();

  late final _saves = [widget.viewModel.setThemeMode, widget.viewModel.setTextScale];

  @override
  void initState() {
    super.initState();
    widget.viewModel.activate();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(widget.viewModel.refreshReminderAccess()));
    for (final save in _saves) {
      save.addListener(_onSaveResult);
    }
  }

  @override
  void dispose() {
    for (final save in _saves) {
      save.removeListener(_onSaveResult);
    }
    _lifecycle.dispose();
    super.dispose();
  }

  /// Đổi giao diện, cỡ chữ lỗi thì báo như mọi lần ghi khác, rồi xóa kết quả để không báo lại.
  void _onSaveResult() {
    if (!mounted) return;
    for (final save in _saves.where((s) => s.error)) {
      save.clearResult();
      AppFeedback.showSnack(context, AppLocalizations.of(context).saveFailedSnack);
    }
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

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        // Lần sao lưu gần nhất của cả tệp và Drive (đặc tả audit-decisions-2026-12, T1).
        final backup = vm.backupStatus;
        final lastBackup = backup.lastAt;
        return AnchoredListView(
          anchor: _textSizeKey,
          // Đáy chừa thanh tab nổi của màn chính (MediaQuery, thiết kế floating-nav).
          padding: const EdgeInsets.only(bottom: AppSpacing.lg).withSystemBottom(context),
          children: [
            // Nhóm đầu trang cách thanh trên 8 (thiết kế dai-tu-giao-dien, khung K1).
            SectionHeader.aboveCard(l10n.meGroupProfile, top: AppSpacing.sm),
            _group([
              _MeRow(
                icon: AppDuotone.profile,
                title: l10n.meProfile,
                subtitle: _profileSummary(l10n, vm.profile),
                onTap: () => push(AppRoutes.profile),
              ),
              _MeRow(
                icon: AppDuotone.time,
                title: l10n.meDayTimes,
                subtitle: _mealSummary(l10n, vm.dayTimes),
                onTap: () => push(AppRoutes.dayTimes),
              ),
              // Kho dùng chung chỉ bật, tắt ở đây; người nhà xem ở tab Bổ sung (chủ dự án 20/12/2026).
              SwitchRow(
                key: const ValueKey('me-household-switch'),
                leading: IconBadge(AppDuotone.household, tone: context.dsColors.brand),
                title: l10n.householdTitle,
                subtitle: !vm.household.enabled
                    ? l10n.householdMeHint
                    : vm.household.members == 0
                    ? l10n.householdMeOnEmpty
                    : l10n.householdMeOnMembers(vm.household.members),
                value: vm.household.enabled,
                onChanged: vm.setHouseholdEnabled.execute,
              ),
            ]),
            SectionHeader.aboveCard(l10n.meGroupReminders),
            _group([
              _MeRow(
                icon: AppDuotone.reminder,
                title: l10n.meReminders,
                subtitle: !vm.notificationsEnabled
                    ? l10n.meRemindersOff
                    : vm.remindersNoPermission
                    ? l10n.meRemindersNoPermission
                    : vm.remindersMayBeLate
                    ? l10n.meRemindersMayBeLate
                    : l10n.meRemindersOn,
                onTap: () => push(AppRoutes.reminders),
              ),
              _MeRow(
                icon: AppDuotone.display,
                title: l10n.meDisplay,
                subtitle: vm.hideCalories ? l10n.meCaloriesHidden : l10n.meCaloriesShown,
                onTap: () => push(AppRoutes.displaySettings),
              ),
              // Giao diện ra ngoài, một chạm: theo máy, sáng hay tối (chủ dự án yêu cầu 06/12/2026).
              _ThemeRow(mode: vm.themeMode, onChanged: vm.setThemeMode.execute),
              // Chỉnh ngay tại dòng, không mở bảng (chủ dự án yêu cầu 02/01/2027).
              TextSizeRow(viewModel: vm, sliderKey: _textSizeKey),
            ]),
            SectionHeader.aboveCard(l10n.meGroupBackup),
            _group([
              _MeRow(
                icon: AppDuotone.backup,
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
            ]),
            SectionHeader.aboveCard(l10n.meGroupPrivacy),
            _group([
              _MeRow(icon: AppDuotone.privacy, title: l10n.mePrivacy, onTap: () => push(AppRoutes.privacy)),
              _MeRow(icon: AppDuotone.sources, title: l10n.meSources, onTap: () => push(AppRoutes.sources())),
            ]),
          ],
        );
      },
    );
  }

  /// Một nhóm dòng trong thẻ nhóm, cách lề màn 16.
  static Widget _group(List<Widget> rows) => Gutter(child: GroupCard(children: rows));
}

/// Dòng Giao diện ngay ở tab Tôi: nút chọn viên thuốc ba ô chỉ có biểu tượng (theo máy, sáng, tối), chọn bằng một chạm;
/// mỗi ô có tên đọc cho trình đọc màn hình. Đủ chỗ thì nút chọn cùng dòng với tên (chủ dự án 10/12/2026: một dòng);
/// không đủ (chữ lớn) thì nút chọn xuống dưới, dòng phụ ghi giá trị đang chọn.
class _ThemeRow extends StatelessWidget {
  const _ThemeRow({required this.mode, required this.onChanged});

  final AppThemeMode mode;
  final ValueChanged<AppThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    PillSegment<AppThemeMode> segment(AppThemeMode value, IconData icon, String name) =>
        PillSegment(value: value, icon: Icon(icon), semanticLabel: name);
    return PickerRow<AppThemeMode>(
      leading: IconBadge(AppDuotone.appearance, tone: context.dsColors.brand),
      title: l10n.displayThemeHeader,
      segments: [
        segment(AppThemeMode.system, AppIcons.themeSystem, l10n.displayThemeSystem),
        segment(AppThemeMode.light, AppIcons.themeLight, l10n.displayThemeLight),
        segment(AppThemeMode.dark, AppIcons.themeDark, l10n.displayThemeDark),
      ],
      selected: mode,
      onChanged: onChanged,
      selectedLabel: switch (mode) {
        AppThemeMode.system => l10n.displayThemeSystem,
        AppThemeMode.light => l10n.displayThemeLight,
        AppThemeMode.dark => l10n.displayThemeDark,
      },
    );
  }
}

/// Một dòng mở màn con: ô biểu tượng màu thương hiệu như mọi dòng của tab (chủ dự án 10/12/2026: kể cả Nhắc giờ, cho đồng
/// bộ), mũi tên ở đuôi. Dòng phụ cần nhắc (vd. lâu chưa sao lưu) có biểu tượng và màu chú ý.
class _MeRow extends StatelessWidget {
  const _MeRow({required this.icon, required this.title, this.subtitle, this.warning = false, required this.onTap});

  final DuotoneIconData icon;
  final String title;
  final String? subtitle;
  final bool warning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListRow(
      leading: IconBadge(icon, tone: context.dsColors.brand),
      title: title,
      subtitle: subtitle,
      subtitleStyle: warning ? TextStyle(color: context.wwColors.warning) : null,
      subtitleIcon: warning ? const Icon(AppIcons.warning) : null,
      trailing: const Chevron(),
      onTap: onTap,
    );
  }
}
