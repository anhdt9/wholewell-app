import 'dart:async';

import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../routing/app_router.dart';
import '../../common/common_widgets.dart';
import '../../core/date_time_format.dart';
import '../../core/push_once.dart';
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
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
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
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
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
