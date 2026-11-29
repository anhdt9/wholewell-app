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
}
