/// ViewModel của màn Thêm người nhà, Sửa thông tin (thiết kế kho-dung-chung): hồ sơ vắn tắt nhập nhanh trên một màn.
library;

import 'package:app_core/app_core.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:health_engine/health_engine.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/household_repository.dart';
import '../../../data/repositories/table_cache.dart';

/// Lỗi của từng mục khi bấm Lưu.
enum MemberFormError { name, duplicate, age, sex, pregnant, caution, consent }

/// Tuổi nhập được ở màn (như màn Điều kiện); chỉ từ [householdMinLimitsAge] mới so giới hạn.
const memberMinAge = 1;
const memberMaxAge = 120;

class MemberFormViewModel extends ChangeNotifier {
  /// [memberId] null: thêm người mới.
  MemberFormViewModel({required HouseholdRepository household, this.memberId})
    : _household = household,
      _today = dayKey(clock.now()) {
    _data = household.watch(_today, _onData);
    save = Command0(_save);
    _onData();
  }

  final HouseholdRepository _household;
  final int? memberId;
  final String _today;
  late final CacheHandle<HouseholdData> _data;

  /// Lưu; trả mã người nhà.
  late final Command0<int> save;

  bool get isEdit => memberId != null;
  bool get loaded => _data.loaded;
  bool get loadFailed => !loaded && anyFirstLoadFailed([_data]);
  Future<void> retryLoad() => retryFailedLoads([_data]);

  bool _filled = false;

  /// Hồ sơ đã lưu khi sửa: giữ mốc nhập tuổi, ngày trả lời câu thận trọng nếu không đổi.
  HouseholdMemberProfile? _saved;
  String name = '';
  String ageText = '';
  Sex? sex;
  bool? pregnant;
  bool? caution;
  int color = 0;
  bool consent = false;
  bool showErrors = false;

  /// Điền sẵn khi sửa; màu chưa ai dùng khi thêm. Chỉ một lần, khi dữ liệu đọc xong.
  void _onData() {
    if (_filled || !_data.loaded) {
      notifyListeners();
      return;
    }
    _filled = true;
    final members = _data.value.members.map((m) => m.member).toList();
    if (memberId case final id?) {
      for (final m in members) {
        if (m.id != id) continue;
        name = m.name;
        color = m.color;
        if (m.profile case final p?) {
          _saved = p;
          ageText = '${p.ageAt(clock.now())}';
          sex = p.sex;
          pregnant = p.sex == Sex.female ? false : null;
          caution = p.caution;
        }
      }
    } else {
      final used = {for (final m in members) m.color};
      color = List.generate(householdMemberColors, (i) => i).firstWhere((c) => !used.contains(c), orElse: () => 0);
    }
    notifyListeners();
  }

  int? get age {
    final v = int.tryParse(ageText.trim());
    return v == null || v < memberMinAge || v > memberMaxAge ? null : v;
  }

  /// Đủ điều kiện so giới hạn: từ 18 tuổi, không mang thai, không cho con bú.
  bool get eligible => (age ?? 0) >= householdMinLimitsAge && !(sex == Sex.female && pregnant == true);

  /// Hiện dòng "Không so giới hạn an toàn cho {tên}" (không phải lỗi).
  bool get showNotChecked => (age != null && age! < householdMinLimitsAge) || (sex == Sex.female && pregnant == true);

  void setName(String v) {
    name = v;
    notifyListeners();
  }

  void setAgeText(String v) {
    ageText = v;
    notifyListeners();
  }

  void setSex(Sex v) {
    sex = v;
    if (v == Sex.male) pregnant = null;
    notifyListeners();
  }

  void setPregnant(bool v) {
    pregnant = v;
    notifyListeners();
  }

  void setCaution(bool v) {
    caution = v;
    notifyListeners();
  }

  void setColor(int v) {
    color = v;
    notifyListeners();
  }

  void setConsent(bool v) {
    consent = v;
    notifyListeners();
  }

  bool get _duplicate {
    final n = name.trim().toLowerCase();
    return _data.value.members.any((m) => m.member.id != memberId && m.member.name.toLowerCase() == n);
  }

  /// Lỗi đang có, theo thứ tự trên màn.
  Set<MemberFormError> get errors => {
    if (name.trim().isEmpty) MemberFormError.name else if (_duplicate) MemberFormError.duplicate,
    if (age == null) MemberFormError.age,
    if (sex == null) MemberFormError.sex,
    if (sex == Sex.female && pregnant == null) MemberFormError.pregnant,
    if (eligible && caution == null) MemberFormError.caution,
    if (!isEdit && !consent) MemberFormError.consent,
  };

  /// Lỗi của mục [e], chỉ sau lần bấm Lưu đầu tiên.
  bool hasError(MemberFormError e) => showErrors && errors.contains(e);

  /// Bấm Lưu: có lỗi thì hiện lỗi, trả false; không thì true (màn gọi [save]).
  bool validate() {
    showErrors = true;
    notifyListeners();
    return errors.isEmpty;
  }

  bool get hasChanges => name.isNotEmpty || ageText.isNotEmpty || sex != null || consent;

  HouseholdMemberInput get input => HouseholdMemberInput(name: name.trim(), color: color, profile: _profile());

  /// Tuổi không đổi so với tuổi đang tính từ hồ sơ cũ thì giữ tuổi và ngày nhập cũ (tuổi vẫn tăng đúng hạn, không tăng
  /// hai lần); câu trả lời thận trọng không đổi thì giữ ngày trả lời cũ.
  HouseholdMemberProfile? _profile() {
    if (!eligible) return null;
    final saved = _saved;
    final keepAge = saved != null && saved.ageAt(clock.now()) == age;
    final keepCaution = saved != null && saved.caution == caution;
    return HouseholdMemberProfile(
      ageYears: keepAge ? saved.ageYears : age!,
      ageEnteredOn: keepAge ? saved.ageEnteredOn : _today,
      sex: sex!,
      caution: caution!,
      cautionAnsweredOn: keepCaution ? saved.cautionAnsweredOn : _today,
    );
  }

  Future<Result<int>> _save() async {
    if (memberId case final id?) {
      final r = await _household.updateMember(id, input);
      return switch (r) {
        Ok() => Result.ok(id),
        Err(:final error) => Result.error(error),
      };
    }
    return _household.addMember(input);
  }

  @override
  void dispose() {
    _data.cancel();
    save.dispose();
    super.dispose();
  }
}
