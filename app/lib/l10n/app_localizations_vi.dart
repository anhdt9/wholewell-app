// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get saveFailedSnack => 'Chưa lưu được. Thử lại';

  @override
  String get readFailedSnack => 'Chưa đọc được dữ liệu.';

  @override
  String get retryAction => 'Thử lại';

  @override
  String get meGroupProfile => 'Hồ sơ & Lịch sinh hoạt';

  @override
  String get meGroupReminders => 'Nhắc giờ & Hiển thị';

  @override
  String get meGroupBackup => 'Sao lưu';

  @override
  String get meGroupPrivacy => 'Quyền riêng tư & Nguồn';

  @override
  String get meProfile => 'Hồ sơ';

  @override
  String get meProfileEmpty => 'Chưa có thông tin';

  @override
  String meProfileSummaryFemale(int age, int heightCm, int weightKg) {
    return 'Nữ · $age tuổi · $heightCm cm · $weightKg kg';
  }

  @override
  String meProfileSummaryMale(int age, int heightCm, int weightKg) {
    return 'Nam · $age tuổi · $heightCm cm · $weightKg kg';
  }

  @override
  String get meDayTimes => 'Giờ trong ngày';

  @override
  String meMealBreakfast(String time) {
    return 'Sáng $time';
  }

  @override
  String meMealLunch(String time) {
    return 'Trưa $time';
  }

  @override
  String meMealDinner(String time) {
    return 'Tối $time';
  }

  @override
  String get meMealSnacksOnly => 'Chỉ bữa phụ';

  @override
  String get meReminders => 'Nhắc giờ';

  @override
  String get meRemindersOn => 'Đang bật';

  @override
  String get meRemindersOff => 'Chưa bật';

  @override
  String get meDisplay => 'Hiển thị';

  @override
  String get meCaloriesHidden => 'Đang ẩn số calo';

  @override
  String get meCaloriesShown => 'Đang hiện số calo';

  @override
  String get meBackup => 'Sao lưu và khôi phục';

  @override
  String get meBackupNever => 'Chưa sao lưu qua tệp';

  @override
  String meBackupLast(String time) {
    return 'Lần gần nhất: $time';
  }

  @override
  String get mePrivacy => 'Quyền riêng tư';

  @override
  String get meSources => 'Nguồn số liệu';

  @override
  String get displayHideCalories => 'Ẩn số calo';

  @override
  String get displayHideCaloriesHint => 'App vẫn tính, chỉ không hiện con số.';

  @override
  String get displayShowTipCard => 'Hiện thẻ \"Bạn có biết\"';

  @override
  String get displayShowTipCardHint => 'Mỗi ngày một câu từ quy tắc lịch dùng sản phẩm trong kho.';
}
