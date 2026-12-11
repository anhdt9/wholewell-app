import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/listenable_memo.dart';
import '../../../domain/number_format.dart';
import '../../../l10n/app_localizations.dart';
import '../../body_metrics_fields.dart';
import '../../common/common_widgets.dart';
import '../../common/form_dialog.dart';
import '../view_models/profile_view_model.dart';
import 'wipe_data_dialog.dart';

/// Hồ sơ (mở từ `Tôi -> Hồ sơ` hoặc nút `Sửa` ở dòng nhắc tuổi trên Hôm nay), hộp thoại toàn màn hình (K3), route
/// `/me/profile`.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.viewModel});

  final ProfileViewModel viewModel;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _ageCtl = TextEditingController();
  final _heightCtl = TextEditingController();
  final _weightCtl = TextEditingController();

  Sex _sex = Sex.female;
  ActivityLevel _level = ActivityLevel.lowActive;
  bool _caution = false;
  BodyMeasureValidation? _heightCheck;
  BodyMeasureValidation? _weightCheck;
  ProfileAgeIssue? _ageIssue;
  bool _inited = false;

  /// Giá trị sau khi điền sẵn, để hỏi "Bỏ thay đổi?" khi đã sửa.
  String _initial = '';

  /// Ô của từng lỗi, để cuộn tới ô lỗi khi bấm Lưu.
  final _ageKey = GlobalKey();
  final _bodyKey = GlobalKey();

  ProfileViewModel get _vm => widget.viewModel;

  /// Gộp theo nguồn: không tạo lại mỗi lần dựng, đổi ViewModel thì gộp lại (rà soát 09/12/2026, mục 9.1).
  final _changes = ListenableMemo();

  @override
  void initState() {
    super.initState();
    _initial = _snapshot();
    _vm.addListener(_prefill);
    _prefill();
  }

  /// Điền sẵn một lần, khi cache cài đặt đọc xong.
  void _prefill() {
    if (_inited || !_vm.loaded) return;
    _inited = true;
    _caution = _vm.caution;
    final p = _vm.profile;
    if (p != null) {
      _ageCtl.text = '${p.ageYears}';
      _heightCtl.text = fmtInput(p.heightCm);
      _weightCtl.text = fmtInput(p.weightKg);
      _sex = p.sex;
      _level = p.activityLevel;
      _heightCheck = BodyMeasureValidation.validateHeight(_heightCtl.text);
      _weightCheck = BodyMeasureValidation.validateWeight(_weightCtl.text);
    }
    _initial = _snapshot();
  }

  String _snapshot() => [_ageCtl.text, _heightCtl.text, _weightCtl.text, _sex.name, _level.name, _caution].join('|');

  @override
  void dispose() {
    _vm.removeListener(_prefill);
    _ageCtl.dispose();
    _heightCtl.dispose();
    _weightCtl.dispose();
    super.dispose();
  }

  void _revalidateMeasures() {
    setState(() {
      _heightCheck = BodyMeasureValidation.validateHeight(_heightCtl.text);
      _weightCheck = BodyMeasureValidation.validateWeight(_weightCtl.text);
    });
  }

  Future<void> _save() async {
    if (!_vm.loaded || _vm.busy) return;
    final ageIssue = _vm.ageIssue(_ageCtl.text);
    final hc = BodyMeasureValidation.validateHeight(_heightCtl.text);
    final wc = BodyMeasureValidation.validateWeight(_weightCtl.text);
    setState(() {
      _ageIssue = ageIssue;
      _heightCheck = hc;
      _weightCheck = wc;
    });
    if (ageIssue != null || !hc.isValid || !wc.isValid) {
      _reveal(ageIssue != null ? _ageKey : _bodyKey);
      return;
    }

    final profile = Profile(
      ageYears: int.parse(_ageCtl.text.trim()),
      sex: _sex,
      heightCm: hc.value!,
      weightKg: wc.value!,
      activityLevel: _level,
    );
    final saved = AppLocalizations.of(context).profileSaved;
    await _vm.save.execute((profile: profile, caution: _caution));
    if (!mounted || _vm.save.result == null) return;
    final ok = _vm.save.completed;
    _vm.save.clearResult();
    if (!ok) {
      await showSaveFailedDialog(context);
      return;
    }
    AppFeedback.showSnack(context, saved);
    Navigator.of(context).pop();
  }

  void _reveal(GlobalKey key) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final field = key.currentContext;
    if (field != null) Scrollable.ensureVisible(field, alignment: 0.1, duration: Durations.medium2);
  });

  String? _ageText(AppLocalizations l10n) => switch (_ageIssue) {
    null => null,
    ProfileAgeIssue.invalid => l10n.profileAgeInvalid(_vm.minProfileAge),
    ProfileAgeIssue.tooYoung => l10n.profileAgeTooYoung(_vm.minProfileAge),
  };

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _changes([_vm, _vm.save, _vm.wipeAll]), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = _vm.busy;

    return FormDialog(
      title: l10n.meProfile,
      onConfirm: _save,
      busy: busy,
      hasChanges: () => _snapshot() != _initial,
      body: !_vm.loaded
          ? const DelayedProgress()
          : SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Gutter(
                    key: _ageKey,
                    child: TextField(
                      controller: _ageCtl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.onbAge, errorText: _ageText(l10n)),
                      onChanged: (_) => setState(() => _ageIssue = _vm.ageIssue(_ageCtl.text)),
                    ),
                  ),
                  Padding(
                    key: _bodyKey,
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: BodyMetricsFields(
                      sex: _sex,
                      onSexChanged: (s) => setState(() => _sex = s),
                      heightCtl: _heightCtl,
                      weightCtl: _weightCtl,
                      heightCheck: _heightCheck,
                      weightCheck: _weightCheck,
                      level: _level,
                      onLevelChanged: (l) => setState(() => _level = l),
                      onChanged: _revalidateMeasures,
                      levelThresholds: _vm.levelThresholds,
                      suggestion: _vm.suggestion,
                    ),
                  ),
                  Gutter(
                    top: AppSpacing.lg,
                    child: YesNoField(
                      question: l10n.onbCautionQuestion,
                      value: _caution,
                      onChanged: (v) => setState(() => _caution = v),
                    ),
                  ),
                  // Chỉ khi giới tính đang chọn là nữ: với nam, dòng này vô nghĩa.
                  if (_sex == Sex.female)
                    Gutter(
                      top: AppSpacing.xl,
                      child: NoticeCard(message: l10n.profilePregnancyNote),
                    ),
                  // Dòng phá hủy trong thẻ nhóm cuối trang (thiết kế dai-tu-giao-dien).
                  Gutter(
                    top: _sex == Sex.female ? AppSpacing.md : AppSpacing.xl,
                    child: GroupCard(
                      children: [
                        DestructiveTile(
                          label: l10n.wipeAllAction,
                          onPressed: busy
                              ? null
                              : () => confirmAndWipeAllData(context, driveEnabled: _vm.driveEnabled, wipe: _vm.wipeAll),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
