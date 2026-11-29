import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('vi')];

  /// Snack khi ghi nhật ký lỗi (main.dart).
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được. Thử lại'**
  String get saveFailedSnack;

  /// Snack khi đọc nhật ký lỗi (main.dart).
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được dữ liệu.'**
  String get readFailedSnack;

  /// Nút thử lại trên snack.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get retryAction;

  /// Tab Tôi: tiêu đề nhóm thẻ.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ & Lịch sinh hoạt'**
  String get meGroupProfile;

  /// Tab Tôi: tiêu đề nhóm thẻ.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ & Hiển thị'**
  String get meGroupReminders;

  /// Tab Tôi: tiêu đề nhóm thẻ.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu'**
  String get meGroupBackup;

  /// Tab Tôi: tiêu đề nhóm thẻ.
  ///
  /// In vi, this message translates to:
  /// **'Quyền riêng tư & Nguồn'**
  String get meGroupPrivacy;

  /// Tab Tôi: mục mở màn Hồ sơ.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ'**
  String get meProfile;

  /// Tab Tôi: chưa có hồ sơ cơ thể.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thông tin'**
  String get meProfileEmpty;

  /// Tab Tôi: tóm tắt hồ sơ (nữ).
  ///
  /// In vi, this message translates to:
  /// **'Nữ · {age} tuổi · {heightCm} cm · {weightKg} kg'**
  String meProfileSummaryFemale(int age, int heightCm, int weightKg);

  /// Tab Tôi: tóm tắt hồ sơ (nam).
  ///
  /// In vi, this message translates to:
  /// **'Nam · {age} tuổi · {heightCm} cm · {weightKg} kg'**
  String meProfileSummaryMale(int age, int heightCm, int weightKg);

  /// Tab Tôi: mục mở màn Giờ trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'Giờ trong ngày'**
  String get meDayTimes;

  /// Tab Tôi: giờ bữa sáng (HH:MM).
  ///
  /// In vi, this message translates to:
  /// **'Sáng {time}'**
  String meMealBreakfast(String time);

  /// Tab Tôi: giờ bữa trưa (HH:MM).
  ///
  /// In vi, this message translates to:
  /// **'Trưa {time}'**
  String meMealLunch(String time);

  /// Tab Tôi: giờ bữa tối (HH:MM).
  ///
  /// In vi, this message translates to:
  /// **'Tối {time}'**
  String meMealDinner(String time);

  /// Tab Tôi: đã tắt cả 3 bữa chính.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ bữa phụ'**
  String get meMealSnacksOnly;

  /// Tab Tôi: mục mở màn Nhắc giờ.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ'**
  String get meReminders;

  /// Tab Tôi: nhắc giờ đã bật.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật'**
  String get meRemindersOn;

  /// Tab Tôi: nhắc giờ chưa bật.
  ///
  /// In vi, this message translates to:
  /// **'Chưa bật'**
  String get meRemindersOff;

  /// Tab Tôi: mục và tiêu đề màn Hiển thị.
  ///
  /// In vi, this message translates to:
  /// **'Hiển thị'**
  String get meDisplay;

  /// Tab Tôi: trạng thái ẩn calo.
  ///
  /// In vi, this message translates to:
  /// **'Đang ẩn số calo'**
  String get meCaloriesHidden;

  /// Tab Tôi: trạng thái hiện calo.
  ///
  /// In vi, this message translates to:
  /// **'Đang hiện số calo'**
  String get meCaloriesShown;

  /// Tab Tôi: mục mở màn Sao lưu.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu và khôi phục'**
  String get meBackup;

  /// Tab Tôi: chưa có lần sao lưu tệp nào.
  ///
  /// In vi, this message translates to:
  /// **'Chưa sao lưu qua tệp'**
  String get meBackupNever;

  /// Tab Tôi: thời điểm sao lưu tệp gần nhất.
  ///
  /// In vi, this message translates to:
  /// **'Lần gần nhất: {time}'**
  String meBackupLast(String time);

  /// Tab Tôi: mục mở màn Quyền riêng tư.
  ///
  /// In vi, this message translates to:
  /// **'Quyền riêng tư'**
  String get mePrivacy;

  /// Tab Tôi: mục mở màn Nguồn số liệu.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn số liệu'**
  String get meSources;

  /// Màn Hiển thị: công tắc.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn số calo'**
  String get displayHideCalories;

  /// Màn Hiển thị: giải thích công tắc ẩn calo.
  ///
  /// In vi, this message translates to:
  /// **'App vẫn tính, chỉ không hiện con số.'**
  String get displayHideCaloriesHint;

  /// Màn Hiển thị: công tắc thẻ Bạn có biết.
  ///
  /// In vi, this message translates to:
  /// **'Hiện thẻ \"Bạn có biết\"'**
  String get displayShowTipCard;

  /// Màn Hiển thị: giải thích công tắc thẻ Bạn có biết.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày một câu từ quy tắc lịch dùng sản phẩm trong kho.'**
  String get displayShowTipCardHint;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
