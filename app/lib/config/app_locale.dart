/// Ngôn ngữ của app (ADR 0011, PR 5c): tiếng Việt, chuỗi của Material lấy từ `GlobalMaterialLocalizations` của
/// `material_ui` (không dùng bản của `flutter_localizations`). Dùng chung cho app và helper test.
library;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

const appLocale = Locale('vi');

const appSupportedLocales = [appLocale];

/// Chuỗi của app (`gen-l10n`, `lib/l10n/app_vi.arb`) và chuỗi của Material, Cupertino, Widgets từ `material_ui`.
const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
