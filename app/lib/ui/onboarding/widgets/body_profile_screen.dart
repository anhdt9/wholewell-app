import 'package:health_engine/health_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/number_format.dart';
import '../../../l10n/app_localizations.dart';
import '../../body_metrics_fields.dart';
import '../../common/common_widgets.dart';
import '../view_models/onboarding_view_model.dart';

/// Bước 3/3: Hồ sơ cơ thể (sau khi đã có đồng ý và tuổi từ bước Điều kiện), route `/body-profile`.
class OnboardingBodyProfileScreen extends StatefulWidget {
  const OnboardingBodyProfileScreen({super.key, required this.viewModel});

  final OnboardingViewModel viewModel;

  @override
  State<OnboardingBodyProfileScreen> createState() => _OnboardingBodyProfileScreenState();
}

class _OnboardingBodyProfileScreenState extends State<OnboardingBodyProfileScreen> {
  /// Chỉ khác null khi người dùng chọn ngay ở màn này (dữ liệu tạo khi bước Điều kiện chưa hỏi giới tính).
  Sex? _pickedSex;
  ActivityLevel? _level;
  final _heightCtl = TextEditingController();
  final _weightCtl = TextEditingController();
  BodyMeasureValidation? _heightCheck;
  BodyMeasureValidation? _weightCheck;
  bool _inited = false;
  bool _saving = false;
  bool _saveFailed = false;

  OnboardingViewModel get _vm => widget.viewModel;

  Sex? get _sex => _pickedSex ?? _vm.knownSex;

  /// Đã chọn ở bước Điều kiện thì không hỏi lại. Đã chọn ở màn này thì giữ ô, kể cả khi hồ sơ vừa lưu xong.
  bool get _askSex => _vm.settingsLoaded && (_pickedSex != null || _vm.knownSex == null);

  @override
  void initState() {
    super.initState();
    _vm.addListener(_prefill);
    _prefill();
  }

  /// Tiếp tục bước dở: điền sẵn hồ sơ đã có một lần, khi cache cài đặt đọc xong.
  void _prefill() {
    if (_inited || !_vm.settingsLoaded) return;
    _inited = true;
    final p = _vm.profile;
    if (p == null) return;
    setState(() {
      _level = p.activityLevel;
      _heightCtl.text = fmtInput(p.heightCm);
      _weightCtl.text = fmtInput(p.weightKg);
      _heightCheck = BodyMeasureValidation.validateHeight(_heightCtl.text);
      _weightCheck = BodyMeasureValidation.validateWeight(_weightCtl.text);
    });
  }

  @override
  void dispose() {
    _vm.removeListener(_prefill);
    _heightCtl.dispose();
    _weightCtl.dispose();
    super.dispose();
  }

  void _revalidate() {
    setState(() {
      _heightCheck = _heightCtl.text.trim().isEmpty ? null : BodyMeasureValidation.validateHeight(_heightCtl.text);
      _weightCheck = _weightCtl.text.trim().isEmpty ? null : BodyMeasureValidation.validateWeight(_weightCtl.text);
      _saveFailed = false;
    });
  }

  Future<void> _submit() async {
    final hc = BodyMeasureValidation.validateHeight(_heightCtl.text);
    final wc = BodyMeasureValidation.validateWeight(_weightCtl.text);
    setState(() {
      _heightCheck = hc;
      _weightCheck = wc;
    });
    final sex = _sex;
    final level = _level;
    if (sex == null || level == null || !hc.isValid || !wc.isValid) return;

    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    await _vm.saveBodyProfile.execute((sex: sex, heightCm: hc.value!, weightKg: wc.value!, level: level));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveFailed = !_vm.saveBodyProfile.completed;
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _vm, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hc = _heightCheck;
    final wc = _weightCheck;
    final canSubmit = _sex != null && _level != null && hc != null && wc != null && hc.isValid && wc.isValid;

    return StepScaffold(
      stepLabel: l10n.onbStep(3, 3),
      primaryLabel: l10n.onbDone,
      busy: _saving,
      onPrimary: canSubmit ? _submit : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: BodyMetricsFields(
              sex: _sex,
              showSex: _askSex,
              onSexChanged: (s) => setState(() => _pickedSex = s),
              heightCtl: _heightCtl,
              weightCtl: _weightCtl,
              heightCheck: _heightCheck,
              weightCheck: _weightCheck,
              level: _level,
              onLevelChanged: (l) => setState(() => _level = l),
              onChanged: _revalidate,
              enabled: !_saving,
              levelThresholds: _vm.levelThresholds,
            ),
          ),
          Gutter(
            top: AppSpacing.md,
            child: Text(l10n.onbCaloriesHint, style: Theme.of(context).textTheme.bodySmall),
          ),
          if (_saveFailed) Gutter(top: AppSpacing.md, child: FieldErrorText(l10n.saveFailedSnack)),
        ],
      ),
    );
  }
}
