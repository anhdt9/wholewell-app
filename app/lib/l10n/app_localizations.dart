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

  /// Phản hồi sau khi ghi món hoặc lần uống: tên và khẩu phần.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name}, {portion}'**
  String feedbackLogged(String name, String portion);

  /// Phản hồi sau khi ghi lần uống: tên sản phẩm hoặc tên lần ghi một lần.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name}'**
  String feedbackLoggedName(String name);

  /// Phản hồi sau khi ghi lần uống theo lịch; time là giờ lịch HH:mm.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi lần uống {time} theo lịch'**
  String feedbackLoggedScheduled(String time);

  /// Phản hồi sau khi ghi lần uống thêm (uống sớm, ngoài lịch).
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi lần uống thêm'**
  String get feedbackLoggedExtra;

  /// Phản hồi sau khi ghi cả khung giờ (Đã uống cả N, Ghi đã chọn N).
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {count} lần uống'**
  String feedbackLoggedGroup(int count);

  /// Phản hồi sau khi ghi lại cả một bữa đã ăn; meal là tên bữa viết thường (sáng, trưa, tối, phụ) (đặc tả food-repeat-meal).
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {count} món vào bữa {meal}'**
  String feedbackMealRepeated(int count, String meal);

  /// Phản hồi sau khi ghi lần uống mà kho đã hết: câu tóm tắt rồi nhắc kho hết.
  ///
  /// In vi, this message translates to:
  /// **'{summary} · Kho đã hết'**
  String feedbackOutOfStock(String summary);

  /// Phản hồi sau khi ghi lần uống của sản phẩm chưa thêm hộp nào: câu tóm tắt rồi nhắc chưa có hộp.
  ///
  /// In vi, this message translates to:
  /// **'{summary} · Chưa có hộp'**
  String feedbackNoBoxes(String summary);

  /// Phản hồi sau khi sửa món: tên và khẩu phần mới.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {name}, {portion}'**
  String feedbackSaved(String name, String portion);

  /// Phản hồi khi ghi hỏng vì máy hết dung lượng.
  ///
  /// In vi, this message translates to:
  /// **'Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ.'**
  String get feedbackStorageFull;

  /// Hộp thoại khi Quay lại ở form đã sửa: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi?'**
  String get discardChangesTitle;

  /// Hộp thoại khi Quay lại ở form đã sửa: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Những gì vừa nhập sẽ không được lưu.'**
  String get discardChangesBody;

  /// Hộp thoại khi Quay lại ở form đã sửa: nút giữ form.
  ///
  /// In vi, this message translates to:
  /// **'Ở lại'**
  String get discardChangesStay;

  /// Hộp thoại khi Quay lại ở form đã sửa: nút bỏ dữ liệu và đóng.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi'**
  String get discardChangesConfirm;

  /// Thông báo khi xóa mục nhật ký hỏng (mục hiện lại).
  ///
  /// In vi, this message translates to:
  /// **'Chưa xóa được. Thử lại'**
  String get deleteFailedSnack;

  /// Nền khi vuốt một dòng ở Nhật ký để xóa, và thao tác trợ năng Xóa của dòng.
  ///
  /// In vi, this message translates to:
  /// **'Xóa'**
  String get swipeDeleteLabel;

  /// Tên đưa vào thông báo "Đã xóa {name}" khi xóa một hộp trong kho.
  ///
  /// In vi, this message translates to:
  /// **'hộp'**
  String get deletedBoxName;

  /// Tên lần uống nước trong thông báo Đã xóa.
  ///
  /// In vi, this message translates to:
  /// **'{ml} ml nước'**
  String deletedWaterName(String ml);

  /// Thẻ nhắc sao lưu ở Hôm nay khi chưa sao lưu lần nào: một câu, hai nút cùng hàng (rà mật độ 09/12/2026, D5).
  ///
  /// In vi, this message translates to:
  /// **'Chưa sao lưu. Dữ liệu chỉ nằm trên máy này.'**
  String get backupRemindNever;

  /// Thẻ nhắc sao lưu ở Hôm nay khi lần sao lưu gần nhất đã lâu.
  ///
  /// In vi, this message translates to:
  /// **'Đã {days} ngày chưa sao lưu. Phần ghi mới chỉ nằm trên máy này.'**
  String backupRemindDays(int days);

  /// Thẻ nhắc sao lưu: nút ẩn 14 ngày.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get backupRemindLater;

  /// Thẻ nhắc sao lưu: nút mở màn Sao lưu và khôi phục.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu'**
  String get backupRemindAction;

  /// Thẻ ở Hôm nay khi máy chưa cho đặt báo thức chính xác: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ có thể trễ'**
  String get todayLateReminderTitle;

  /// Thẻ Nhắc giờ có thể trễ: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa cho WholeWell nhắc đúng giờ. Khi app đã đóng, thông báo có thể trễ cả giờ.'**
  String get todayLateReminderBody;

  /// Thẻ Nhắc giờ có thể trễ: nút ẩn hẳn thẻ.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get todayLateReminderLater;

  /// Thông báo ngắn sau khi bấm Để sau ở thẻ Nhắc giờ có thể trễ.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn. Cần thì vào Tôi, mục Nhắc giờ.'**
  String get todayLateReminderHidden;

  /// Tab Tôi: chưa sao lưu lần nào (cả tệp và Google Drive).
  ///
  /// In vi, this message translates to:
  /// **'Chưa sao lưu'**
  String get meBackupNone;

  /// Tab Tôi: lần sao lưu gần nhất và nơi lưu (Google Drive hoặc Tệp).
  ///
  /// In vi, this message translates to:
  /// **'Lần gần nhất: {time} · {place}'**
  String meBackupLastAt(String time, String place);

  /// Tab Tôi: nơi lưu bản sao lưu gần nhất.
  ///
  /// In vi, this message translates to:
  /// **'Google Drive'**
  String get meBackupPlaceDrive;

  /// Tab Tôi: nơi lưu bản sao lưu gần nhất.
  ///
  /// In vi, this message translates to:
  /// **'Tệp'**
  String get meBackupPlaceFile;

  /// Snack khi đọc nhật ký lỗi (tab Hôm nay).
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được dữ liệu.'**
  String get readFailedSnack;

  /// Nút thử lại trên snack.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get retryAction;

  /// Ghi món: một nguồn tìm (món đã lưu, món nhà nấu, thư viện) đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được một phần kết quả. Thử lại để tìm đủ.'**
  String get addFoodSearchFailed;

  /// Thêm sản phẩm: tìm trong thư viện nhãn bị lỗi khi đọc.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được thư viện nhãn. Thử lại để tìm.'**
  String get dsldSearchFailed;

  /// Màn không đọc được dữ liệu ở lần đầu (đi kèm nút Thử lại; rà soát sâu 09/12/2026, P1-1).
  ///
  /// In vi, this message translates to:
  /// **'Không tải được dữ liệu.'**
  String get loadFailed;

  /// Tab Tôi: tiêu đề nhóm dòng.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ và lịch sinh hoạt'**
  String get meGroupProfile;

  /// Tab Tôi: tiêu đề nhóm dòng.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ và hiển thị'**
  String get meGroupReminders;

  /// Tab Tôi: tiêu đề nhóm dòng.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu'**
  String get meGroupBackup;

  /// Tab Tôi: tiêu đề nhóm dòng.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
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

  /// Tab Tôi: nhắc giờ đã bật nhưng máy chưa cho app gửi thông báo (đặc tả ui-fixes-batch-3, mục A).
  ///
  /// In vi, this message translates to:
  /// **'Đang bật · chưa có quyền thông báo'**
  String get meRemindersNoPermission;

  /// Tab Tôi: nhắc giờ đã bật nhưng máy chưa cho nhắc đúng giờ, hôm nay có lịch uống.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật · có thể trễ'**
  String get meRemindersMayBeLate;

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

  /// Màn Hiển thị: công tắc hiện số calo ở mọi màn (bật là hiện; trước 09/12/2026 là "Ẩn số calo", bật là ẩn).
  ///
  /// In vi, this message translates to:
  /// **'Hiện số calo'**
  String get displayShowCalories;

  /// Màn Hiển thị: giải thích công tắc Hiện số calo.
  ///
  /// In vi, this message translates to:
  /// **'Tắt thì app vẫn tính, chỉ không hiện con số calo ở mọi màn.'**
  String get displayShowCaloriesHint;

  /// Màn Hiển thị: tiêu đề nhóm công tắc các thẻ gợi ý ở Hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Thẻ ở màn Hôm nay'**
  String get displayTodayCardsHeader;

  /// Màn Hiển thị: công tắc thẻ Bạn có biết.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có biết'**
  String get displayShowTipCard;

  /// Màn Hiển thị: giải thích công tắc thẻ Bạn có biết.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày một câu từ quy tắc lịch dùng sản phẩm trong kho.'**
  String get displayShowTipCardHint;

  /// Tôi → Hiển thị: công tắc hiện thẻ Nước uống ở Hôm nay (đặc tả today-compact, phần 4).
  ///
  /// In vi, this message translates to:
  /// **'Nước uống'**
  String get displayShowWaterCard;

  /// Tôi → Hiển thị: lời giải thích công tắc thẻ Nước uống.
  ///
  /// In vi, this message translates to:
  /// **'Lượng nước đã uống và nút thêm nhanh. Tắt thì vẫn ghi nước bằng nút Ghi.'**
  String get displayShowWaterCardHint;

  /// Tôi → Hiển thị: công tắc hiện thẻ Năng lượng ở Hôm nay (đặc tả today-compact, phần 4).
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng'**
  String get displayShowEnergyCard;

  /// Tôi → Hiển thị: lời giải thích công tắc thẻ Năng lượng.
  ///
  /// In vi, this message translates to:
  /// **'Calo, đạm, béo, carb và chất xơ của ngày. Tắt thì app vẫn tính; cảnh báo vẫn hiện.'**
  String get displayShowEnergyCardHint;

  /// Màn Hiển thị: công tắc thẻ lần uống khi chưa tới giờ.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống sắp tới'**
  String get displayShowUpcomingDose;

  /// Màn Hiển thị: giải thích công tắc thẻ lần uống sắp tới.
  ///
  /// In vi, this message translates to:
  /// **'Hiện thẻ từ 1 giờ trước giờ uống. Tắt thì thẻ chỉ hiện từ đúng giờ.'**
  String get displayShowUpcomingDoseHint;

  /// Nút hủy chung.
  ///
  /// In vi, this message translates to:
  /// **'Hủy'**
  String get cancelAction;

  /// Nút hiện mật khẩu.
  ///
  /// In vi, this message translates to:
  /// **'Hiện'**
  String get showAction;

  /// Nút ẩn mật khẩu.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get hideAction;

  /// Hộp thoại ngắt Drive: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Ngắt kết nối Google Drive?'**
  String get backupDisconnectTitle;

  /// Hộp thoại ngắt Drive: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản Google sẽ được ngắt khỏi WholeWell trên máy này.'**
  String get backupDisconnectBody;

  /// Hộp thoại ngắt Drive: ô chọn.
  ///
  /// In vi, this message translates to:
  /// **'Xóa cả bản sao lưu trên Google Drive'**
  String get backupDisconnectDeleteRemote;

  /// Hộp thoại ngắt Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Ngắt kết nối'**
  String get backupDisconnectAction;

  /// Snack sau khi ngắt Drive.
  ///
  /// In vi, this message translates to:
  /// **'Đã ngắt kết nối Google Drive.'**
  String get backupDisconnected;

  /// Chưa xóa được bản trên Drive (mất mạng).
  ///
  /// In vi, this message translates to:
  /// **'Chưa xóa được bản trên Google Drive. App sẽ thử lại khi có mạng.'**
  String get backupDrivePendingDelete;

  /// Email tài khoản Google.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản: {email}'**
  String backupDriveAccount(String email);

  /// Chưa có bản sao lưu Drive.
  ///
  /// In vi, this message translates to:
  /// **'Chưa sao lưu lên Drive'**
  String get backupDriveNever;

  /// Màn Sao lưu: giới thiệu Drive.
  ///
  /// In vi, this message translates to:
  /// **'Bản sao được mã hóa rồi lưu trong thư mục riêng của ứng dụng trên Google Drive. Thư mục này không hiện trong Drive của bạn.'**
  String get backupDriveIntro;

  /// Màn Sao lưu: tiêu đề phần tệp.
  ///
  /// In vi, this message translates to:
  /// **'Tệp mã hóa trên máy'**
  String get backupFileHeader;

  /// Màn Sao lưu: giới thiệu tệp.
  ///
  /// In vi, this message translates to:
  /// **'Xuất ra tệp .wwbackup để tự giữ hoặc chép sang máy khác.'**
  String get backupFileIntro;

  /// Màn Sao lưu: nút.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tệp sao lưu'**
  String get backupCreateFile;

  /// Màn Sao lưu: nút.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục từ tệp'**
  String get backupRestoreFile;

  /// Màn Sao lưu: tiêu đề phần Drive.
  ///
  /// In vi, this message translates to:
  /// **'Google Drive (tùy chọn)'**
  String get backupDriveHeader;

  /// Màn Sao lưu: nút.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối Drive'**
  String get backupConnectDrive;

  /// Màn Sao lưu: nút.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu lên Drive'**
  String get backupToDrive;

  /// Màn Sao lưu: nút.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục từ Drive'**
  String get backupRestoreDrive;

  /// Phần chọn khóa: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Khóa bản sao lưu chỉ bạn giữ. Quên mã hoặc mật khẩu sẽ không mở lại được tệp. Mã hiện ở đây chỉ dùng cho bản sao lưu lần này. Màn này không chụp được ảnh màn hình để giữ kín mã.'**
  String get backupSecretNotice;

  /// Tạo sao lưu, tự đặt mật khẩu: mật khẩu đủ dài nhưng toàn khoảng trắng.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu cần có chữ hoặc số, không chỉ có dấu cách.'**
  String get backupPasswordBlank;

  /// Phần chọn khóa: lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu tối thiểu 8 ký tự.'**
  String get backupPasswordTooShort;

  /// Phần chọn khóa: lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu nhập lại chưa khớp.'**
  String get backupPasswordMismatch;

  /// Snack sau khi sao chép mã.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao chép mã khôi phục.'**
  String get backupKeyCopied;

  /// Phần chọn khóa: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Cách bảo vệ'**
  String get backupProtectionHeader;

  /// Phần chọn khóa: lựa chọn.
  ///
  /// In vi, this message translates to:
  /// **'Mã khôi phục 24 ký tự'**
  String get backupModeRecoveryKey;

  /// Phần chọn khóa: lựa chọn.
  ///
  /// In vi, this message translates to:
  /// **'Tự đặt mật khẩu'**
  String get backupModePassword;

  /// Phần chọn khóa: nút sao chép mã.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get backupCopy;

  /// Phần chọn khóa: ô xác nhận.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đã lưu mã này ở nơi an toàn.'**
  String get backupKeySavedConfirm;

  /// Tạo bản sao lưu: bấm nút trên thanh khi chưa xác nhận đã lưu mã.
  ///
  /// In vi, this message translates to:
  /// **'Hãy lưu mã rồi đánh dấu ô này.'**
  String get backupKeyConfirmRequired;

  /// Phần chọn khóa: ô nhập.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu (tối thiểu 8 ký tự)'**
  String get backupPasswordLabel;

  /// Phần chọn khóa: ô nhập lại.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lại mật khẩu'**
  String get backupPasswordConfirmLabel;

  /// Tạo tệp sao lưu: nút trên thanh.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tệp'**
  String get backupCreateConfirm;

  /// Màn Tạo tệp sao lưu: đang chạy.
  ///
  /// In vi, this message translates to:
  /// **'Đang mã hóa bản sao lưu...'**
  String get backupEncrypting;

  /// Sao lưu: bản sao lưu vượt giới hạn khôi phục được, không tạo tệp, không tải lên (đặc tả audit-logic-2026-12, mục 4).
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký quá lớn để sao lưu vào một tệp. Dữ liệu trên máy vẫn nguyên.'**
  String get backupTooLarge;

  /// Màn Tạo tệp sao lưu: lỗi khi mã hóa hoặc ghi tệp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tạo được tệp sao lưu. Thử lại, hoặc chọn chỗ lưu khác.'**
  String get backupFileFailed;

  /// Màn Tạo tệp sao lưu: chưa lưu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được tệp sao lưu.'**
  String get backupFileNotSaved;

  /// Snack sau khi lưu tệp.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu bản sao lưu mã hóa.'**
  String get backupFileSaved;

  /// Khôi phục xong.
  ///
  /// In vi, this message translates to:
  /// **'Đã khôi phục dữ liệu.'**
  String get restoreSucceeded;

  /// Khôi phục: sai mã hoặc tệp hỏng.
  ///
  /// In vi, this message translates to:
  /// **'Mã khôi phục hoặc mật khẩu không đúng, hoặc tệp đã bị hỏng.'**
  String get restoreWrongSecret;

  /// Khôi phục: cần cập nhật app.
  ///
  /// In vi, this message translates to:
  /// **'Tệp sao lưu được tạo bởi phiên bản WholeWell mới hơn. Hãy cập nhật app trước khi khôi phục.'**
  String get restoreNeedsUpdate;

  /// Khôi phục: lỗi khác.
  ///
  /// In vi, this message translates to:
  /// **'Chưa khôi phục được dữ liệu. Thử lại.'**
  String get restoreFailed;

  /// Khôi phục hỏng: tiêu đề hộp thoại.
  ///
  /// In vi, this message translates to:
  /// **'Chưa khôi phục được'**
  String get restoreFailedTitle;

  /// Khôi phục: không đọc được tệp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được tệp sao lưu.'**
  String get restoreFileReadFailed;

  /// Hộp thoại thay dữ liệu: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Thay dữ liệu hiện tại?'**
  String get restoreReplaceTitle;

  /// Hộp thoại thay dữ liệu: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu hiện tại trên máy này sẽ được thay bằng bản sao lưu. Tiếp tục?'**
  String get restoreReplaceBody;

  /// Nút khôi phục.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục'**
  String get restoreAction;

  /// Màn khôi phục từ tệp và sheet chọn nguồn: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục từ bản sao lưu'**
  String get restoreTitle;

  /// Màn khôi phục từ tệp: hướng dẫn.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp .wwbackup và nhập mã khôi phục hoặc mật khẩu.'**
  String get restoreFileIntro;

  /// Màn khôi phục từ tệp: tên tệp đã chọn.
  ///
  /// In vi, this message translates to:
  /// **'Tệp: {name}'**
  String restoreFileName(String name);

  /// Khôi phục từ tệp: bấm Khôi phục khi chưa chọn tệp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn tệp sao lưu.'**
  String get restorePickFileRequired;

  /// Màn khôi phục từ tệp: nút.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tệp sao lưu'**
  String get restorePickFile;

  /// Ô nhập mã khôi phục.
  ///
  /// In vi, this message translates to:
  /// **'Mã khôi phục / mật khẩu'**
  String get restoreSecretLabel;

  /// Khôi phục: ô mã còn trống.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã khôi phục hoặc mật khẩu.'**
  String get restoreSecretRequired;

  /// Lưu ý khi đã có dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục sẽ thay dữ liệu hiện tại trên máy này.'**
  String get restoreReplaceNotice;

  /// Màn khôi phục từ tệp: đang chạy.
  ///
  /// In vi, this message translates to:
  /// **'Đang giải mã và kiểm tra...'**
  String get restoreDecrypting;

  /// Sheet chọn nguồn khôi phục.
  ///
  /// In vi, this message translates to:
  /// **'Từ tệp trên máy (.wwbackup)'**
  String get restorePickerFile;

  /// Sheet chọn nguồn khôi phục.
  ///
  /// In vi, this message translates to:
  /// **'Từ Google Drive'**
  String get restorePickerDrive;

  /// Thẻ chờ xóa Drive: hết phiên.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xóa được bản trên Google Drive do hết phiên đăng nhập.'**
  String get pendingDeleteReauth;

  /// Thẻ chờ xóa Drive: hướng dẫn.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể đăng nhập lại để xóa hoặc vào Google Drive → Cài đặt → Quản lý ứng dụng.'**
  String get pendingDeleteHint;

  /// Thẻ chờ xóa Drive: thử lại lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xóa được bản trên Google Drive. Kiểm tra mạng hoặc thử lại.'**
  String get pendingDeleteRetryFailed;

  /// Thẻ chờ xóa Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập để xóa'**
  String get pendingDeleteSignIn;

  /// Thẻ chờ xóa Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Đã tự xóa / Bỏ qua'**
  String get pendingDeleteDismiss;

  /// Màn đồng ý Drive: lỗi lưu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được đồng ý. Thử lại.'**
  String get driveConsentSaveFailed;

  /// Lỗi mạng khi dùng Drive.
  ///
  /// In vi, this message translates to:
  /// **'Chưa kết nối được Google Drive. Kiểm tra mạng và thử lại.'**
  String get driveConnectFailed;

  /// Màn đồng ý Drive: đăng nhập lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Không đăng nhập được Google Drive. Kiểm tra tài khoản Google hoặc thử lại.'**
  String get driveSignInFailed;

  /// Màn đồng ý Drive: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu Google Drive'**
  String get driveConsentTitle;

  /// Màn đồng ý Drive: giới thiệu.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu trên máy được mã hóa bằng mã do chỉ bạn giữ trước khi tải lên thư mục ẩn của app trên Google Drive.'**
  String get driveConsentIntro;

  /// Màn đồng ý Drive: ý 1.
  ///
  /// In vi, this message translates to:
  /// **'• App chỉ truy cập thư mục ẩn riêng, không đọc tệp khác trên Drive của bạn.'**
  String get driveConsentPoint1;

  /// Màn đồng ý Drive: ý 2.
  ///
  /// In vi, this message translates to:
  /// **'• Google và WholeWell không đọc được nội dung nếu không có mã khôi phục hoặc mật khẩu của bạn.'**
  String get driveConsentPoint2;

  /// Màn đồng ý Drive: ý 3.
  ///
  /// In vi, this message translates to:
  /// **'• Bạn có thể tắt và xóa bản sao lưu bất cứ lúc nào trong Sao lưu và khôi phục.'**
  String get driveConsentPoint3;

  /// Màn đồng ý Drive: ô đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Tôi hiểu và đồng ý bật sao lưu qua Google Drive.'**
  String get driveConsentAgree;

  /// Màn đồng ý Drive: đang chạy.
  ///
  /// In vi, this message translates to:
  /// **'Đang kết nối Google...'**
  String get driveConnecting;

  /// Màn đồng ý Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục với Google'**
  String get driveContinue;

  /// Màn sao lưu Drive: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Giữ tối đa 3 bản gần nhất trên Drive. Khóa bản sao lưu chỉ bạn giữ; quên mã sẽ không mở lại được.'**
  String get driveBackupNotice;

  /// Màn sao lưu Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Tải lên'**
  String get driveUpload;

  /// Màn sao lưu Drive: đang chạy.
  ///
  /// In vi, this message translates to:
  /// **'Đang mã hóa và tải lên Drive...'**
  String get driveUploading;

  /// Màn sao lưu Drive: lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được bản sao lưu lên Google Drive. Kiểm tra mạng và thử lại.'**
  String get driveUploadFailed;

  /// Snack sau khi sao lưu Drive.
  ///
  /// In vi, this message translates to:
  /// **'Đã sao lưu lên Google Drive.'**
  String get driveUploaded;

  /// Màn khôi phục Drive: chưa đăng nhập.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập tài khoản Google đã dùng để sao lưu dữ liệu.'**
  String get driveRestoreSignInHint;

  /// Màn khôi phục Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập Google'**
  String get driveSignIn;

  /// Khôi phục từ Drive: bấm Khôi phục khi chưa đăng nhập.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập Google để chọn bản sao lưu.'**
  String get driveSignInRequired;

  /// Màn khôi phục Drive: nút.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tài khoản'**
  String get driveSwitchAccount;

  /// Màn khôi phục Drive: danh sách trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có bản sao lưu nào trên tài khoản Google này.'**
  String get driveNoBackups;

  /// Màn khôi phục Drive: tiêu đề danh sách.
  ///
  /// In vi, this message translates to:
  /// **'Chọn bản sao lưu'**
  String get driveChooseBackup;

  /// Màn khôi phục Drive: một bản sao lưu.
  ///
  /// In vi, this message translates to:
  /// **'{time} ({sizeKb} KB)'**
  String driveBackupItem(String time, int sizeKb);

  /// Màn khôi phục Drive: đang chạy.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải và giải mã...'**
  String get driveDownloading;

  /// Nút quay lại chung.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại'**
  String get backAction;

  /// Lựa chọn Có.
  ///
  /// In vi, this message translates to:
  /// **'Có'**
  String get yesAction;

  /// Lựa chọn Không.
  ///
  /// In vi, this message translates to:
  /// **'Không'**
  String get noAction;

  /// Số bước onboarding.
  ///
  /// In vi, this message translates to:
  /// **'{step}/{total}'**
  String onbStep(int step, int total);

  /// Ô tuổi: lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tuổi từ 1 đến 120.'**
  String get onbAgeInvalid;

  /// Hộp thoại khi không đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'App cần đồng ý này để tính toán. Bạn có thể quay lại bất cứ lúc nào.'**
  String get onbDeclineBody;

  /// Hộp thoại không đồng ý: nút.
  ///
  /// In vi, this message translates to:
  /// **'Về đầu'**
  String get onbGoWelcome;

  /// Hộp thoại không đồng ý (nâng cấp): nút.
  ///
  /// In vi, this message translates to:
  /// **'Xóa dữ liệu'**
  String get onbWithdrawAndWipe;

  /// Nâng cấp: tiêu đề bước điều kiện.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận điều kiện'**
  String get onbEligibilityTitle;

  /// Nâng cấp: tiêu đề bước đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận đồng ý'**
  String get onbConsentTitle;

  /// Hồ sơ cơ thể: nút.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get onbDone;

  /// Hồ sơ cơ thể: ghi chú.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định hiện số calo; bạn có thể tắt trong Tôi → Hiển thị.'**
  String get onbCaloriesHint;

  /// Tên app trên Chào mừng.
  ///
  /// In vi, this message translates to:
  /// **'WholeWell'**
  String get onbAppName;

  /// Chào mừng: giới thiệu.
  ///
  /// In vi, this message translates to:
  /// **'So lượng vi chất bạn nạp từ bữa ăn và thực phẩm bổ sung với mức khuyến nghị.'**
  String get onbTagline;

  /// Chào mừng: cam kết.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ để tham khảo, không thay lời khuyên của bác sĩ'**
  String get onbCommitReference;

  /// Chào mừng: cam kết.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu chỉ nằm trên máy này, không gửi đi đâu'**
  String get onbCommitOnDevice;

  /// Chào mừng: cam kết.
  ///
  /// In vi, this message translates to:
  /// **'Không cần mạng'**
  String get onbCommitOffline;

  /// Chào mừng: nút.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu'**
  String get onbStart;

  /// Điều kiện: nút.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get onbContinue;

  /// Điều kiện: giới thiệu.
  ///
  /// In vi, this message translates to:
  /// **'Vài câu để chọn mức tham chiếu phù hợp.'**
  String get onbEligibilityIntro;

  /// Điều kiện: ô tuổi.
  ///
  /// In vi, this message translates to:
  /// **'Tuổi'**
  String get onbAge;

  /// Điều kiện: câu hỏi.
  ///
  /// In vi, this message translates to:
  /// **'Đang mang thai hoặc cho con bú?'**
  String get onbPregnantQuestion;

  /// Điều kiện: câu hỏi.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng thuốc theo chỉ định của bác sĩ, hoặc có bệnh mạn tính (vd. thận, gan, tim, tiểu đường)?'**
  String get onbCautionQuestion;

  /// Điều kiện: dòng phụ dưới câu hỏi thuốc hoặc bệnh mạn tính khi chọn Có (rà soát UX 09/12/2026, U8).
  ///
  /// In vi, this message translates to:
  /// **'Bạn vẫn dùng được ứng dụng. App chỉ thêm dòng nhắc chung và không đổi các con số.'**
  String get onbCautionYesNote;

  /// Chưa dùng được (nâng cấp): nút.
  ///
  /// In vi, this message translates to:
  /// **'Xóa toàn bộ dữ liệu'**
  String get onbWipeAll;

  /// Chưa dùng được: nội dung (khi đã chọn Nữ).
  ///
  /// In vi, this message translates to:
  /// **'WholeWell hiện dành cho người từ 18 tuổi, không mang thai, không cho con bú. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung.'**
  String get onbNotEligible;

  /// Chưa dùng được: nội dung khi đã chọn Nam (chỉ do tuổi).
  ///
  /// In vi, this message translates to:
  /// **'WholeWell hiện dành cho người từ 18 tuổi. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung.'**
  String get onbNotEligibleMale;

  /// Chưa dùng được (nâng cấp): ghi chú.
  ///
  /// In vi, this message translates to:
  /// **'Trên máy vẫn còn dữ liệu cũ.'**
  String get onbOldDataRemains;

  /// Đồng ý: tiêu đề sheet đọc đầy đủ.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin xử lý dữ liệu sức khỏe'**
  String get onbConsentDetailsTitle;

  /// Đồng ý: nội dung sheet đọc đầy đủ.
  ///
  /// In vi, this message translates to:
  /// **'• Dữ liệu bạn nhập (tuổi, giới tính sinh học, chiều cao, cân nặng, mức vận động, bữa ăn, nước uống, buổi tập, thực phẩm bổ sung) chỉ dùng để so sánh với mức tham chiếu trên máy.\n• Toàn bộ được lưu trong CSDL mã hóa trên máy này; không gửi tới máy chủ hay bên thứ ba.\n• Bạn có thể sửa hồ sơ ở Tôi → Hồ sơ hoặc rút đồng ý và xóa toàn bộ dữ liệu bất cứ lúc nào ở Tôi → Quyền riêng tư.'**
  String get onbConsentDetailsBody;

  /// Đồng ý: nút.
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý và tiếp tục'**
  String get onbAcceptContinue;

  /// Đồng ý: nút.
  ///
  /// In vi, this message translates to:
  /// **'Không đồng ý'**
  String get onbDecline;

  /// Đồng ý: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu sức khỏe của bạn'**
  String get onbConsentHeader;

  /// Đồng ý: giới thiệu.
  ///
  /// In vi, this message translates to:
  /// **'App lưu tuổi, chiều cao, cân nặng, món ăn, bổ sung bạn ghi để so với mức tham chiếu.'**
  String get onbConsentIntro;

  /// Đồng ý: ý.
  ///
  /// In vi, this message translates to:
  /// **'• Lưu mã hóa trên máy này'**
  String get onbConsentPointEncrypted;

  /// Đồng ý: ý.
  ///
  /// In vi, this message translates to:
  /// **'• Không gửi cho ai, kể cả nhóm phát triển'**
  String get onbConsentPointNoShare;

  /// Đồng ý: ý.
  ///
  /// In vi, this message translates to:
  /// **'• Xem, sửa ở Tôi → Hồ sơ; xóa ở Tôi → Quyền riêng tư'**
  String get onbConsentPointControl;

  /// Đồng ý: ô đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đồng ý cho app xử lý dữ liệu sức khỏe của tôi cho mục đích trên.'**
  String get onbConsentAgree;

  /// Đồng ý: nút.
  ///
  /// In vi, this message translates to:
  /// **'Đọc đầy đủ'**
  String get onbReadFull;

  /// Đồng ý: nút.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách quyền riêng tư'**
  String get onbPrivacyPolicy;

  /// Tiêu đề thanh của màn đọc chính sách (tên đầy đủ không vừa 360 dp).
  ///
  /// In vi, this message translates to:
  /// **'Chính sách riêng tư'**
  String get policyAppBarTitle;

  /// Nút xóa chung.
  ///
  /// In vi, this message translates to:
  /// **'Xóa'**
  String get deleteAction;

  /// Tên bữa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa sáng'**
  String get mealBreakfast;

  /// Tên bữa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa trưa'**
  String get mealLunch;

  /// Tên bữa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa tối'**
  String get mealDinner;

  /// Tên bữa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa phụ'**
  String get mealSnack;

  /// Nhật ký: lượng và bữa của món.
  ///
  /// In vi, this message translates to:
  /// **'{portion} · bữa {meal}'**
  String diaryFoodSubtitle(String portion, String meal);

  /// Nhật ký: bộ lọc.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get diaryFilterAll;

  /// Nhật ký: bộ lọc và tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Món ăn'**
  String get diaryFood;

  /// Nhật ký: bộ lọc, tiêu đề, tên lần uống chưa đặt tên.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung'**
  String get diarySupplement;

  /// Nhật ký: bộ lọc và tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Nước'**
  String get diaryWater;

  /// Nhật ký: bộ lọc và tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập'**
  String get diaryWorkout;

  /// Nhật ký: chưa có món.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có món nào.'**
  String get diaryNoFood;

  /// Nhật ký: chưa có mục.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có.'**
  String get diaryNone;

  /// Nhật ký: số chất của lần uống bổ sung, đứng sau lượng uống.
  ///
  /// In vi, this message translates to:
  /// **'{count} chất'**
  String diaryDoseSubtitle(int count);

  /// Nhật ký: tổng nước trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'Nước  {ml} ml ({count} lần)'**
  String diaryWaterHeader(String ml, int count);

  /// Nhật ký: lọc Nước, chưa ghi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi nước trong ngày này.'**
  String get diaryNoWaterDay;

  /// Nhật ký: chưa ghi nước.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi nước.'**
  String get diaryNoWater;

  /// Nhật ký: một lần uống nước.
  ///
  /// In vi, this message translates to:
  /// **'{ml} ml'**
  String diaryWaterMl(String ml);

  /// Nhật ký: một lần uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Nước uống'**
  String get diaryWaterSubtitle;

  /// Nhật ký: thời gian buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút'**
  String diaryWorkoutMinutes(String minutes);

  /// Nhật ký: hướng dẫn.
  ///
  /// In vi, this message translates to:
  /// **'Chạm vào mục để sửa; vuốt sang trái để xóa.'**
  String get diaryHint;

  /// Ghi món: tiêu đề (hôm nay).
  ///
  /// In vi, this message translates to:
  /// **'Ghi món'**
  String get addFoodTitle;

  /// Ghi món: tiêu đề (ngày khác).
  ///
  /// In vi, this message translates to:
  /// **'Ghi món · {day}/{month}'**
  String addFoodTitleDay(int day, int month);

  /// Ghi món: không đọc được món thư viện.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được món này. Thử lại'**
  String get addFoodReadFailed;

  /// Ghi món: thông báo sau khi bỏ lưu một món, kèm Hoàn tác (đặc tả bot-thao-tac-thua, mục D).
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ lưu “{name}”.'**
  String addFoodUnsavedSnack(String name);

  /// Ghi món: thư viện hỏng.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng.'**
  String get addFoodLibraryBroken;

  /// Ghi món: nút nhập theo nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Nhập theo nhãn'**
  String get addFoodByLabel;

  /// Ghi món: ô tìm.
  ///
  /// In vi, this message translates to:
  /// **'Tìm món'**
  String get addFoodSearchHint;

  /// Màn tìm: nút xóa chữ đã gõ.
  ///
  /// In vi, this message translates to:
  /// **'Xóa tìm kiếm'**
  String get searchClearTooltip;

  /// Ghi món: chưa có món gần đây.
  ///
  /// In vi, this message translates to:
  /// **'Gõ tên món để tìm trong thư viện hoặc tự nhập từ nhãn.'**
  String get addFoodEmptyHint;

  /// Ghi món: nút micro cạnh ô tìm (voice-input).
  ///
  /// In vi, this message translates to:
  /// **'Nói tên món'**
  String get voiceSearchTooltip;

  /// Bảng nghe tên món: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Đang nghe'**
  String get voiceListeningTitle;

  /// Bảng nghe tên món: khi chưa nghe ra chữ.
  ///
  /// In vi, this message translates to:
  /// **'Nói tên món, ví dụ “phở bò”.'**
  String get voiceListeningHint;

  /// Bảng nghe tên món: thôi nghe, dùng chữ đã nghe.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get voiceDone;

  /// Ghi món: không nhận ra chữ nào.
  ///
  /// In vi, this message translates to:
  /// **'Không nghe rõ. Thử lại hoặc gõ tên món.'**
  String get voiceNoMatch;

  /// Ghi món: bộ nhận dạng giọng nói báo lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nghe được. Thử lại hoặc gõ tên món.'**
  String get voiceFailed;

  /// Ghi món: người dùng từ chối quyền micro.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có quyền micro. Bạn vẫn gõ tên món được.'**
  String get voicePermissionDenied;

  /// Ghi món: tiêu đề nhóm.
  ///
  /// In vi, this message translates to:
  /// **'Gần đây'**
  String get addFoodRecent;

  /// Ghi món: tiêu đề nhóm.
  ///
  /// In vi, this message translates to:
  /// **'Món bạn đã lưu'**
  String get addFoodSavedFoods;

  /// Ghi món: không tìm thấy.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy “{query}”. Thử tên khác hoặc nhập theo nhãn.'**
  String addFoodNotFound(String query);

  /// Ghi món: gợi ý nhập theo nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy món?'**
  String get addFoodNoMatch;

  /// Ghi món: nút trên thanh trên khi đã ghi ít nhất một món, về màn trước như nút quay lại (đặc tả food-multi-log).
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get addFoodDone;

  /// Ghi món: tiêu đề mục các món đã ghi trong lần mở màn này (đặc tả food-multi-log).
  ///
  /// In vi, this message translates to:
  /// **'Vừa ghi ({count})'**
  String addFoodSessionHeader(int count);

  /// Ghi món: dòng ghi lại cả bữa cùng loại của hôm qua (theo ngày thật); count là số món, meal là tên bữa viết thường (đặc tả food-repeat-meal, thiết kế ux-ra-soat-21-12).
  ///
  /// In vi, this message translates to:
  /// **'Ghi lại {count} món bữa {meal} hôm qua'**
  String addFoodRepeatYesterday(int count, String meal);

  /// Ghi món: dòng ghi lại cả bữa cùng loại của một ngày trước (không phải hôm qua); count là số món (đặc tả food-repeat-meal, thiết kế ux-ra-soat-21-12).
  ///
  /// In vi, this message translates to:
  /// **'Ghi lại {count} món bữa {meal} {day}/{month}'**
  String addFoodRepeatDay(int count, String meal, int day, int month);

  /// Ghi món: nhãn trợ năng của dòng ghi lại bữa: tiêu đề dòng (đã có số món), tên các món.
  ///
  /// In vi, this message translates to:
  /// **'{title}: {names}'**
  String addFoodRepeatSemantics(String title, String names);

  /// Nhãn món tự nhập.
  ///
  /// In vi, this message translates to:
  /// **'tự nhập'**
  String get addFoodSelfEntered;

  /// Ghi món: nút menu của món đã lưu.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chọn'**
  String get addFoodOptions;

  /// Ghi món: menu món đã lưu.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lưu món này'**
  String get addFoodUnsave;

  /// Ghi món: món gần đây.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {portion}'**
  String addFoodRecentTitle(String name, String portion);

  /// Ghi món: món đã lưu.
  ///
  /// In vi, this message translates to:
  /// **'{name} ({qty} {unit})'**
  String addFoodCustomTitle(String name, String qty, String unit);

  /// Ghi món: khẩu phần mặc định của món thư viện.
  ///
  /// In vi, this message translates to:
  /// **'{label} ({grams} g)'**
  String addFoodPortion(String label, String grams);

  /// Ghi món: món thư viện chưa có khẩu phần mặc định.
  ///
  /// In vi, this message translates to:
  /// **'100 g'**
  String get addFoodPer100g;

  /// Ghi món: tên tiếng Anh và khẩu phần.
  ///
  /// In vi, this message translates to:
  /// **'{nameEn} · {portion}'**
  String addFoodLibrarySubtitle(String nameEn, String portion);

  /// Nút lưu chung.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get saveAction;

  /// Khẩu phần: món đã lưu hỏng.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được số liệu của món đã lưu này. Hãy nhập lại món theo nhãn.'**
  String get portionReadFailed;

  /// Khẩu phần, Sửa món: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Khẩu phần'**
  String get portionHeader;

  /// Khẩu phần: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Số lượng'**
  String get portionQuantity;

  /// Khẩu phần: chọn theo gram.
  ///
  /// In vi, this message translates to:
  /// **'Gram'**
  String get portionGram;

  /// Chọn khẩu phần của món Việt dựng theo công thức: cỡ bát, tô do app đặt, không có nguồn chính thức (chủ dự án duyệt 17/12/2026, docs/cho-quyet-2026-12-17.md mục 5).
  ///
  /// In vi, this message translates to:
  /// **'= {grams} g (khối lượng ước tính)'**
  String portionGramsEstimate(String grams);

  /// Khẩu phần: quy ra gram.
  ///
  /// In vi, this message translates to:
  /// **'= {grams} g'**
  String portionGrams(String grams);

  /// Khẩu phần: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ đường bổ sung (nguồn dữ liệu không tách riêng).'**
  String get portionSugarUnknown;

  /// Khẩu phần: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Folate tổng, chưa tách riêng phần tăng cường.'**
  String get portionFolateNote;

  /// Khẩu phần: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Niacin tăng cường chưa tách riêng khỏi thực phẩm.'**
  String get portionNiacinNote;

  /// Đứng trước số kcal ước tính.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng '**
  String get kcalApproxPrefix;

  /// Đứng trước số kcal khi mới chỉ biết một phần: món nhà nấu có nguyên liệu thiếu số năng lượng.
  ///
  /// In vi, this message translates to:
  /// **'Ít nhất '**
  String get kcalAtLeastPrefix;

  /// Như valueAtLeast, xuống hàng trước số: đứng cuối dòng Gần đây, Ghi lại bữa trên màn hẹp.
  ///
  /// In vi, this message translates to:
  /// **'ít nhất\n{value}'**
  String valueAtLeastStacked(String value);

  /// Số mới chỉ là phần đã biết (món nhà nấu có nguyên liệu thiếu số); {value} kèm đơn vị, vd. 129 kcal.
  ///
  /// In vi, this message translates to:
  /// **'ít nhất {value}'**
  String valueAtLeast(String value);

  /// Đứng sau số kcal.
  ///
  /// In vi, this message translates to:
  /// **' kcal'**
  String get kcalSuffix;

  /// Khẩu phần: số gam của đạm, béo hoặc carb.
  ///
  /// In vi, this message translates to:
  /// **'{grams} g'**
  String previewGrams(String grams);

  /// Khẩu phần, Món nhà nấu: món chưa có số này (nhãn bỏ trống hoặc nguồn không ghi).
  ///
  /// In vi, this message translates to:
  /// **'chưa rõ'**
  String get valueUnknown;

  /// Khẩu phần, Sửa món: món chưa có số năng lượng nào.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng: chưa rõ'**
  String get previewEnergyUnknown;

  /// Khẩu phần: đạm, béo, carb.
  ///
  /// In vi, this message translates to:
  /// **'Đạm {protein} · Béo {fat} · Carb {carb}'**
  String previewMacros(String protein, String fat, String carb);

  /// Xem trước khẩu phần: lượng chất xơ (đặc tả fiber).
  ///
  /// In vi, this message translates to:
  /// **'Chất xơ: {grams} g'**
  String previewFiber(String grams);

  /// Khẩu phần: đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung: {grams} g'**
  String previewAddedSugar(String grams);

  /// Khẩu phần: đường tổng.
  ///
  /// In vi, this message translates to:
  /// **'Đường tổng: {grams} g'**
  String previewTotalSugar(String grams);

  /// Ghi hoặc sửa nhật ký: giờ chọn nằm sau lúc hiện tại.
  ///
  /// In vi, this message translates to:
  /// **'Giờ này chưa tới.'**
  String get entryTimeNotYet;

  /// Sửa món: đã xóa.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa {name}'**
  String editDeleted(String name);

  /// Sửa món: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Món không còn trong thư viện hiện tại; chỉnh số lượng sẽ nhân theo tỷ lệ cũ.'**
  String get editMissingFromLibrary;

  /// Tiêu đề màn sửa món đã ghi.
  ///
  /// In vi, this message translates to:
  /// **'Sửa món'**
  String get editFoodTitle;

  /// Sửa món: tiêu đề chọn bữa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa'**
  String get editMeal;

  /// Sửa món: dòng ngày.
  ///
  /// In vi, this message translates to:
  /// **'Ngày'**
  String get editDate;

  /// Sửa món: dòng giờ.
  ///
  /// In vi, this message translates to:
  /// **'Giờ'**
  String get editTime;

  /// Sửa món: nút xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa khỏi nhật ký'**
  String get editDeleteFromDiary;

  /// Nhập theo nhãn: tiêu đề (hôm nay).
  ///
  /// In vi, this message translates to:
  /// **'Nhập theo nhãn'**
  String get labelTitle;

  /// Nhập theo nhãn: lỗi ô số.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số ≥ 0'**
  String get labelInvalidNonNeg;

  /// Nhập theo nhãn: lỗi ô số.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số > 0'**
  String get labelInvalidPos;

  /// Nhập theo nhãn: ô tìm chất.
  ///
  /// In vi, this message translates to:
  /// **'Tìm vitamin, khoáng chất...'**
  String get labelSearchNutrient;

  /// Nhập theo nhãn: tìm chất không có kết quả.
  ///
  /// In vi, this message translates to:
  /// **'Không có chất khớp.'**
  String get labelNoNutrientMatch;

  /// Nhập theo nhãn: khoáng chất.
  ///
  /// In vi, this message translates to:
  /// **'Nhập theo lượng nguyên tố ghi trên nhãn'**
  String get labelMineralHint;

  /// Nhập theo nhãn: hộp thoại cảnh báo đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại đơn vị'**
  String get labelCheckUnits;

  /// Nhập theo nhãn: một dòng cảnh báo.
  ///
  /// In vi, this message translates to:
  /// **'{name}: {amount} {unit}'**
  String labelWarningLine(String name, String amount, String unit);

  /// Nhập theo nhãn: hộp thoại cảnh báo đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'Số liệu cao bất thường, kiểm tra lại mg và µg.'**
  String get labelWarningBody;

  /// Nhập theo nhãn: tiêu đề hộp nhắc khi các số trên nhãn mâu thuẫn (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 5).
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại nhãn'**
  String get labelCheckLabel;

  /// Nhập theo nhãn: một dòng của hộp nhắc số mâu thuẫn.
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung {added} g lớn hơn đường tổng {total} g.'**
  String labelConflictAddedOverTotal(String added, String total);

  /// Nhập theo nhãn: một dòng của hộp nhắc số mâu thuẫn.
  ///
  /// In vi, this message translates to:
  /// **'Đường tổng {sugar} g lớn hơn carb {carb} g.'**
  String labelConflictTotalOverCarb(String sugar, String carb);

  /// Nhập theo nhãn: một dòng của hộp nhắc số mâu thuẫn, khi trống đường tổng.
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung {sugar} g lớn hơn carb {carb} g.'**
  String labelConflictAddedOverCarb(String sugar, String carb);

  /// Nhập theo nhãn: một dòng của hộp nhắc số mâu thuẫn.
  ///
  /// In vi, this message translates to:
  /// **'Axit folic {folic} µg nhiều hơn tổng folate {folate} µg DFE.'**
  String labelConflictFolicOverFolate(String folic, String folate);

  /// Nhập theo nhãn: lỗi dưới ô đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Lớn hơn đường tổng. Kiểm tra lại nhãn.'**
  String get labelOverTotalSugar;

  /// Nhập theo nhãn: lỗi dưới ô đường tổng hay đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Lớn hơn carb. Kiểm tra lại nhãn.'**
  String get labelOverCarb;

  /// Nhập theo nhãn: lỗi dưới ô phần axit folic.
  ///
  /// In vi, this message translates to:
  /// **'Nhiều hơn tổng folate. Kiểm tra lại nhãn.'**
  String get labelOverFolate;

  /// Nhập theo nhãn: dưới lượng niacin, vitamin E (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 3).
  ///
  /// In vi, this message translates to:
  /// **'Tính cả lượng này vào giới hạn an toàn, vì nhãn không tách phần thêm vào.'**
  String get labelFortifiedAllCounted;

  /// Nhập theo nhãn: nút.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại'**
  String get labelRecheck;

  /// Nhập theo nhãn: nút.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn lưu'**
  String get labelSaveAnyway;

  /// Nhập theo nhãn: ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên món'**
  String get labelName;

  /// Nhập theo nhãn: lỗi ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên món'**
  String get labelNameRequired;

  /// Nhập theo nhãn: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Số trên nhãn tính cho'**
  String get labelBasis;

  /// Nhập theo nhãn: ô lượng mà số trên nhãn tính cho.
  ///
  /// In vi, this message translates to:
  /// **'Lượng'**
  String get labelBasisAmount;

  /// Nhập theo nhãn: ô lượng đã dùng.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã dùng'**
  String get labelUsed;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng'**
  String get labelEnergy;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Đạm'**
  String get labelProtein;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Béo'**
  String get labelFat;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Carb'**
  String get labelCarb;

  /// Nhập nhãn thực phẩm: ô chất xơ (đặc tả fiber).
  ///
  /// In vi, this message translates to:
  /// **'Chất xơ'**
  String get labelFiber;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Đường tổng'**
  String get labelTotalSugar;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung'**
  String get labelAddedSugar;

  /// Nhập theo nhãn: hướng dẫn đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ nhập nếu nhãn ghi riêng; bỏ trống nếu chỉ ghi đường tổng (nhập 0 nếu là 0 g).'**
  String get labelAddedSugarHelp;

  /// Nhập theo nhãn: ô số.
  ///
  /// In vi, this message translates to:
  /// **'Natri'**
  String get labelSodium;

  /// Nhập theo nhãn: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Vi chất khác trên nhãn'**
  String get labelOtherMicros;

  /// Nhập theo nhãn: nút.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vi chất'**
  String get labelAddMicro;

  /// Nhập theo nhãn: ô chọn.
  ///
  /// In vi, this message translates to:
  /// **'Lưu để dùng lại'**
  String get labelSaveForReuse;

  /// Nhập theo nhãn: tên khoáng chất.
  ///
  /// In vi, this message translates to:
  /// **'{name} (nguyên tố)'**
  String labelMineralName(String name);

  /// Nhập theo nhãn: nút xóa dòng.
  ///
  /// In vi, this message translates to:
  /// **'Xóa dòng chất'**
  String get labelRemoveRow;

  /// Nhập theo nhãn: cách ghi folate.
  ///
  /// In vi, this message translates to:
  /// **'Cách ghi trên nhãn'**
  String get labelFolateMode;

  /// Nhập theo nhãn: cách ghi folate.
  ///
  /// In vi, this message translates to:
  /// **'Axit folic'**
  String get labelFolicAcid;

  /// Nhập theo nhãn: cách ghi folate.
  ///
  /// In vi, this message translates to:
  /// **'Folate tổng (có tách axit folic)'**
  String get labelFolateWithFolic;

  /// Nhập theo nhãn: cách ghi folate.
  ///
  /// In vi, this message translates to:
  /// **'Folate'**
  String get labelFolate;

  /// Nhập theo nhãn: ô lượng.
  ///
  /// In vi, this message translates to:
  /// **'Lượng trên nhãn'**
  String get labelAmount;

  /// Nhập theo nhãn: lỗi lượng.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại mg và µg'**
  String get labelCheckMgUg;

  /// Nhập theo nhãn: ô axit folic.
  ///
  /// In vi, this message translates to:
  /// **'Trong đó axit folic (µg)'**
  String get labelFolicPart;

  /// Nhập theo nhãn: đơn vị folate.
  ///
  /// In vi, this message translates to:
  /// **'µg (đã quy đổi trên nhãn)'**
  String get labelUgConverted;

  /// Nhập theo nhãn: đơn vị folate.
  ///
  /// In vi, this message translates to:
  /// **'µg (lượng thực tế)'**
  String get labelUgActual;

  /// Nhập theo nhãn: ô dạng.
  ///
  /// In vi, this message translates to:
  /// **'Dạng'**
  String get labelForm;

  /// Nhập theo nhãn: dạng.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn không ghi rõ'**
  String get labelFormUnknown;

  /// Nhập theo nhãn: dạng vitamin A.
  ///
  /// In vi, this message translates to:
  /// **'Retinol / từ động vật'**
  String get labelRetinol;

  /// Nhập theo nhãn: dạng vitamin A.
  ///
  /// In vi, this message translates to:
  /// **'Beta-caroten / từ thực vật'**
  String get labelBetaCarotene;

  /// Nhập theo nhãn: dạng vitamin E.
  ///
  /// In vi, this message translates to:
  /// **'Tự nhiên (d-alpha)'**
  String get labelNatural;

  /// Nhập theo nhãn: dạng vitamin E.
  ///
  /// In vi, this message translates to:
  /// **'Tổng hợp (dl-alpha)'**
  String get labelSynthetic;

  /// Nhập theo nhãn: dạng vitamin E.
  ///
  /// In vi, this message translates to:
  /// **'Tổng hợp (dl-alpha, theo hoạt lực)'**
  String get labelSyntheticPotency;

  /// Nhập theo nhãn: dạng vitamin E.
  ///
  /// In vi, this message translates to:
  /// **'Tổng hợp (dl-alpha, theo khối lượng)'**
  String get labelSyntheticMass;

  /// Nhập theo nhãn: nguồn folate.
  ///
  /// In vi, this message translates to:
  /// **'Không rõ nguồn'**
  String get labelSourceUnknown;

  /// Nhập theo nhãn: nguồn folate.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn ghi là axit folic'**
  String get labelSaysFolicAcid;

  /// Bảng cảnh báo lịch: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Lịch này vượt giới hạn an toàn'**
  String get scheduleUlTitle;

  /// Đặt lịch: tiêu đề khi thêm.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lịch'**
  String get scheduleAddTitle;

  /// Đặt lịch: tiêu đề khi sửa.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lịch'**
  String get scheduleEditTitle;

  /// Bảng cảnh báo lịch: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tính thức ăn; thức ăn sẽ cộng thêm khi bạn ghi nhật ký.'**
  String get scheduleUlFoodNote;

  /// Bảng cảnh báo lịch: lưu ý.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi bác sĩ hoặc dược sĩ nếu cần.'**
  String get scheduleAskDoctor;

  /// Bảng cảnh báo lịch: nút.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lịch'**
  String get scheduleEdit;

  /// Đặt lịch: hỏi kết thúc lịch.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc lịch uống lúc {time}?'**
  String scheduleEndTitle(String time);

  /// Đặt lịch: hỏi kết thúc lịch.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử đã uống trước đó vẫn được giữ.'**
  String get scheduleEndBody;

  /// Đặt lịch: nút xác nhận kết thúc.
  ///
  /// In vi, this message translates to:
  /// **'Xóa lịch'**
  String get scheduleEndAction;

  /// Đặt lịch: dòng giờ.
  ///
  /// In vi, this message translates to:
  /// **'Giờ uống'**
  String get scheduleTime;

  /// Đặt lịch: gợi ý theo quy tắc lịch.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý: {message}'**
  String scheduleSuggestion(String message);

  /// Đặt lịch: nút xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa lịch này'**
  String get scheduleDelete;

  /// Sửa lịch đã đánh dấu hôm nay: báo sau khi lưu.
  ///
  /// In vi, this message translates to:
  /// **'Lịch mới áp dụng từ ngày mai.'**
  String get scheduleSavedFromTomorrow;

  /// Xóa lịch đã đánh dấu hôm nay: báo sau khi xóa.
  ///
  /// In vi, this message translates to:
  /// **'Lịch kết thúc từ ngày mai.'**
  String get scheduleEndsFromTomorrow;

  /// Lần uống hôm nay: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống hôm nay'**
  String get todayDosesTitle;

  /// Lần uống hôm nay: chưa có lịch.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch uống. Mở một sản phẩm để đặt lịch.'**
  String get todayDosesEmpty;

  /// Lần uống: tên khi sản phẩm không còn trong danh sách.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm #{id}'**
  String doseProductFallback(String id);

  /// Lần uống: lượng khi sản phẩm không còn.
  ///
  /// In vi, this message translates to:
  /// **'{servings} khẩu phần'**
  String doseServings(String servings);

  /// Lần uống: đã uống (nhãn và nút).
  ///
  /// In vi, this message translates to:
  /// **'Đã uống'**
  String get doseTaken;

  /// Lần uống: đã uống lúc.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống {time}'**
  String doseTakenAt(String time);

  /// Lần uống: đã bỏ qua.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua'**
  String get doseSkipped;

  /// Lần uống: nút hủy bỏ qua.
  ///
  /// In vi, this message translates to:
  /// **'Hủy bỏ qua'**
  String get doseUnskip;

  /// Lần uống: quá giờ chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh dấu'**
  String get doseNotMarked;

  /// Nhãn trình đọc màn hình của nút trên dòng lần uống, giờ uống nước: chữ nút, tên dòng, giờ (đặc tả ui-fixes-batch-3, mục C).
  ///
  /// In vi, this message translates to:
  /// **'{action}, {row}, {time}'**
  String rowActionSemantics(String action, String row, String time);

  /// Như rowActionSemantics, cho lần uống không có giờ cố định.
  ///
  /// In vi, this message translates to:
  /// **'{action}, {row}'**
  String rowActionSemanticsNoTime(String action, String row);

  /// Lần uống: nút bỏ qua.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get doseSkip;

  /// Lần uống: nút khi còn sớm.
  ///
  /// In vi, this message translates to:
  /// **'Uống sớm?'**
  String get doseEarly;

  /// Tiêu đề bảng đáy hỏi uống sớm là lần theo lịch hay lần uống thêm.
  ///
  /// In vi, this message translates to:
  /// **'Uống sớm'**
  String get doseEarlyTitle;

  /// Lần uống sớm: hỏi.
  ///
  /// In vi, this message translates to:
  /// **'Ghi cho lần {time} theo lịch hay lần uống thêm?'**
  String doseEarlyQuestion(String time);

  /// Lần uống sớm: nút lần uống thêm.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống thêm'**
  String get doseEarlyExtra;

  /// Lần uống sớm: nút theo lịch.
  ///
  /// In vi, this message translates to:
  /// **'Lần {time} theo lịch'**
  String doseEarlyScheduled(String time);

  /// Ghi lần uống: hỏi trừ hộp hết hạn.
  ///
  /// In vi, this message translates to:
  /// **'Trừ vào hộp đã hết hạn?'**
  String get doseExpiredTitle;

  /// Ghi lần uống: hỏi trừ hộp hết hạn.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm này không còn hộp còn hạn. Bạn muốn trừ vào hộp đã hết hạn hay chỉ ghi lần uống?'**
  String get doseExpiredBody;

  /// Ghi lần uống: nút không trừ kho.
  ///
  /// In vi, this message translates to:
  /// **'Không trừ'**
  String get doseExpiredSkip;

  /// Ghi lần uống: nút trừ kho.
  ///
  /// In vi, this message translates to:
  /// **'Trừ'**
  String get doseExpiredDeduct;

  /// Sheet Đến giờ uống: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Đến giờ uống · {time}'**
  String reminderSheetTitle(String time);

  /// Sheet xác nhận khi bấm Uống sớm trước giờ uống.
  ///
  /// In vi, this message translates to:
  /// **'Uống sớm · {time}'**
  String reminderSheetEarlyTitle(String time);

  /// Sheet xác nhận khi đánh dấu lần uống quá giờ.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh dấu · {time}'**
  String reminderSheetOverdueTitle(String time);

  /// Sheet Đến giờ uống: đơn vị khi sản phẩm không còn.
  ///
  /// In vi, this message translates to:
  /// **'đơn vị'**
  String get reminderUnitFallback;

  /// Chạm "Đã uống" trên thông báo khi các lần giờ đó đã được đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Không còn lần uống nào cần ghi.'**
  String get reminderNothingToLog;

  /// Sheet Đến giờ uống: nhãn giờ.
  ///
  /// In vi, this message translates to:
  /// **'Giờ uống'**
  String get reminderTimeLabel;

  /// Sheet Đến giờ uống: nút ghi.
  ///
  /// In vi, this message translates to:
  /// **'Ghi đã chọn ({count})'**
  String reminderLogSelected(int count);

  /// Sheet Đến giờ uống: nút đóng.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get reminderLater;

  /// Sản phẩm: tiêu đề hộp thoại khi thêm sản phẩm mới.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm mới'**
  String get productInfoTitle;

  /// Sản phẩm: tiêu đề hộp thoại sửa thông tin.
  ///
  /// In vi, this message translates to:
  /// **'Sửa sản phẩm'**
  String get productInfoEditTitle;

  /// Thông tin sản phẩm: ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên sản phẩm'**
  String get productNameLabel;

  /// Sản phẩm mới: dòng cuối danh sách gợi ý tên hãng, cho biết nguồn (đặc tả brand-suggest).
  ///
  /// In vi, this message translates to:
  /// **'Tên hãng từ thư viện DSLD'**
  String get brandSuggestSource;

  /// Sản phẩm mới: nhãn trình đọc màn hình của một dòng gợi ý tên hãng.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hãng {brand}'**
  String brandSuggestItemSemantics(String brand);

  /// Thông tin sản phẩm: ô mã vạch.
  ///
  /// In vi, this message translates to:
  /// **'Mã vạch (tùy chọn)'**
  String get productBarcodeLabel;

  /// Thông tin sản phẩm: ô đơn vị đếm.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị đếm'**
  String get productCountUnitLabel;

  /// Thông tin sản phẩm: số đơn vị mà lượng trên nhãn tính cho, cạnh nút Sửa (thiết kế so-vien-thuc-uong).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn ghi lượng cho {units} {countUnit}'**
  String productLabelUnitsLine(String units, String countUnit);

  /// Thông tin sản phẩm: ô số viên mà lượng trên nhãn tính cho.
  ///
  /// In vi, this message translates to:
  /// **'Lượng trên nhãn tính cho mấy viên?'**
  String get productLabelUnitsPillLabel;

  /// Như productLabelUnitsPillLabel, đơn vị không phải viên.
  ///
  /// In vi, this message translates to:
  /// **'Lượng trên nhãn tính cho bao nhiêu {countUnit}?'**
  String productLabelUnitsLabel(String countUnit);

  /// Dưới ô số viên mà lượng trên nhãn tính cho.
  ///
  /// In vi, this message translates to:
  /// **'Xem dòng \"Serving Size\" trên nhãn. Không phải số viên bạn uống.'**
  String get productLabelUnitsPillHelper;

  /// Như productLabelUnitsPillHelper, đơn vị không phải viên.
  ///
  /// In vi, this message translates to:
  /// **'Xem dòng \"Serving Size\" trên nhãn. Không phải lượng bạn uống.'**
  String get productLabelUnitsHelper;

  /// Thông tin sản phẩm: ô số đơn vị người dùng uống mỗi lần.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần uống'**
  String get productUsualUnitsLabel;

  /// Dưới ô Mỗi lần uống: lượng chất của số đang gõ.
  ///
  /// In vi, this message translates to:
  /// **'{units} {countUnit} = {result}'**
  String productDoseResult(String units, String countUnit, String result);

  /// Dưới ô lượng khi ghi lần uống, đặt lịch: lượng chất của số đang gõ.
  ///
  /// In vi, this message translates to:
  /// **'= {result}'**
  String doseResultHelper(String result);

  /// Lượng chất của một lần uống khi có nhiều hơn số chất nêu tên.
  ///
  /// In vi, this message translates to:
  /// **'{amounts} và {count} chất khác'**
  String doseResultMore(String amounts, int count);

  /// Ghi bổ sung: số đơn vị nút Ghi sẽ ghi.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần {units} {countUnit}'**
  String doseUsualEach(String units, String countUnit);

  /// Chi tiết sản phẩm: thẻ nhắc số viên trên nhãn khác thư viện nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Số viên đang lưu khác nhãn'**
  String get productServingDiffPillTitle;

  /// Như productServingDiffPillTitle, đơn vị không phải viên.
  ///
  /// In vi, this message translates to:
  /// **'Số {countUnit} đang lưu khác nhãn'**
  String productServingDiffTitle(String countUnit);

  /// Thẻ nhắc: app đang tính thấp hơn nhãn. amount là lượng kèm tên một chất.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện nhãn: {amount} cho {labelUnits} {countUnit}. Đang lưu: cho {savedUnits} {countUnit}, nên app tính thấp hơn nhãn. Xem lại nhãn trên hộp.'**
  String productServingDiffLess(String amount, String labelUnits, String savedUnits, String countUnit);

  /// Thẻ nhắc: app đang tính cao hơn nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện nhãn: {amount} cho {labelUnits} {countUnit}. Đang lưu: cho {savedUnits} {countUnit}, nên app tính cao hơn nhãn. Xem lại nhãn trên hộp.'**
  String productServingDiffMore(String amount, String labelUnits, String savedUnits, String countUnit);

  /// Thẻ nhắc: nút sửa theo thư viện nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Sửa thành {units}'**
  String productServingFix(String units);

  /// Thẻ nhắc: nút giữ số đang lưu.
  ///
  /// In vi, this message translates to:
  /// **'Giữ {units}'**
  String productServingKeep(String units);

  /// Thông báo nhỏ sau khi sửa số viên theo thư viện nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Đã sửa theo nhãn'**
  String get productServingFixed;

  /// Tab Bổ sung: nhãn ở sản phẩm có thẻ nhắc số viên khác nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm lại'**
  String get productServingCheckPill;

  /// Sửa sản phẩm đang dùng: chữ phụ khi đổi số đơn vị mà lượng trên nhãn tính cho (đặc tả product-serving-edit).
  ///
  /// In vi, this message translates to:
  /// **'Lịch và các lần đã uống giữ nguyên số {countUnit}. Lần uống tới tính lượng chất theo số mới.'**
  String productServingChangeNote(String countUnit);

  /// Sửa sản phẩm đang dùng: chữ phụ dưới ô đơn vị đếm khi đổi đơn vị cùng nhóm.
  ///
  /// In vi, this message translates to:
  /// **'Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị.'**
  String get productCountUnitChangeNote;

  /// Sửa sản phẩm đang dùng: chữ phụ dưới ô đơn vị đếm khi đổi giữa đơn vị đếm (viên, gói, giọt) và đơn vị đo (ml, g).
  ///
  /// In vi, this message translates to:
  /// **'Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị. Kiểm lại số còn lại trong hộp.'**
  String get productCountUnitKindChangeNote;

  /// Thông tin sản phẩm: nhóm hộp đang mở.
  ///
  /// In vi, this message translates to:
  /// **'Hộp đang mở (tùy chọn)'**
  String get productOpenBoxTitle;

  /// Hộp: ô số còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Số còn lại'**
  String get boxRemainingLabel;

  /// Thông tin sản phẩm: ô hạn dùng.
  ///
  /// In vi, this message translates to:
  /// **'Hạn dùng'**
  String get boxExpiryLabel;

  /// Hộp: gợi ý định dạng hạn dùng.
  ///
  /// In vi, this message translates to:
  /// **'MM/YYYY'**
  String get expiryHint;

  /// Thông tin sản phẩm: lỗi thiếu tên.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên sản phẩm.'**
  String get productNameRequired;

  /// Thông tin sản phẩm: lỗi số trên nhãn, số mỗi lần uống.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số lớn hơn 0.'**
  String get productServingsInvalid;

  /// Thêm sản phẩm: đã nhập hạn dùng mà để trống số còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số còn lại để lưu hạn dùng.'**
  String get boxRemainingMissing;

  /// Hộp: lỗi số còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Số còn lại không được âm.'**
  String get boxRemainingNegative;

  /// Hộp: lỗi hạn dùng.
  ///
  /// In vi, this message translates to:
  /// **'Nhập hạn dùng theo tháng/năm (MM/YYYY), tháng từ 01 đến 12.'**
  String get expiryInvalid;

  /// Sản phẩm: tiêu đề thanh trên.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm'**
  String get productDetailTitle;

  /// Sản phẩm: dòng lưu trữ trong nhóm Quản lý.
  ///
  /// In vi, this message translates to:
  /// **'Lưu trữ sản phẩm'**
  String get productArchive;

  /// Sản phẩm: tiêu đề hộp thoại lưu trữ.
  ///
  /// In vi, this message translates to:
  /// **'Lưu trữ sản phẩm?'**
  String get productArchiveTitle;

  /// Chi tiết sản phẩm dầu cá: một dòng phần trăm EPA + DHA trên lượng dầu của nhãn (chỉ tính, không đánh giá). name: EPA + DHA, EPA hoặc DHA.
  ///
  /// In vi, this message translates to:
  /// **'{name}: {percent}% ({epaDha}/{oil} mg)'**
  String omega3PurityLine(String name, int percent, String epaDha, String oil);

  /// Chi tiết sản phẩm dầu cá: tên đọc của dòng phần trăm.
  ///
  /// In vi, this message translates to:
  /// **'{name} chiếm {percent}% lượng dầu trên nhãn, {epaDha} trên {oil} mg'**
  String omega3PurityLineSemantics(String name, int percent, String epaDha, String oil);

  /// Chi tiết sản phẩm dầu cá: thiếu dòng dầu hay đơn vị lạ, không tính được.
  ///
  /// In vi, this message translates to:
  /// **'{name}: chưa đủ số liệu trên nhãn'**
  String omega3PurityLineNoData(String name);

  /// Chi tiết sản phẩm dầu cá: EPA + DHA lớn hơn lượng dầu.
  ///
  /// In vi, this message translates to:
  /// **'{name}: số trên nhãn chưa khớp'**
  String omega3PurityLineMismatch(String name);

  /// Sản phẩm: tiêu đề nhóm cuối trang.
  ///
  /// In vi, this message translates to:
  /// **'Quản lý'**
  String get productManage;

  /// Chi tiết sản phẩm: hỏi lưu trữ.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn sản phẩm khỏi danh sách và dừng mọi lịch uống của nó từ hôm nay. Lịch sử đã uống vẫn được giữ. Xem lại hay dùng lại ở mục Đã lưu trữ, cuối tab Bổ sung.'**
  String get productArchiveBody;

  /// Chi tiết sản phẩm: nút xác nhận lưu trữ.
  ///
  /// In vi, this message translates to:
  /// **'Lưu trữ'**
  String get productArchiveAction;

  /// Chi tiết sản phẩm: dòng xóa hẳn cuối nhóm Quản lý (đặc tả product-delete).
  ///
  /// In vi, this message translates to:
  /// **'Xóa hẳn sản phẩm'**
  String get productDelete;

  /// Hộp thoại xóa hẳn sản phẩm: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Xóa hẳn sản phẩm?'**
  String get productDeleteTitle;

  /// Hộp thoại xóa hẳn sản phẩm: đoạn đầu.
  ///
  /// In vi, this message translates to:
  /// **'Xóa {name} cùng thành phần, các hộp trong kho và lịch uống. Không hoàn tác được.'**
  String productDeleteBody(String name);

  /// Hộp thoại xóa hẳn sản phẩm: câu thêm khi có lịch đang chạy, chỉ của chủ máy.
  ///
  /// In vi, this message translates to:
  /// **'{count} lịch uống đang chạy sẽ dừng.'**
  String productDeleteSchedules(int count);

  /// Hộp thoại xóa hẳn sản phẩm: câu thêm khi trong các lịch đang chạy có lịch của người nhà.
  ///
  /// In vi, this message translates to:
  /// **'{count} lịch uống đang chạy sẽ dừng, kể cả của người nhà.'**
  String productDeleteSchedulesShared(int count);

  /// Hộp thoại xóa hẳn sản phẩm đang dùng: câu cuối, chỉ cách giữ lại.
  ///
  /// In vi, this message translates to:
  /// **'Nếu còn muốn dùng lại, hãy chọn Lưu trữ sản phẩm.'**
  String get productDeleteArchiveHint;

  /// Hộp thoại xóa hẳn sản phẩm: câu thêm khi đã có lần uống (tính cả người nhà).
  ///
  /// In vi, this message translates to:
  /// **'{count} lần uống đã ghi vẫn được giữ với tên {name}, lượng chất không đổi.'**
  String productDeleteKeepsDoses(int count, String name);

  /// Hộp thoại xóa hẳn sản phẩm: nút xác nhận.
  ///
  /// In vi, this message translates to:
  /// **'Xóa hẳn'**
  String get productDeleteAction;

  /// Thông báo nhỏ sau khi xóa hẳn sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa hẳn {name}'**
  String productDeleted(String name);

  /// Chi tiết sản phẩm đã lưu trữ: nhãn cạnh tên (đặc tả archived-products).
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu trữ'**
  String get productArchivedTag;

  /// Chi tiết sản phẩm đã lưu trữ: số lần đã ghi uống.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống {count} lần'**
  String productDoseCount(int count);

  /// Chi tiết sản phẩm đã lưu trữ: ngày uống đầu và cuối.
  ///
  /// In vi, this message translates to:
  /// **'Từ {from} đến {to}'**
  String productDoseRange(String from, String to);

  /// Chi tiết sản phẩm đã lưu trữ: chỉ uống trong một ngày.
  ///
  /// In vi, this message translates to:
  /// **'Ngày {date}'**
  String productDoseOneDay(String date);

  /// Chi tiết sản phẩm đã lưu trữ: nút đưa sản phẩm về danh sách.
  ///
  /// In vi, this message translates to:
  /// **'Dùng lại'**
  String get productUnarchive;

  /// Chi tiết sản phẩm: thông báo nhỏ sau "Dùng lại".
  ///
  /// In vi, this message translates to:
  /// **'Đã đưa {name} về danh sách'**
  String productUnarchived(String name);

  /// Kho, hộp: số còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Còn {amount} {unit}'**
  String stockRemaining(String amount, String unit);

  /// Chi tiết sản phẩm: kho hết.
  ///
  /// In vi, this message translates to:
  /// **'Kho đã hết'**
  String get stockEmpty;

  /// Chi tiết sản phẩm: kho kèm hạn dùng gần nhất.
  ///
  /// In vi, this message translates to:
  /// **'{stock} · HSD {month}'**
  String stockWithExpiry(String stock, String month);

  /// Chi tiết sản phẩm: số đã hết hạn.
  ///
  /// In vi, this message translates to:
  /// **'Đã hết hạn: {amount} {unit}'**
  String stockExpired(String amount, String unit);

  /// Chi tiết sản phẩm: số hộp.
  ///
  /// In vi, this message translates to:
  /// **'{count} hộp · Chạm để xem / thêm hộp'**
  String stockBoxesHint(int count);

  /// Chi tiết sản phẩm, Sửa sản phẩm: phần ghi đúng như nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Theo nhãn'**
  String get productLabelSection;

  /// Chi tiết sản phẩm: lịch và lượng người dùng uống.
  ///
  /// In vi, this message translates to:
  /// **'Bạn uống'**
  String get productUsageSection;

  /// Khối Theo nhãn: số đơn vị mà nhãn ghi lượng cho.
  ///
  /// In vi, this message translates to:
  /// **'Khẩu phần'**
  String get productServingRow;

  /// Khối Theo nhãn: lượng app dùng để tính, khi khác số in trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'App tính: {amount}'**
  String productAppCounts(String amount);

  /// Khối Theo nhãn: nhãn ghi khối lượng hợp chất, app tính lượng chất trong đó.
  ///
  /// In vi, this message translates to:
  /// **'App tính: {amount} {nutrient}'**
  String productAppCountsOf(String amount, String nutrient);

  /// Khối Theo nhãn: các hàng của nhãn chưa có trong danh sách chất ở trên, nguyên văn.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn còn ghi'**
  String get productLabelOthers;

  /// Khối Bạn uống: số đơn vị mỗi ngày.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày theo lịch'**
  String get productPerDay;

  /// Khối Bạn uống: các ngày khác nhau thì số là của ngày nhiều nhất.
  ///
  /// In vi, this message translates to:
  /// **'Ngày uống nhiều nhất'**
  String get productMaxDay;

  /// Chi tiết sản phẩm: mở hết các chất của khối.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm {count} chất'**
  String productMoreNutrients(int count);

  /// Khối Theo nhãn khi sản phẩm chưa có thành phần.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thành phần'**
  String get productNoIngredients;

  /// Sửa sản phẩm: bấm Lưu khi đã sửa thành phần mà còn dòng cần kiểm.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} dòng cần kiểm. Chạm từng dòng để sửa.'**
  String productLinesNeedReview(int count);

  /// Thành phần: chất không có tên.
  ///
  /// In vi, this message translates to:
  /// **'Chất khác'**
  String get ingredientOther;

  /// Thành phần: dạng hợp chất chưa rõ.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ dạng'**
  String get ingredientUnknownForm;

  /// Chi tiết sản phẩm: vitamin E nhãn không ghi tự nhiên hay tổng hợp, nên số so với mức khuyến nghị tính như dạng tổng hợp (khác số trên nhãn).
  ///
  /// In vi, this message translates to:
  /// **'dạng chưa rõ, tính như dạng tổng hợp'**
  String get ingredientVitEUnknownForm;

  /// Chi tiết sản phẩm: cách dùng theo DSLD.
  ///
  /// In vi, this message translates to:
  /// **'Cách dùng trên nhãn'**
  String get productSuggestedUse;

  /// Chi tiết sản phẩm: thành phần khác theo DSLD.
  ///
  /// In vi, this message translates to:
  /// **'Thành phần khác (theo nhãn)'**
  String get productOtherIngredients;

  /// Chi tiết sản phẩm: chưa có lịch.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch uống'**
  String get productNoSchedule;

  /// Sản phẩm: một dòng lịch.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày {amount} {unit} lúc {time}'**
  String productScheduleLine(String amount, String unit, String time);

  /// Chi tiết sản phẩm: nút đặt lịch đầu tiên.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lịch'**
  String get productSetSchedule;

  /// Chi tiết sản phẩm: nút thêm lịch.
  ///
  /// In vi, this message translates to:
  /// **'Thêm lịch'**
  String get productAddSchedule;

  /// Chi tiết sản phẩm: lịch đã kết thúc nhưng còn hiệu lực hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Còn đến hết hôm nay'**
  String get productScheduleUntilToday;

  /// Chi tiết sản phẩm: lịch bắt đầu từ ngày mai.
  ///
  /// In vi, this message translates to:
  /// **'Từ ngày mai'**
  String get productScheduleFromTomorrow;

  /// Chi tiết sản phẩm: nút ghi lần uống.
  ///
  /// In vi, this message translates to:
  /// **'Ghi lần uống'**
  String get productLogDose;

  /// Hộp: tiêu đề thanh trên.
  ///
  /// In vi, this message translates to:
  /// **'Hộp'**
  String get boxesTitle;

  /// Quản lý hộp: nút và tiêu đề thêm hộp.
  ///
  /// In vi, this message translates to:
  /// **'Thêm hộp'**
  String get boxAdd;

  /// Quản lý hộp: tiêu đề sửa hộp.
  ///
  /// In vi, this message translates to:
  /// **'Sửa hộp'**
  String get boxEdit;

  /// Quản lý hộp: ô số còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Số còn lại ({unit})'**
  String boxRemainingUnit(String unit);

  /// Quản lý hộp: ô hạn dùng.
  ///
  /// In vi, this message translates to:
  /// **'Hạn dùng (tùy chọn)'**
  String get boxExpiryOptional;

  /// Quản lý hộp: xóa lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Không xóa được hộp. Thử lại.'**
  String get boxDeleteFailed;

  /// Quản lý hộp: nhóm còn hạn.
  ///
  /// In vi, this message translates to:
  /// **'Còn hạn'**
  String get boxesValid;

  /// Quản lý hộp: nhóm hết hạn.
  ///
  /// In vi, this message translates to:
  /// **'Đã hết hạn'**
  String get boxesExpired;

  /// Quản lý hộp: hộp không có hạn.
  ///
  /// In vi, this message translates to:
  /// **'Không ghi hạn dùng'**
  String get boxNoExpiry;

  /// Quản lý hộp: hạn dùng.
  ///
  /// In vi, this message translates to:
  /// **'HSD {month}'**
  String boxExpiry(String month);

  /// Quản lý hộp: chưa có hộp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hộp nào.'**
  String get boxesEmpty;

  /// Hộp: lỗi tải.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được danh sách hộp.'**
  String get boxesLoadFailed;

  /// Tab Bổ sung: đọc danh sách lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được danh sách sản phẩm.'**
  String get supplementsLoadFailed;

  /// Tab Bổ sung: chưa có sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có sản phẩm bổ sung nào.'**
  String get supplementsEmpty;

  /// Tab Bổ sung: nút thêm sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Thêm sản phẩm'**
  String get supplementsAddProduct;

  /// Tab Bổ sung: nhóm kho.
  ///
  /// In vi, this message translates to:
  /// **'Kho'**
  String get supplementsStock;

  /// Tab Bổ sung: dòng cuối danh sách, mở danh sách sản phẩm đã lưu trữ.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu trữ ({count})'**
  String supplementsArchivedRow(int count);

  /// Tab Bổ sung: mọi sản phẩm đã lưu trữ.
  ///
  /// In vi, this message translates to:
  /// **'Không có sản phẩm nào đang dùng.'**
  String get supplementsAllArchived;

  /// Tab Bổ sung: nút phụ của màn trống khi mọi sản phẩm đã lưu trữ.
  ///
  /// In vi, this message translates to:
  /// **'Xem {count} sản phẩm đã lưu trữ'**
  String supplementsViewArchived(int count);

  /// Màn sản phẩm đã lưu trữ: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm đã lưu trữ'**
  String get archivedProductsTitle;

  /// Màn sản phẩm đã lưu trữ: đã dùng lại hết.
  ///
  /// In vi, this message translates to:
  /// **'Không còn sản phẩm nào đã lưu trữ.'**
  String get archivedProductsEmpty;

  /// Sản phẩm đã lưu trữ: ngày uống lần cuối.
  ///
  /// In vi, this message translates to:
  /// **'Uống lần cuối {date}'**
  String archivedLastTaken(String date);

  /// Sản phẩm đã lưu trữ: chưa ghi lần uống nào.
  ///
  /// In vi, this message translates to:
  /// **'Chưa uống lần nào'**
  String get archivedNeverTaken;

  /// Sản phẩm đã lưu trữ: dòng phụ kèm số còn lại khi còn kho.
  ///
  /// In vi, this message translates to:
  /// **'{taken} · còn {amount} {unit}'**
  String archivedWithStock(String taken, String amount, String unit);

  /// Tab Bổ sung: nhãn sắp hết.
  ///
  /// In vi, this message translates to:
  /// **'Sắp hết'**
  String get stockLowPill;

  /// Tab Bổ sung: nhãn có lưu ý theo lịch.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý lịch'**
  String get scheduleNoticePill;

  /// Tab Bổ sung: dòng đầu thẻ Lần uống hôm nay khi lịch cộng lại vượt giới hạn an toàn; {nutrients} là tên các chất, cách nhau bằng dấu phẩy.
  ///
  /// In vi, this message translates to:
  /// **'Lịch vượt giới hạn: {nutrients}'**
  String supplementsOverLimitLine(String nutrients);

  /// Thêm sản phẩm: ô tìm trong thư viện nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Tên sản phẩm, mã vạch'**
  String get dsldSearchHint;

  /// Tìm DSLD: thư viện chưa dùng được.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện nhãn tạm thời không khả dụng, vẫn dùng được chụp nhãn.'**
  String get dsldUnavailable;

  /// Tìm DSLD: chưa tìm.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên sản phẩm hoặc tên hãng (tiếng Anh trên nhãn).'**
  String get dsldSearchPrompt;

  /// Tìm DSLD: không có kết quả.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy kết quả phù hợp.'**
  String get dsldNoResults;

  /// Tìm DSLD: nút quay lại chụp nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Chụp ảnh nhãn'**
  String get dsldScanLabel;

  /// Tìm DSLD: dòng cuối danh sách.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy sản phẩm? Chụp ảnh bảng thành phần'**
  String get dsldNotFoundScan;

  /// Nút mở cài đặt quyền của app.
  ///
  /// In vi, this message translates to:
  /// **'Mở cài đặt'**
  String get openSettingsAction;

  /// Nút đóng.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get closeAction;

  /// Nút sửa.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get editAction;

  /// Thêm sản phẩm: nhãn đọc của nút đèn pin khi đèn đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Bật đèn pin'**
  String get scanTorchOn;

  /// Thêm sản phẩm: nhãn đọc của nút đèn pin khi đèn đang bật.
  ///
  /// In vi, this message translates to:
  /// **'Tắt đèn pin'**
  String get scanTorchOff;

  /// Thêm sản phẩm: hướng dẫn dưới khung camera.
  ///
  /// In vi, this message translates to:
  /// **'Đưa mã vạch vào khung để tìm sản phẩm đã lưu hoặc trong thư viện nhãn.'**
  String get scanHint;

  /// Thêm sản phẩm: mã vạch trùng sản phẩm đã lưu.
  ///
  /// In vi, this message translates to:
  /// **'Đã tìm thấy sản phẩm đã lưu.'**
  String get scanFoundSaved;

  /// Thêm sản phẩm: mã vạch chỉ trùng sản phẩm đã lưu trữ; mở chi tiết để dùng lại.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm này đã lưu trữ.'**
  String get scanFoundArchived;

  /// Thêm sản phẩm: mã chưa có ở đâu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thấy trong thư viện nhãn. Hãy chụp bảng thành phần hoặc nhập tay.'**
  String get scanNotInLibrary;

  /// Thêm sản phẩm: tra mã lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tra được mã vạch. Thử lại.'**
  String get scanLookupFailed;

  /// Thêm sản phẩm: một mã nhiều bản ghi DSLD.
  ///
  /// In vi, this message translates to:
  /// **'Chọn phiên bản nhãn'**
  String get scanPickVersionTitle;

  /// Thêm sản phẩm: một mã nhiều bản ghi DSLD.
  ///
  /// In vi, this message translates to:
  /// **'Mã {barcode} có {count} bản ghi:'**
  String scanPickVersionBody(String barcode, int count);

  /// Thêm sản phẩm: chưa có quyền máy ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có quyền máy ảnh. Bạn có thể mở cài đặt, chọn ảnh từ thư viện hoặc nhập tay.'**
  String get scanCameraDenied;

  /// Thêm sản phẩm: người dùng từ chối quyền thư viện ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có quyền xem ảnh. Bạn có thể mở cài đặt, chụp ảnh nhãn hoặc nhập tay.'**
  String get scanPhotosDenied;

  /// Nút xác nhận của bộ chọn ngày toàn màn hình (chọn ngày, chưa lưu).
  ///
  /// In vi, this message translates to:
  /// **'Chọn'**
  String get datePickerConfirm;

  /// Thêm nguyên liệu: khi chưa gõ gì.
  ///
  /// In vi, this message translates to:
  /// **'Gõ tên nguyên liệu, có dấu hay không dấu đều được.'**
  String get homeRecipeSearchIntro;

  /// Món nhà nấu: bấm Lưu khi còn nguyên liệu không tìm thấy.
  ///
  /// In vi, this message translates to:
  /// **'Có nguyên liệu không còn trong thư viện. Xóa nguyên liệu đó rồi lưu.'**
  String get homeRecipeRemoveMissing;

  /// Nút ghi nhanh trên dòng Gần đây ở Thêm buổi tập (workout-quick-log).
  ///
  /// In vi, this message translates to:
  /// **'Ghi'**
  String get workoutQuickLog;

  /// Trình đọc màn hình: nút ghi nhanh buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Ghi {name} {minutes} phút'**
  String workoutQuickLogSemantics(String name, String minutes);

  /// Dòng phụ của dòng Gần đây có nút ghi nhanh: số phút lần trước.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút'**
  String workoutQuickMinutes(String minutes);

  /// Dòng phụ của dòng Gần đây có nút ghi nhanh: số phút lần trước và calo của số phút đó.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút · {kcal} kcal'**
  String workoutQuickMinutesKcal(String minutes, int kcal);

  /// Sau khi ghi nhanh buổi tập (kèm Hoàn tác).
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name} · {minutes} phút'**
  String workoutQuickLoggedSnack(String name, String minutes);

  /// Sau khi ghi nhanh buổi tập mà lần ghi đánh dấu buổi theo lịch lệch không quá 2 giờ (kèm Hoàn tác).
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name} · {minutes} phút, tính cho buổi {time} theo lịch'**
  String workoutQuickLoggedPlanSnack(String name, String minutes, String time);

  /// Sau khi ghi buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name}'**
  String workoutLoggedSnack(String name);

  /// Sau khi sửa buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {name}'**
  String workoutUpdatedSnack(String name);

  /// Thêm buổi tập với giờ chưa tới: đã đặt lịch một lần.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt lịch tập {time} hôm nay'**
  String workoutPlannedSnack(String time);

  /// Thay cho buổi theo lịch khi buổi có nhiều hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Cả buổi {count} hoạt động được đánh dấu đã tập'**
  String workoutPlanReplaceMany(int count);

  /// Quyền riêng tư: phân biệt Xuất dữ liệu với sao lưu và báo cáo.
  ///
  /// In vi, this message translates to:
  /// **'Tệp JSON để xem hoặc chuyển đi. Không dùng để khôi phục.'**
  String get privacyExportSubtitle;

  /// Sau khi sửa một lần uống.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu {name}'**
  String savedNameSnack(String name);

  /// Sau khi sửa thông tin sản phẩm, sửa hộp.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu thay đổi.'**
  String get changesSavedSnack;

  /// Sau khi thêm hộp vào kho.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm hộp.'**
  String get boxAddedSnack;

  /// Sau khi lưu trữ sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu trữ sản phẩm.'**
  String get productArchivedSnack;

  /// Màn Hộp đã dùng hết khi trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hộp nào dùng hết.'**
  String get finishedBoxesEmpty;

  /// Chi tiết chất, 30 ngày: xem ngày trước của biểu đồ.
  ///
  /// In vi, this message translates to:
  /// **'Ngày trước'**
  String get nutrientPreviousDay;

  /// Chi tiết chất, 30 ngày: xem ngày sau của biểu đồ.
  ///
  /// In vi, this message translates to:
  /// **'Ngày sau'**
  String get nutrientNextDay;

  /// Chi tiết chất, 30 ngày: dưới biểu đồ khi chưa chọn ngày.
  ///
  /// In vi, this message translates to:
  /// **'Chạm một cột để xem ngày đó.'**
  String get nutrientHistoryTapHint;

  /// Thời gian biểu uống nước, mục Hôm nay: tổng đã ghi, gồm cả ngoài thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống hôm nay: {ml} ml'**
  String waterDrunkToday(String ml);

  /// Thời gian biểu uống nước: các lần ghi nhanh, Ghi nước hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Ngoài thời gian biểu'**
  String get waterUnscheduledHeader;

  /// Nhật ký, xếp theo giờ: lọc một loại mà ngày không có mục loại đó.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mục nào thuộc loại này trong ngày.'**
  String get diaryFilterEmpty;

  /// Giờ trong ngày khi mở từ nút Đặt lịch lần đầu: vì sao hỏi.
  ///
  /// In vi, this message translates to:
  /// **'Hỏi một lần trước khi đặt lịch, để app điền sẵn giờ. Để nguyên rồi bấm Tiếp tục cũng được, sửa lại ở Tôi → Giờ trong ngày.'**
  String get dayTimesConfirmIntro;

  /// Thông báo nhỏ sau khi đặt lịch uống lúc Nhắc giờ đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu lịch. Nhắc giờ đang tắt nên sẽ không có thông báo.'**
  String get scheduleSavedRemindersOff;

  /// Đặt lịch, Sửa lịch của một sản phẩm: lưu xong, áp dụng từ hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu lịch.'**
  String get scheduleSaved;

  /// Sửa giờ: sản phẩm có lịch kèm ngày kết thúc không nằm trong danh sách.
  ///
  /// In vi, this message translates to:
  /// **'Lịch có ngày kết thúc ở giờ này sửa ở Chi tiết sản phẩm: {names}.'**
  String slotEndDatedNote(String names);

  /// Thêm giờ: vì sao nút Lưu đang khóa.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất một sản phẩm để lưu.'**
  String get slotPickProductHint;

  /// Đặt lịch uống, lịch tập: bỏ ngày kết thúc đã chọn.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ngày kết thúc'**
  String get endDateClear;

  /// Thêm sản phẩm: vừa thêm ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {added} ảnh (tổng {total}). Có thể chụp thêm mặt khác rồi bấm Đọc {total} ảnh.'**
  String scanImagesAdded(int added, int total);

  /// Thêm sản phẩm: chụp hoặc chọn ảnh lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn hoặc chụp được ảnh. Thử lại.'**
  String get scanPickFailed;

  /// Thêm sản phẩm: đang đọc chữ trên một ảnh (đặc tả label-read-progress).
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc chữ trên ảnh...'**
  String get scanReadingOne;

  /// Thêm sản phẩm: đang đọc ảnh thứ {index} trong {total} ảnh (từ hai ảnh; đặc tả label-read-progress).
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc ảnh {index}/{total}...'**
  String scanReadingImage(int index, int total);

  /// Thêm sản phẩm: đọc chữ lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được chữ từ ảnh. Thử lại hoặc nhập tay.'**
  String get scanReadFailed;

  /// Thêm sản phẩm: nút quét một lần.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã vạch'**
  String get scanBarcodeButton;

  /// Thêm sản phẩm: thư viện DSLD đang mở lần đầu.
  ///
  /// In vi, this message translates to:
  /// **'Đang chuẩn bị thư viện nhãn (lần đầu)...'**
  String get dsldPreparing;

  /// Thêm sản phẩm: nhóm ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh đã chọn ({count})'**
  String scanImagesTitle(int count);

  /// Thêm sản phẩm: một ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh {index}'**
  String scanImageItem(int index);

  /// Thêm sản phẩm: nút xóa ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Xóa ảnh'**
  String get scanRemoveImage;

  /// Thêm sản phẩm: nút đọc chữ.
  ///
  /// In vi, this message translates to:
  /// **'Đọc {count} ảnh'**
  String scanAnalyze(int count);

  /// Thêm sản phẩm: nút chụp ảnh đầu tiên.
  ///
  /// In vi, this message translates to:
  /// **'Chụp ảnh nhãn (tên, thành phần)'**
  String get scanCapture;

  /// Thêm sản phẩm: nút chụp thêm.
  ///
  /// In vi, this message translates to:
  /// **'Chụp thêm ảnh khác'**
  String get scanCaptureMore;

  /// Thêm sản phẩm: nút chọn ảnh đầu tiên.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh từ thư viện'**
  String get scanPickGallery;

  /// Thêm sản phẩm: nút chọn thêm ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Chọn thêm ảnh từ thư viện'**
  String get scanPickGalleryMore;

  /// Thêm sản phẩm: nút nhập tay.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tay từng dòng'**
  String get scanManual;

  /// Xác nhận thành phần: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận thành phần'**
  String get confirmTitle;

  /// Sửa sản phẩm: câu dưới danh sách thành phần khi đã sửa.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi thành phần chỉ áp dụng cho lần uống mới.'**
  String get confirmEditIntro;

  /// Xác nhận thành phần: lời đầu khi từ DSLD.
  ///
  /// In vi, this message translates to:
  /// **'Điền sẵn từ thư viện nhãn Mỹ (NIH DSLD). Kiểm tra lại trước khi lưu.'**
  String get confirmDsldIntro;

  /// Xác nhận thành phần: lời đầu.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra và đánh dấu xác nhận từng dòng trước khi lưu.'**
  String get confirmIntro;

  /// Xác nhận thành phần: số dòng cần kiểm.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} dòng cần kiểm. Bấm Sửa ở từng dòng.'**
  String confirmReviewCount(int count);

  /// Xác nhận thành phần: nút xác nhận mọi dòng (DSLD).
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận tất cả ({count})'**
  String confirmAll(int count);

  /// Xác nhận thành phần: chọn mọi dòng.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tất cả ({count})'**
  String confirmSelectAll(int count);

  /// Xác nhận thành phần: bỏ chọn mọi dòng.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn tất cả'**
  String get confirmDeselectAll;

  /// Xác nhận thành phần: chưa có dòng.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có dòng thành phần nào.'**
  String get confirmNoLines;

  /// Xác nhận thành phần: nút thêm dòng.
  ///
  /// In vi, this message translates to:
  /// **'Thêm dòng thành phần'**
  String get confirmAddLine;

  /// Xác nhận thành phần: chữ OCR.
  ///
  /// In vi, this message translates to:
  /// **'Chữ đã đọc từ ảnh ({count} dòng)'**
  String confirmOcrText(int count);

  /// Xác nhận thành phần: tiêu đề mục hàng có số mà app chưa biết là chất gì (đặc tả label-reading-accuracy, mục 5).
  ///
  /// In vi, this message translates to:
  /// **'Chưa nhận ra ({count})'**
  String confirmUnrecognizedTitle(int count);

  /// Xác nhận thành phần: mô tả mục Chưa nhận ra.
  ///
  /// In vi, this message translates to:
  /// **'Hàng có số trên nhãn nhưng app chưa biết là chất gì. Thêm nếu cần.'**
  String get confirmUnrecognizedHint;

  /// Xác nhận thành phần: dưới bộ đếm, còn hàng ở mục Chưa nhận ra; chạm để cuộn tới (thiết kế ux-ra-soat-21-12).
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} dòng chưa nhận ra'**
  String confirmUnrecognizedLeft(int count);

  /// Xác nhận thành phần: nút thêm một hàng của mục Chưa nhận ra thành dòng thành phần.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get confirmUnrecognizedAdd;

  /// Xác nhận thành phần: nhãn đọc màn hình của nút Thêm ở mục Chưa nhận ra.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {text}'**
  String confirmUnrecognizedAddSemantics(String text);

  /// Xác nhận thành phần: tiêu đề mục chất có trên nhãn mà nhãn chỉ ghi % hay một mức chặn (đặc tả dong-nhan-khong-ghi-luong).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn không ghi lượng ({count})'**
  String confirmUncountedTitle(int count);

  /// Xác nhận thành phần: mô tả mục Nhãn không ghi lượng.
  ///
  /// In vi, this message translates to:
  /// **'App không tính các chất này vào tổng và cảnh báo. Thêm nếu bạn biết lượng.'**
  String get confirmUncountedHint;

  /// Xác nhận thành phần: dưới bộ đếm; chạm để cuộn tới mục Nhãn không ghi lượng.
  ///
  /// In vi, this message translates to:
  /// **'{count} chất không ghi lượng'**
  String confirmUncountedLeft(int count);

  /// Mục Nhãn không ghi lượng: chữ in trên nhãn, vd. 8% hay <1 g.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn chỉ ghi {printed}'**
  String uncountedPrinted(String printed);

  /// Mục Nhãn không ghi lượng: số % in trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'{value}%'**
  String uncountedPercent(String value);

  /// Mục Nhãn không ghi lượng: mức chặn in trên nhãn, sau dấu <.
  ///
  /// In vi, this message translates to:
  /// **'{value} {unit}'**
  String uncountedAmount(String value, String unit);

  /// Mục Nhãn không ghi lượng: trình đọc màn hình đọc dấu <.
  ///
  /// In vi, this message translates to:
  /// **'dưới {amount}'**
  String uncountedLessThanSpoken(String amount);

  /// Bảng Thêm dòng mở từ mục Nhãn không ghi lượng; printed là câu Nhãn chỉ ghi 8%.
  ///
  /// In vi, this message translates to:
  /// **'{printed}, không ghi lượng.'**
  String uncountedNotePercent(String printed);

  /// Bảng Thêm dòng mở từ mục Nhãn không ghi lượng; printed là câu Nhãn chỉ ghi <1 g.
  ///
  /// In vi, this message translates to:
  /// **'{printed}, không ghi lượng chính xác.'**
  String uncountedNoteLessThan(String printed);

  /// Xác nhận thành phần, bảng Sửa dòng: nhãn đọc màn hình của dải ảnh hàng trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh hàng trên nhãn: {text}. Chạm để phóng to.'**
  String labelRowImageSemantics(String text);

  /// Tiêu đề hộp thoại ảnh nhãn phóng to vào một hàng.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh nhãn'**
  String get labelImageTitle;

  /// Xác nhận thành phần: nút tiếp tục.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get confirmContinue;

  /// Xác nhận thành phần: dòng đếm trên nút.
  ///
  /// In vi, this message translates to:
  /// **'Đã xác nhận {done}/{total} dòng'**
  String confirmCount(Object done, Object total);

  /// Thành phần: dòng chưa chọn chất.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn chất'**
  String get ingredientNotChosen;

  /// Thành phần: có lượng, chưa có đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'{amount} · Chưa rõ đơn vị'**
  String ingredientUnitUnknown(String amount);

  /// Thành phần: hợp chất quy ra nguyên tố.
  ///
  /// In vi, this message translates to:
  /// **'{form} · nhãn {amount} → nguyên tố {elemental} {unit}'**
  String ingredientCompoundLine(String form, String amount, String elemental, String unit);

  /// Thành phần: dòng folate µg DFE kèm lượng axit folic nhãn ghi trong ngoặc.
  ///
  /// In vi, this message translates to:
  /// **'{detail} · trong đó axit folic {amount} µg'**
  String ingredientFolicAcidPart(String detail, String amount);

  /// Xác nhận thành phần: lượng kèm dạng trên nhãn (chữ in trên nhãn), vd. "6 mg · thiamine HCl".
  ///
  /// In vi, this message translates to:
  /// **'{detail} · {form}'**
  String ingredientAmountWithLabelForm(String detail, String form);

  /// Xác nhận thành phần: lượng app tính khi khác số trên nhãn, vd. "6 mg · Beta-Carotene · tính là 3000 µg RAE".
  ///
  /// In vi, this message translates to:
  /// **'{detail} · tính là {amount} {unit}'**
  String ingredientCountedAs(String detail, String amount, String unit);

  /// Xác nhận thành phần: app chưa xác định được cách tính theo dạng trên nhãn, tính giới hạn thận trọng.
  ///
  /// In vi, this message translates to:
  /// **'{detail} · tính thận trọng'**
  String ingredientCautious(String detail);

  /// Sửa dòng: ô chữ dạng trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Dạng trên nhãn (không bắt buộc)'**
  String get labelFormFieldLabel;

  /// Sửa dòng: gợi ý dưới ô dạng trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Chữ trên nhãn sau \"as\" hoặc trong ngoặc. Chỉ để xem, không đổi cách tính.'**
  String get labelFormFieldHelper;

  /// Sửa dòng: nút xóa chữ trong ô dạng trên nhãn (nhãn đọc màn hình).
  ///
  /// In vi, this message translates to:
  /// **'Xóa dạng trên nhãn'**
  String get labelFormClear;

  /// Thành phần: dạng kèm lượng.
  ///
  /// In vi, this message translates to:
  /// **'{form} · {detail}'**
  String ingredientWithForm(String form, String detail);

  /// Dòng cần kiểm: chưa có lượng.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lượng. Bấm Sửa và nhập theo nhãn.'**
  String get reviewNoAmount;

  /// Dòng cần kiểm: chưa có đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được đơn vị. Bấm Sửa và chọn đơn vị theo nhãn.'**
  String get reviewNoUnit;

  /// Dòng cần kiểm: đơn vị không hợp.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị \"{unit}\" chưa phù hợp với chất này. Bấm Sửa để chọn lại.'**
  String reviewUnitIncompatible(String unit);

  /// Thành phần: số lớn bất thường.
  ///
  /// In vi, this message translates to:
  /// **'Số này khá lớn so với mức thông thường, hãy kiểm lại đơn vị mg/µg trên nhãn.'**
  String get largeAmountWarning;

  /// Trợ năng: ô chọn của dòng cần kiểm.
  ///
  /// In vi, this message translates to:
  /// **'Cần kiểm, bấm Sửa'**
  String get reviewSemantics;

  /// Xác nhận thành phần: nút xóa dòng.
  ///
  /// In vi, this message translates to:
  /// **'Xóa dòng'**
  String get removeLineTooltip;

  /// Sửa dòng: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Sửa dòng'**
  String get editLineTitle;

  /// Sửa dòng thành phần: tiêu đề khi thêm dòng mới.
  ///
  /// In vi, this message translates to:
  /// **'Thêm dòng'**
  String get editLineNewTitle;

  /// Sửa dòng: ô chất.
  ///
  /// In vi, this message translates to:
  /// **'Chất dinh dưỡng'**
  String get nutrientLabel;

  /// Sửa dòng: chất ngoài gói dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Chất khác (không tính giới hạn)'**
  String get otherNutrientOption;

  /// Sửa dòng: tên chất khác.
  ///
  /// In vi, this message translates to:
  /// **'Tên chất (vd. Coenzyme Q10)'**
  String get freeNameLabel;

  /// Sửa dòng: ô lượng.
  ///
  /// In vi, this message translates to:
  /// **'Lượng mỗi khẩu phần'**
  String get amountPerServingLabel;

  /// Sửa dòng: ô đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị'**
  String get unitFieldLabel;

  /// Sửa dòng folate: dạng trên nhãn là 5-MTHF và đơn vị µg hay mg (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 7).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn không ghi µg DFE, nên tính như axit folic.'**
  String get folateMethylByMassNote;

  /// Sửa dòng: ô dạng hợp chất.
  ///
  /// In vi, this message translates to:
  /// **'Số trên nhãn tính theo'**
  String get formOnLabel;

  /// Sửa dòng: dạng nguyên tố.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên tố (elemental)'**
  String get elementalOption;

  /// Sửa dòng: dạng chưa rõ.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ dạng (tính thận trọng)'**
  String get unknownFormCautious;

  /// Sửa dòng: dạng vitamin E.
  ///
  /// In vi, this message translates to:
  /// **'Vitamin E tính theo'**
  String get vitEFormLabel;

  /// Sửa dòng: vitamin E tự nhiên.
  ///
  /// In vi, this message translates to:
  /// **'Tự nhiên (d-alpha)'**
  String get vitENatural;

  /// Sửa dòng: vitamin E tổng hợp.
  ///
  /// In vi, this message translates to:
  /// **'Tổng hợp (dl-alpha)'**
  String get vitESynthetic;

  /// Sửa dòng thành phần: ô chọn dạng folate (chủ dự án duyệt 17/12/2026, docs/cho-quyet-2026-12-17.md mục 6).
  ///
  /// In vi, this message translates to:
  /// **'Folate tính theo'**
  String get folateFormLabel;

  /// Sửa dòng thành phần: dạng folate là axit folic, tính vào giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Axit folic (tính giới hạn)'**
  String get folateFolicAcid;

  /// Sửa dòng thành phần: dạng folate tự nhiên (kể cả methylfolate), không tính vào giới hạn an toàn (giới hạn của NASEM chỉ cho axit folic).
  ///
  /// In vi, this message translates to:
  /// **'Folate tự nhiên, methylfolate (không tính giới hạn)'**
  String get folateNatural;

  /// Sửa dòng: dạng vitamin A.
  ///
  /// In vi, this message translates to:
  /// **'Vitamin A tính theo'**
  String get vitAFormLabel;

  /// Sửa dòng: vitamin A dạng retinol.
  ///
  /// In vi, this message translates to:
  /// **'Retinol / Retinyl (tính giới hạn)'**
  String get vitARetinol;

  /// Sửa dòng: vitamin A dạng beta-caroten.
  ///
  /// In vi, this message translates to:
  /// **'Beta-caroten (không tính giới hạn)'**
  String get vitABetaCarotene;

  /// Sửa dòng: nhãn ghi khối lượng beta-caroten (mg, µg), không phải µg RAE hay IU của vitamin A.
  ///
  /// In vi, this message translates to:
  /// **'Khối lượng beta-caroten (2 µg = 1 µg vitamin A)'**
  String get vitABetaCaroteneMass;

  /// Tên dạng do app xếp, khi nhãn không ghi chữ nêu dạng (Chi tiết sản phẩm, Chi tiết chất): vitamin A dạng retinol.
  ///
  /// In vi, this message translates to:
  /// **'Retinol'**
  String get formNameRetinol;

  /// Tên dạng do app xếp, khi nhãn không ghi chữ nêu dạng: vitamin A dạng beta-caroten.
  ///
  /// In vi, this message translates to:
  /// **'Beta-caroten'**
  String get formNameBetaCarotene;

  /// Tên dạng do app xếp, khi nhãn không ghi chữ nêu dạng: folate dạng axit folic.
  ///
  /// In vi, this message translates to:
  /// **'Axit folic'**
  String get formNameFolicAcid;

  /// Tên dạng do app xếp, khi nhãn không ghi chữ nêu dạng: folate tự nhiên, kể cả methylfolate.
  ///
  /// In vi, this message translates to:
  /// **'Folate tự nhiên, methylfolate'**
  String get formNameNaturalFolate;

  /// Sửa dòng thành phần: nút xác nhận trên thanh.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get confirmLineAction;

  /// Sửa dòng: lỗi lượng.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lượng lớn hơn 0.'**
  String get amountPositiveError;

  /// Sửa dòng: lỗi đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'Chọn đơn vị theo nhãn.'**
  String get unitRequiredError;

  /// Sửa dòng thành phần: chưa chọn chất.
  ///
  /// In vi, this message translates to:
  /// **'Chọn chất dinh dưỡng.'**
  String get nutrientRequiredError;

  /// Sửa dòng thành phần: chất khác chưa có tên.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên chất.'**
  String get freeNameRequiredError;

  /// Sửa dòng thành phần: lỗi đơn vị không hợp chất.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị này không phù hợp với chất đã chọn.'**
  String get unitIncompatibleError;

  /// Ghi bổ sung: tiêu đề bước chọn sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Ghi bổ sung'**
  String get doseLogTitle;

  /// Ghi lần uống: tiêu đề khi ghi mới.
  ///
  /// In vi, this message translates to:
  /// **'Ghi lần uống'**
  String get doseNewTitle;

  /// Ghi bổ sung: nhóm sản phẩm trong Kho.
  ///
  /// In vi, this message translates to:
  /// **'Chọn sản phẩm'**
  String get doseChooseProduct;

  /// Ghi bổ sung: Kho trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có sản phẩm nào trong Kho.'**
  String get doseNoProducts;

  /// Nút ghi nhanh 1 khẩu phần trên dòng sản phẩm ở màn Ghi bổ sung (supplement-quick-log).
  ///
  /// In vi, this message translates to:
  /// **'Ghi'**
  String get doseQuickLog;

  /// Nhãn trình đọc màn hình của nút ghi nhanh.
  ///
  /// In vi, this message translates to:
  /// **'Ghi {units} {countUnit} {name}'**
  String doseQuickLogSemantics(String units, String countUnit, String name);

  /// Ghi bổ sung: chọn ghi một lần.
  ///
  /// In vi, this message translates to:
  /// **'Ghi một lần (không lưu vào Kho)'**
  String get doseOneOffOption;

  /// Sửa lần uống: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lần uống'**
  String get doseEditTitle;

  /// Ghi một lần: ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên sản phẩm (tùy chọn)'**
  String get doseNameField;

  /// Ghi một lần: hướng dẫn.
  ///
  /// In vi, this message translates to:
  /// **'Nhập đúng lượng trong một lần dùng, theo nhãn. Để trống ô lượng thì bỏ chất đó.'**
  String get doseOneOffHint;

  /// Ghi một lần: ô lượng.
  ///
  /// In vi, this message translates to:
  /// **'Lượng'**
  String get doseAmountField;

  /// Ghi một lần: vitamin E tự nhiên.
  ///
  /// In vi, this message translates to:
  /// **'Dạng tự nhiên (d-alpha)'**
  String get doseVitENatural;

  /// Ghi một lần: vitamin E tổng hợp.
  ///
  /// In vi, this message translates to:
  /// **'Dạng tổng hợp (dl-alpha)'**
  String get doseVitESynthetic;

  /// Ghi một lần: vitamin A dạng có sẵn.
  ///
  /// In vi, this message translates to:
  /// **'Dạng có sẵn (retinol, retinyl)'**
  String get doseVitAPreformed;

  /// Ghi một lần: vitamin A beta-caroten.
  ///
  /// In vi, this message translates to:
  /// **'Tắt nếu nhãn ghi beta-caroten'**
  String get doseVitABetaHint;

  /// Ghi một lần: nút thêm chất.
  ///
  /// In vi, this message translates to:
  /// **'Thêm chất'**
  String get doseAddNutrient;

  /// Ghi một lần: chưa có chất.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ít nhất một chất.'**
  String get doseNoLines;

  /// Ghi nước: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Ghi nước'**
  String get waterLogTitle;

  /// Sửa lần uống nước: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lần uống nước'**
  String get waterEditTitle;

  /// Biểu mẫu ghi vào ngày đang xem không phải hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Đang ghi cho {day}/{month}'**
  String loggingForDay(int day, int month);

  /// Ghi nước: nhóm chọn nhanh; các ô chỉ ghi số nên đơn vị nằm ở tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nhanh (ml)'**
  String get waterQuickPick;

  /// Ghi nước: một lượng chọn nhanh.
  ///
  /// In vi, this message translates to:
  /// **'{ml} ml'**
  String waterPresetMl(int ml);

  /// Ghi nước: ô lượng khác.
  ///
  /// In vi, this message translates to:
  /// **'Số khác'**
  String get waterOtherAmount;

  /// Ghi nước: dòng giờ.
  ///
  /// In vi, this message translates to:
  /// **'Giờ'**
  String get waterTime;

  /// Ghi nước: lỗi lượng.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lượng nước từ 1 đến 5.000 ml.'**
  String get waterInvalid;

  /// Hôm nay, thẻ Nước: nút ghi nhanh một lượng.
  ///
  /// In vi, this message translates to:
  /// **'+{ml} ml'**
  String waterQuickAdd(int ml);

  /// Hôm nay, thẻ Nước: tên đọc của nút ghi nhanh.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {ml} mililit nước'**
  String waterQuickAddSemantics(int ml);

  /// Hôm nay, thẻ Nước: nút ghi một lượng khác.
  ///
  /// In vi, this message translates to:
  /// **'Khác…'**
  String get waterQuickOther;

  /// Hôm nay, thẻ Nước: thông báo nhỏ sau khi ghi nhanh (lượng vừa thêm, tổng của ngày).
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {ml} ml · tổng {total} ml'**
  String waterQuickAddedSnack(String ml, String total);

  /// Hôm nay, thẻ Nước: tiêu đề bảng nhập lượng khác.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nước'**
  String get waterAddSheetTitle;

  /// Hôm nay, thẻ Nước: nút ghi của bảng nhập lượng khác.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get waterAddSheetAction;

  /// Nút xóa một mục khỏi nhật ký.
  ///
  /// In vi, this message translates to:
  /// **'Xóa khỏi nhật ký'**
  String get removeFromDiary;

  /// Thêm buổi tập: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Thêm buổi tập'**
  String get workoutAddTitle;

  /// Sửa buổi tập: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Sửa buổi tập'**
  String get workoutEditTitle;

  /// Thêm buổi tập: ô tìm.
  ///
  /// In vi, this message translates to:
  /// **'Tìm hoạt động'**
  String get workoutSearch;

  /// Thêm buổi tập: bấm Lưu khi chưa chọn hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một hoạt động.'**
  String get workoutPickRequired;

  /// Thêm buổi tập: tìm không có kết quả.
  ///
  /// In vi, this message translates to:
  /// **'Không có hoạt động khớp.'**
  String get workoutNoMatch;

  /// Thêm buổi tập: ô thời lượng.
  ///
  /// In vi, this message translates to:
  /// **'Thời lượng'**
  String get workoutDuration;

  /// Thêm buổi tập: đuôi ô thời lượng.
  ///
  /// In vi, this message translates to:
  /// **'phút'**
  String get workoutMinutesSuffix;

  /// Thêm buổi tập: hoạt động đang chọn và calo (không hiện MET; rà soát UX 09/12/2026, U6).
  ///
  /// In vi, this message translates to:
  /// **'{name}: khoảng {kcal} kcal'**
  String workoutSummary(String name, int kcal);

  /// Thêm buổi tập: hoạt động đang chọn khi không có calo (chưa nhập thời lượng hoặc tắt hiện số calo); {met} là MET nói bằng lời thường.
  ///
  /// In vi, this message translates to:
  /// **'{name}: gắng sức gấp {met} lần lúc ngồi yên'**
  String workoutSummaryMet(String name, String met);

  /// Thêm, sửa buổi tập: người 18 tuổi và từ 60 tuổi, khi đang hiện calo app tự tính (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 8).
  ///
  /// In vi, this message translates to:
  /// **'Calo ước tính theo số liệu của người 19–59 tuổi.'**
  String get workoutAdultAgeNote;

  /// Sửa buổi tập: calo của hoạt động đang chọn (không hiện MET; rà soát UX 09/12/2026, U6).
  ///
  /// In vi, this message translates to:
  /// **'Khoảng {kcal} kcal'**
  String workoutEnergy(int kcal);

  /// Sửa buổi tập: khi không có calo; {met} là MET nói bằng lời thường.
  ///
  /// In vi, this message translates to:
  /// **'Gắng sức gấp {met} lần lúc ngồi yên'**
  String workoutMet(String met);

  /// Sửa buổi tập: dòng phụ của hoạt động đang chọn.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động'**
  String get workoutActivity;

  /// Danh sách hoạt động: nhóm ghi gần đây.
  ///
  /// In vi, this message translates to:
  /// **'Gần đây'**
  String get workoutRecent;

  /// Danh sách hoạt động: nhóm còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động khác'**
  String get workoutOthers;

  /// Danh sách hoạt động: nhóm hoạt động người dùng tự thêm (đặc tả custom-activity).
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động của bạn'**
  String get workoutMine;

  /// Dòng cuối nhóm hoạt động của bạn: mở biểu mẫu thêm hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Thêm hoạt động'**
  String get workoutAddActivity;

  /// Dòng phụ của dòng Thêm hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động chưa có trong danh sách'**
  String get workoutAddActivityHint;

  /// Màn tìm hoạt động, không có kết quả: nút thêm hoạt động mang chữ đang gõ.
  ///
  /// In vi, this message translates to:
  /// **'Thêm “{name}”'**
  String workoutAddNamed(String name);

  /// Nhãn trợ năng của nút ⋮ trên dòng hoạt động tự thêm.
  ///
  /// In vi, this message translates to:
  /// **'Việc khác với {name}'**
  String workoutActivityMenu(String name);

  /// Dòng phụ của hoạt động tự thêm không có số calo.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có số calo'**
  String get workoutNoKcal;

  /// Thêm buổi tập: hoạt động tự thêm đang chọn và calo theo số người dùng nhập.
  ///
  /// In vi, this message translates to:
  /// **'{name}: {kcal} kcal (số bạn nhập)'**
  String workoutSummaryCustom(String name, int kcal);

  /// Thêm buổi tập: hoạt động tự thêm đang chọn, không có số calo.
  ///
  /// In vi, this message translates to:
  /// **'{name}: chưa có số calo'**
  String workoutSummaryCustomNoKcal(String name);

  /// Sửa buổi tập: calo của hoạt động tự thêm.
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal (số bạn nhập)'**
  String workoutEnergyCustom(int kcal);

  /// Tiêu đề biểu mẫu thêm hoạt động tự thêm.
  ///
  /// In vi, this message translates to:
  /// **'Thêm hoạt động'**
  String get customActivityAddTitle;

  /// Tiêu đề biểu mẫu sửa hoạt động tự thêm.
  ///
  /// In vi, this message translates to:
  /// **'Sửa hoạt động'**
  String get customActivityEditTitle;

  /// Biểu mẫu hoạt động: nhãn ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên hoạt động'**
  String get customActivityName;

  /// Biểu mẫu hoạt động: lỗi tên trống.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên hoạt động'**
  String get customActivityNameRequired;

  /// Biểu mẫu hoạt động: lỗi tên trùng hoạt động của thư viện hay hoạt động tự thêm khác.
  ///
  /// In vi, this message translates to:
  /// **'Đã có hoạt động tên này'**
  String get customActivityNameTaken;

  /// Biểu mẫu hoạt động: tiêu đề nhóm chọn mức gắng sức.
  ///
  /// In vi, this message translates to:
  /// **'Mức gắng sức'**
  String get customActivityIntensity;

  /// Mức gắng sức nhẹ.
  ///
  /// In vi, this message translates to:
  /// **'Nhẹ'**
  String get customActivityLight;

  /// Dòng phụ của mức nhẹ.
  ///
  /// In vi, this message translates to:
  /// **'Không tính vào phút vận động'**
  String get customActivityLightHint;

  /// Mức gắng sức vừa.
  ///
  /// In vi, this message translates to:
  /// **'Vừa'**
  String get customActivityModerate;

  /// Dòng phụ của mức vừa.
  ///
  /// In vi, this message translates to:
  /// **'Tính vào phút vận động vừa'**
  String get customActivityModerateHint;

  /// Mức gắng sức mạnh.
  ///
  /// In vi, this message translates to:
  /// **'Mạnh'**
  String get customActivityVigorous;

  /// Dòng phụ của mức mạnh.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi phút tính bằng 2 phút vận động vừa'**
  String get customActivityVigorousHint;

  /// Biểu mẫu hoạt động: nhãn ô calo của 1 giờ.
  ///
  /// In vi, this message translates to:
  /// **'Calo của 1 giờ'**
  String get customActivityKcal;

  /// Hậu tố ô calo của 1 giờ.
  ///
  /// In vi, this message translates to:
  /// **'kcal'**
  String get customActivityKcalSuffix;

  /// Gợi ý dưới ô calo của 1 giờ.
  ///
  /// In vi, this message translates to:
  /// **'Không bắt buộc. Số bạn tự nhập, app không kiểm; để trống thì buổi tập không có số calo.'**
  String get customActivityKcalHelper;

  /// Biểu mẫu hoạt động: lỗi số calo.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số lớn hơn 0, tối đa 2.000'**
  String get customActivityKcalInvalid;

  /// Biểu mẫu hoạt động: công tắc tập tăng cơ.
  ///
  /// In vi, this message translates to:
  /// **'Tập tăng cơ'**
  String get customActivityStrength;

  /// Dòng phụ công tắc tập tăng cơ.
  ///
  /// In vi, this message translates to:
  /// **'Ngày có buổi tập này được đếm vào số ngày tập tăng cơ'**
  String get customActivityStrengthHint;

  /// Biểu mẫu hoạt động: công tắc dưới Tập tăng cơ (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 8).
  ///
  /// In vi, this message translates to:
  /// **'Có cả vận động liên tục'**
  String get customActivityAerobic;

  /// Biểu mẫu hoạt động: dòng phụ của công tắc.
  ///
  /// In vi, this message translates to:
  /// **'Như đi nhanh, đạp xe. Tắt thì không cộng vào phút vận động'**
  String get customActivityAerobicHint;

  /// Biểu mẫu hoạt động: dòng phụ của mức Vừa, Mạnh khi chỉ tập tăng cơ.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ tính ngày tập tăng cơ'**
  String get customActivityStrengthOnlyHint;

  /// Biểu mẫu sửa hoạt động: nút xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa hoạt động'**
  String get customActivityDelete;

  /// Buổi tập: giờ bắt đầu.
  ///
  /// In vi, this message translates to:
  /// **'Giờ'**
  String get workoutTime;

  /// Hồ sơ: tuổi trống hoặc sai.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tuổi từ {minAge} đến 120.'**
  String profileAgeInvalid(int minAge);

  /// Hồ sơ: tuổi nhỏ hơn tuổi tối thiểu.
  ///
  /// In vi, this message translates to:
  /// **'WholeWell hiện chỉ hỗ trợ từ {minAge} tuổi.'**
  String profileAgeTooYoung(int minAge);

  /// Hồ sơ: snack sau khi lưu.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu hồ sơ.'**
  String get profileSaved;

  /// Hồ sơ: thẻ mang thai, cho con bú.
  ///
  /// In vi, this message translates to:
  /// **'Nếu bạn mang thai hoặc cho con bú, bản này của WholeWell chưa hỗ trợ. Bạn có thể xuất dữ liệu ở Tôi → Quyền riêng tư.'**
  String get profilePregnancyNote;

  /// Nút xóa toàn bộ dữ liệu (Hồ sơ, Quyền riêng tư).
  ///
  /// In vi, this message translates to:
  /// **'Xóa toàn bộ dữ liệu'**
  String get wipeAllAction;

  /// Hộp thoại xóa toàn bộ dữ liệu: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Xóa toàn bộ dữ liệu?'**
  String get wipeTitle;

  /// Hộp thoại xóa toàn bộ dữ liệu: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Mọi dữ liệu trên máy này sẽ bị xóa và không lấy lại được, trừ khi bạn có bản sao lưu.'**
  String get wipeBody;

  /// Hộp thoại xóa dữ liệu hoặc rút đồng ý: dưới ô xóa bản trên Drive.
  ///
  /// In vi, this message translates to:
  /// **'Tệp sao lưu bạn đã xuất ra ngoài thì app không xóa được.'**
  String get wipeExportedFilesNote;

  /// Hộp thoại xóa toàn bộ dữ liệu: hướng dẫn gõ chữ xác nhận.
  ///
  /// In vi, this message translates to:
  /// **'Gõ {word} để xác nhận.'**
  String wipeTypeToConfirm(String word);

  /// Chữ phải gõ để xác nhận xóa toàn bộ dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'XÓA'**
  String get wipeConfirmWord;

  /// Hộp thoại xóa toàn bộ dữ liệu: nút xác nhận.
  ///
  /// In vi, this message translates to:
  /// **'Xóa toàn bộ'**
  String get wipeConfirmAction;

  /// Snack khi xóa toàn bộ dữ liệu lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xóa được dữ liệu. Thử lại'**
  String get wipeFailedSnack;

  /// Giờ trong ngày: giới thiệu.
  ///
  /// In vi, this message translates to:
  /// **'Dùng để tự chọn bữa ăn và gợi ý xếp lịch.'**
  String get dayTimesIntro;

  /// Giờ trong ngày: giờ thức.
  ///
  /// In vi, this message translates to:
  /// **'Thức dậy'**
  String get dayTimesWake;

  /// Giờ trong ngày: bữa sáng.
  ///
  /// In vi, this message translates to:
  /// **'Bữa sáng'**
  String get dayTimesBreakfast;

  /// Giờ trong ngày: bữa trưa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa trưa'**
  String get dayTimesLunch;

  /// Giờ trong ngày: bữa tối.
  ///
  /// In vi, this message translates to:
  /// **'Bữa tối'**
  String get dayTimesDinner;

  /// Giờ trong ngày: giờ ngủ.
  ///
  /// In vi, this message translates to:
  /// **'Đi ngủ'**
  String get dayTimesSleep;

  /// Giờ trong ngày: đã tắt cả 3 bữa chính.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt hết bữa chính — món mới mặc định vào Phụ.'**
  String get dayTimesAllMealsOff;

  /// Giờ trong ngày: nút lưu ở bước xác nhận lần đầu.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get dayTimesConfirmContinue;

  /// Giờ trong ngày: thông báo sau khi lưu.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu giờ trong ngày.'**
  String get dayTimesSaved;

  /// Nhắc giờ: giới thiệu.
  ///
  /// In vi, this message translates to:
  /// **'Nhận thông báo khi tới giờ uống bổ sung, uống nước, tập.'**
  String get remindersIntro;

  /// Nhắc giờ: lưu ý quyền riêng tư.
  ///
  /// In vi, this message translates to:
  /// **'• Thông báo nhắc uống bổ sung hiện tên sản phẩm và lượng đã đặt (ví dụ \"2 viên\"), cả trên màn hình khóa; không hiện tên chất hay hàm lượng.\n• Thông báo sắp hết hiện tên sản phẩm và số còn lại; thông báo tới tháng hết hạn hiện tên sản phẩm và tháng hết hạn.\n• Nhắc uống nước hiện giờ và lượng nước, cả trên màn hình khóa.\n• Nhắc tập hiện giờ, số hoạt động và tổng số phút, không hiện tên hoạt động.\n• Bấm \"Đã uống\" cần mở khóa máy trước khi ghi.'**
  String get remindersPrivacyNotes;

  /// Nhắc giờ: ô đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đồng ý bật thông báo nhắc giờ trên máy này'**
  String get remindersConsent;

  /// Nhắc giờ: nút bật lần đầu.
  ///
  /// In vi, this message translates to:
  /// **'Bật nhắc giờ'**
  String get remindersEnable;

  /// Nhắc giờ: công tắc bật, tắt.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo nhắc giờ'**
  String get remindersSwitch;

  /// Nhắc giờ: dòng phụ dưới công tắc nhắc giờ.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo hiện tên sản phẩm và lượng đã đặt, cả trên màn hình khóa. Bấm \"Đã uống\" cần mở khóa máy trước khi ghi.'**
  String get remindersSwitchHint;

  /// Nhắc giờ: tiêu đề nhóm công tắc nhắc uống.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ'**
  String get remindersGroupReminder;

  /// Nhắc giờ: tiêu đề nhóm các thông báo khác.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get remindersGroupOther;

  /// Nhắc giờ: máy chưa cho quyền.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có quyền gửi thông báo trên máy này.'**
  String get remindersNoPermission;

  /// Nhắc giờ: chưa được đặt báo thức chính xác.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa cho WholeWell nhắc đúng giờ. Khi app đã đóng, thông báo có thể trễ cả giờ, có khi tới lúc mở app mới hiện.'**
  String get remindersInexact;

  /// Màn Nhắc giờ và thẻ Nhắc giờ có thể trễ: nút mở cài đặt cho phép báo thức chính xác.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép nhắc đúng giờ'**
  String get remindersAllowExact;

  /// Quyền riêng tư: nhóm đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Đồng ý đã cho'**
  String get privacyConsentsHeader;

  /// Quyền riêng tư: đồng ý xử lý dữ liệu sức khỏe.
  ///
  /// In vi, this message translates to:
  /// **'Xử lý dữ liệu sức khỏe'**
  String get privacyHealthConsent;

  /// Quyền riêng tư: chưa có ngày đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thông tin'**
  String get privacyNoInfo;

  /// Quyền riêng tư: nút rút đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Rút đồng ý'**
  String get privacyWithdraw;

  /// Hộp thoại rút đồng ý: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Rút đồng ý?'**
  String get privacyWithdrawTitle;

  /// Hộp thoại rút đồng ý: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Rút đồng ý sẽ xóa mọi dữ liệu trên máy này. Nếu có bản sao lưu, bạn có thể khôi phục sau.'**
  String get privacyWithdrawBody;

  /// Quyền riêng tư: nhóm sao lưu đám mây.
  ///
  /// In vi, this message translates to:
  /// **'Sao lưu đám mây'**
  String get privacyCloudHeader;

  /// Quyền riêng tư: Drive đang bật.
  ///
  /// In vi, this message translates to:
  /// **'Google Drive: Đang bật ({account})'**
  String privacyDriveOn(String account);

  /// Quyền riêng tư: Drive đang bật mà chưa biết email.
  ///
  /// In vi, this message translates to:
  /// **'đã kết nối'**
  String get privacyDriveConnected;

  /// Quyền riêng tư: Drive chưa bật.
  ///
  /// In vi, this message translates to:
  /// **'Google Drive: chưa bật'**
  String get privacyDriveOff;

  /// Quyền riêng tư: nhóm tài liệu.
  ///
  /// In vi, this message translates to:
  /// **'Tài liệu'**
  String get privacyDocsHeader;

  /// Quyền riêng tư: nhóm dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu của bạn'**
  String get privacyDataHeader;

  /// Quyền riêng tư: nút và tiêu đề hộp thoại xuất dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Xuất dữ liệu'**
  String get privacyExport;

  /// Hộp thoại xuất dữ liệu: cảnh báo.
  ///
  /// In vi, this message translates to:
  /// **'Tệp này không được mã hóa. Ai có tệp đều đọc được.'**
  String get privacyExportBody;

  /// Hộp thoại xuất dữ liệu: nút tiếp tục.
  ///
  /// In vi, this message translates to:
  /// **'Xuất'**
  String get privacyExportContinue;

  /// Quyền riêng tư: xuất dữ liệu lỗi (hủy chọn chỗ lưu thì không báo).
  ///
  /// In vi, this message translates to:
  /// **'Chưa xuất được dữ liệu. Thử lại, hoặc chọn chỗ lưu khác.'**
  String get privacyExportFailed;

  /// Quyền riêng tư: xuất dữ liệu xong.
  ///
  /// In vi, this message translates to:
  /// **'Đã xuất dữ liệu JSON.'**
  String get privacyExported;

  /// Quyền riêng tư: dòng xuất nhật ký lỗi ra tệp chữ (đặc tả error-log-export).
  ///
  /// In vi, this message translates to:
  /// **'Xuất nhật ký lỗi'**
  String get privacyErrorLogExport;

  /// Quyền riêng tư: dòng phụ của Xuất nhật ký lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Tệp chữ để gửi khi app chạy sai. Không có dữ liệu sức khỏe.'**
  String get privacyErrorLogExportSubtitle;

  /// Quyền riêng tư: nhật ký lỗi trống, không mở hộp chọn tệp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lỗi nào được ghi.'**
  String get privacyErrorLogEmpty;

  /// Quyền riêng tư: lưu nhật ký lỗi xong.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu nhật ký lỗi.'**
  String get privacyErrorLogSaved;

  /// Quyền riêng tư: lưu nhật ký lỗi lỗi (hủy chọn chỗ lưu thì không báo).
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được nhật ký lỗi. Thử lại, hoặc chọn chỗ lưu khác.'**
  String get privacyErrorLogFailed;

  /// Nguồn số liệu: phiên bản gói dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản gói dữ liệu: {version}'**
  String sourcesPackVersion(String version);

  /// Nguồn số liệu: nhóm quy tắc lịch.
  ///
  /// In vi, this message translates to:
  /// **'Quy tắc lịch uống (NIH ODS)'**
  String get sourcesRulesHeader;

  /// Nguồn số liệu: nguồn và ngày tra của một quy tắc.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn: {title} · Tra ngày {date}'**
  String sourcesRuleSource(String title, String date);

  /// Nguồn số liệu: câu gốc của quy tắc.
  ///
  /// In vi, this message translates to:
  /// **'Trích: \"{quote}\"'**
  String sourcesQuote(String quote);

  /// Nguồn số liệu: nhóm mọi nguồn.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả nguồn chuẩn'**
  String get sourcesAllHeader;

  /// Nguồn số liệu: ngày tra, dưới đường dẫn.
  ///
  /// In vi, this message translates to:
  /// **'Tra ngày {date}'**
  String sourcesRetrievedDate(String date);

  /// Nguồn số liệu: chạm đường dẫn mà máy không mở được.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được trang này.'**
  String get sourcesLinkFailed;

  /// Nguồn số liệu: nhấn giữ đường dẫn để chép.
  ///
  /// In vi, this message translates to:
  /// **'Đã chép đường dẫn.'**
  String get sourcesLinkCopied;

  /// Chi tiết chất: tiêu đề khi chưa có dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết chất'**
  String get nutrientDetailTitle;

  /// Chi tiết chất: chưa có dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có dữ liệu cho chất này.'**
  String get nutrientNoData;

  /// Chi tiết chất: chọn xem ngày đang xem.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get nutrientModeToday;

  /// Chi tiết chất và mục vi chất ở Hôm nay: chọn xem trung bình 7 ngày.
  ///
  /// In vi, this message translates to:
  /// **'7 ngày'**
  String get nutrientMode7Days;

  /// Chi tiết chất: tổng trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'Tổng mọi nguồn: {amount} {unit}'**
  String nutrientTotal(String amount, String unit);

  /// Chi tiết chất: trung bình 7 ngày.
  ///
  /// In vi, this message translates to:
  /// **'Trung bình {days} ngày có ghi: {amount} {unit}/ngày'**
  String nutrientAverage(int days, String amount, String unit);

  /// Chi tiết chất: phần trăm so với mức khuyến nghị.
  ///
  /// In vi, this message translates to:
  /// **'{pct}% mức khuyến nghị {target}'**
  String nutrientPercentTarget(int pct, String target);

  /// Chi tiết chất, chế độ thận trọng: phần trăm so với mức tham chiếu.
  ///
  /// In vi, this message translates to:
  /// **'{pct}% mức tham chiếu {target}'**
  String nutrientPercentTargetCaution(int pct, String target);

  /// Chi tiết chất: phần trăm so với mức ước tính.
  ///
  /// In vi, this message translates to:
  /// **'{pct}% mức ước tính {target}'**
  String nutrientPercentEstimate(int pct, String target);

  /// Chi tiết chất, chế độ thận trọng: phần trăm so với mức ước tính.
  ///
  /// In vi, this message translates to:
  /// **'{pct}% mức tham chiếu {target} (ước tính)'**
  String nutrientPercentEstimateCaution(int pct, String target);

  /// Chi tiết chất: nhãn trợ năng của thanh tiến độ.
  ///
  /// In vi, this message translates to:
  /// **'{name}, {amount} trên {target} {unit}'**
  String nutrientProgressSemantics(String name, String amount, String target, String unit);

  /// Chi tiết chất: chất chỉ có mức ước tính.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đủ dữ liệu để đặt mức khuyến nghị chính thức; đây là mức ước tính.'**
  String get nutrientEstimateNote;

  /// Chi tiết chất (bo, vanadi): trong ngày có dòng chỉ ghi tên hợp chất.
  ///
  /// In vi, this message translates to:
  /// **'Có thành phần chỉ ghi tên hợp chất: app tính cả con số trên nhãn, lượng nguyên tố thật có thể thấp hơn.'**
  String get nutrientCompoundNameNote;

  /// Chi tiết chất: lượng từ thực phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Thực phẩm {amount} {unit}'**
  String nutrientFromFood(String amount, String unit);

  /// Chi tiết chất: lượng từ bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung {amount} {unit}'**
  String nutrientFromSupplement(String amount, String unit);

  /// Chi tiết chất: nhóm giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Tính vào giới hạn an toàn'**
  String get nutrientUlHeader;

  /// Chi tiết chất: lượng tính vào giới hạn trên giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'{amount} / {ul} {unit}'**
  String nutrientUlAmount(String amount, String ul, String unit);

  /// Chi tiết chất: nhãn vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Vượt giới hạn an toàn'**
  String get nutrientUlExceeded;

  /// Chi tiết chất: phạm vi giới hạn của vitamin A.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ tính retinol (bổ sung, thực phẩm tăng cường, nguồn động vật), không tính beta-caroten.'**
  String get nutrientUlScopeVitA;

  /// Chi tiết chất: phạm vi giới hạn của folate.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ tính axit folic (bổ sung, thực phẩm tăng cường), không tính folate tự nhiên.'**
  String get nutrientUlScopeFolate;

  /// Chi tiết chất: giới hạn tính mọi nguồn.
  ///
  /// In vi, this message translates to:
  /// **'Tính mọi nguồn (thực phẩm, tăng cường, bổ sung).'**
  String get nutrientUlScopeTotal;

  /// Chi tiết chất: giới hạn chỉ tính bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ tính bổ sung bạn ghi, không tính thức ăn.'**
  String get nutrientUlScopeSupplement;

  /// Chi tiết chất: giới hạn tính bổ sung và tăng cường.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ tính từ bổ sung và thực phẩm tăng cường.'**
  String get nutrientUlScopeSynthetic;

  /// Chi tiết chất: dưới phạm vi giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Thuốc chỉ được tính nếu bạn ghi thành phần của nó như một sản phẩm bổ sung.'**
  String get nutrientNoMedicines;

  /// Chi tiết chất: chất không có giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giới hạn an toàn được đặt cho chất này.'**
  String get nutrientNoUl;

  /// Chi tiết chất: lưu ý của sắt.
  ///
  /// In vi, this message translates to:
  /// **'Vitamin C hỗ trợ hấp thu sắt không heme (sắt từ nguồn thực vật).'**
  String get nutrientIronNote;

  /// Chi tiết chất: nhóm đóng góp trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đóng góp hôm nay'**
  String get nutrientContribHeader;

  /// Chi tiết chất: nhóm đóng góp khi ngày đang xem khác hôm nay (ngày ngắn: "hôm qua, 3/12", "21/11").
  ///
  /// In vi, this message translates to:
  /// **'Đóng góp {day}'**
  String nutrientContribHeaderDay(String day);

  /// Chi tiết chất: chưa có mục đóng góp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mục nào đóng góp {name} trong ngày này.'**
  String nutrientContribEmpty(String name);

  /// Chi tiết chất: mục tính vào giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'tính giới hạn'**
  String get nutrientCountsUl;

  /// Chi tiết chất: mục không tính vào giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'không tính giới hạn'**
  String get nutrientNotCountsUl;

  /// Chi tiết chất: lần uống không có tên.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung'**
  String get nutrientDoseDefaultName;

  /// Chi tiết chất: nguồn bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'bổ sung'**
  String get nutrientSourceSupplement;

  /// Chi tiết chất: dạng hợp chất.
  ///
  /// In vi, this message translates to:
  /// **'dạng {form}'**
  String nutrientForm(String form);

  /// Chi tiết chất: dạng chưa rõ.
  ///
  /// In vi, this message translates to:
  /// **'chưa rõ dạng'**
  String get nutrientFormUnknown;

  /// Chi tiết chất: lượng ghi trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'nhãn {amount} {unit}'**
  String nutrientLabelAmount(String amount, String unit);

  /// Chi tiết chất, nhóm đóng góp: số lần uống cùng sản phẩm trong ngày (later-batch-1, mục 2).
  ///
  /// In vi, this message translates to:
  /// **'{count} lần uống'**
  String nutrientGroupDoseCount(int count);

  /// Chi tiết chất, nhóm đóng góp: số lần ghi cùng món trong ngày (later-batch-1, mục 2).
  ///
  /// In vi, this message translates to:
  /// **'{count} lần ghi'**
  String nutrientGroupFoodCount(int count);

  /// Chi tiết chất, nhóm đóng góp: các lần có dạng khác nhau.
  ///
  /// In vi, this message translates to:
  /// **'nhiều dạng'**
  String get nutrientManyForms;

  /// Gợi ý của trình đọc màn hình khi chạm nhóm đóng góp (đọc sau "chạm hai lần để").
  ///
  /// In vi, this message translates to:
  /// **'xem từng lần'**
  String get nutrientGroupExpandHint;

  /// Chi tiết chất, 7 và 30 ngày: số ngày có món khi ít hơn số ngày có ghi (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 6).
  ///
  /// In vi, this message translates to:
  /// **'Có món ăn: {days} ngày.'**
  String nutrientFoodDays(int days);

  /// Chi tiết niacin: món thư viện chỉ có lượng niacin (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 4).
  ///
  /// In vi, this message translates to:
  /// **'Chưa gồm phần cơ thể tự tạo từ chất đạm, nên lượng thật có thể cao hơn.'**
  String get nutrientNiacinFoodNote;

  /// Chi tiết omega-3 ALA, omega-6 (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 4).
  ///
  /// In vi, this message translates to:
  /// **'Một số món chỉ có số gộp của nhóm axit béo này, nên lượng thật có thể thấp hơn.'**
  String get nutrientFattyAcidFoodNote;

  /// Chi tiết niacin, dưới phạm vi giới hạn (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 3).
  ///
  /// In vi, this message translates to:
  /// **'Món trong thư viện không tách phần niacin thêm vào, nên không được tính vào giới hạn.'**
  String get nutrientNiacinUlFoodNote;

  /// Chi tiết folate, dưới phạm vi giới hạn, khi trong ngày có viên ghi 5-MTHF theo µg (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 7).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn không ghi µg DFE, nên 5-MTHF được tính như axit folic.'**
  String get nutrientMethylfolateUlNote;

  /// Chi tiết chất của chất mà thư viện món hầu như không có số liệu (later-batch-1, mục 4). name viết thường.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện món ăn hầu như chưa có số liệu {name}, nên lượng từ món ăn có thể chưa được tính.'**
  String nutrientNoFoodDataNote(String name);

  /// Chi tiết chất: tên món và khẩu phần.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {portion}'**
  String nutrientFoodTitle(String name, String portion);

  /// Chi tiết chất: nguồn thực phẩm.
  ///
  /// In vi, this message translates to:
  /// **'thực phẩm'**
  String get nutrientSourceFood;

  /// Chi tiết chất: nguồn thực phẩm tăng cường.
  ///
  /// In vi, this message translates to:
  /// **'thực phẩm tăng cường'**
  String get nutrientSourceFortified;

  /// Chi tiết chất: nhóm biểu đồ 7 ngày.
  ///
  /// In vi, this message translates to:
  /// **'7 ngày qua'**
  String get nutrient7DaysHeader;

  /// Chi tiết chất: nhóm biểu đồ 7 ngày khi ngày đang xem khác hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'7 ngày đến {day}'**
  String nutrient7DaysHeaderDay(String day);

  /// Chi tiết chất: biểu đồ 7 ngày trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có dữ liệu trong 7 ngày qua.'**
  String get nutrient7DaysEmpty;

  /// Chi tiết chất: chú thích đường mức khuyến nghị.
  ///
  /// In vi, this message translates to:
  /// **'Mức khuyến nghị ({value} {unit})'**
  String nutrientTargetLegend(String value, String unit);

  /// Chi tiết chất, chế độ thận trọng: chú thích đường mức tham chiếu.
  ///
  /// In vi, this message translates to:
  /// **'Mức tham chiếu ({value} {unit})'**
  String nutrientTargetLegendCaution(String value, String unit);

  /// Chi tiết chất: chú thích đường giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Giới hạn an toàn ({value} {unit})'**
  String nutrientUlLegend(String value, String unit);

  /// Chi tiết chất: ngày dưới cột.
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}'**
  String nutrientDayLabel(int day, int month);

  /// Chi tiết chất: nhãn trợ năng của một cột khi giới hạn chỉ tính một phần nguồn.
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}: {amount} {unit}, tính vào giới hạn {limitAmount} {limitUnit}'**
  String nutrientDayUlSemantics(int day, int month, String amount, String unit, String limitAmount, String limitUnit);

  /// Chi tiết chất: chú thích phần cột 7 ngày được so với giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Phần tính vào giới hạn'**
  String get nutrientUlPartLegend;

  /// Chi tiết chất: nhãn trợ năng của một cột.
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}: {amount} {unit}'**
  String nutrientDaySemantics(int day, int month, String amount, String unit);

  /// Chi tiết chất: nhóm tham chiếu nữ.
  ///
  /// In vi, this message translates to:
  /// **'Mức tham chiếu cho nữ {age}.'**
  String nutrientGroupFemale(String age);

  /// Chi tiết chất: nhóm tham chiếu nam.
  ///
  /// In vi, this message translates to:
  /// **'Mức tham chiếu cho nam {age}.'**
  String nutrientGroupMale(String age);

  /// Chi tiết chất: nhóm tham chiếu không theo giới.
  ///
  /// In vi, this message translates to:
  /// **'Mức tham chiếu cho người lớn {age}.'**
  String nutrientGroupAdult(String age);

  /// Chi tiết chất: nhóm tuổi không có trần.
  ///
  /// In vi, this message translates to:
  /// **'từ {min} tuổi'**
  String nutrientAgeFrom(int min);

  /// Chi tiết chất: khoảng tuổi.
  ///
  /// In vi, this message translates to:
  /// **'{min}–{max} tuổi'**
  String nutrientAgeRange(int min, int max);

  /// Chi tiết chất: dòng mở Nguồn số liệu.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn số liệu'**
  String get nutrientSourcesLink;

  /// Màn chính: tab và tiêu đề Hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get homeTabToday;

  /// Màn chính: tab và tiêu đề Bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung'**
  String get homeTabSupplements;

  /// Màn chính: tab và tiêu đề Tôi.
  ///
  /// In vi, this message translates to:
  /// **'Tôi'**
  String get homeTabMe;

  /// Màn chính: nút mở bảng Ghi.
  ///
  /// In vi, this message translates to:
  /// **'Ghi'**
  String get homeLogAction;

  /// Nút đổi ngày: lùi một ngày.
  ///
  /// In vi, this message translates to:
  /// **'Ngày trước'**
  String get homePrevDay;

  /// Nút đổi ngày: tới một ngày.
  ///
  /// In vi, this message translates to:
  /// **'Ngày sau'**
  String get homeNextDay;

  /// Nút đổi ngày: nút » ở ngoài cùng bên phải khi đang xem ngày khác hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Về hôm nay'**
  String get homeBackToToday;

  /// Màn chính, Nhật ký: nút nổi khi đang xem ngày khác hôm nay, mở bảng Ghi cho ngày đó (thiết kế ux-ra-soat-21-12, mục C).
  ///
  /// In vi, this message translates to:
  /// **'Ghi bù'**
  String get homeBackfillAction;

  /// Nút đổi ngày: đang xem hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay, {day}/{month}'**
  String homeDayToday(int day, int month);

  /// Nút đổi ngày: đang xem hôm qua.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua, {day}/{month}'**
  String homeDayYesterday(int day, int month);

  /// Thanh chọn ngày khi chữ lớn không đủ chỗ cho ngày đầy đủ.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get homeDayTodayShort;

  /// Thanh chọn ngày khi chữ lớn không đủ chỗ cho ngày đầy đủ; nút chọn ngày ở Chi tiết chất.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get homeDayYesterdayShort;

  /// Thanh chọn ngày khi chữ lớn không đủ chỗ cho ngày đầy đủ; nút chọn ngày ở Chi tiết chất.
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}'**
  String homeDayOtherShort(int day, int month);

  /// Nút đổi ngày: ngày khác.
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}/{year}'**
  String homeDayOther(int day, int month, String year);

  /// Hôm nay: nhóm vi chất.
  ///
  /// In vi, this message translates to:
  /// **'Vi chất'**
  String get todayNutrientsHeader;

  /// Hôm nay, mục vi chất ở chế độ 7 ngày, khi số ngày có món ít hơn số ngày có ghi (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 6).
  ///
  /// In vi, this message translates to:
  /// **'Trung bình {count} ngày có ghi, {from}–{to}. Có món ăn: {foodDays} ngày.'**
  String todayNutrients7DaysInfoFood(int count, String from, String to, int foodDays);

  /// Hôm nay, mục vi chất ở chế độ 7 ngày: số ngày có ghi và khoảng 7 ngày kết thúc ở ngày đang xem (d/m) (đặc tả nutrients-7-day-view).
  ///
  /// In vi, this message translates to:
  /// **'Trung bình {count} ngày có ghi, {from}–{to}'**
  String todayNutrients7DaysInfo(int count, String from, String to);

  /// Hôm nay: lọc mọi vi chất.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get todayFilterAll;

  /// Hôm nay: lọc vi chất có bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Có bổ sung'**
  String get todayFilterWithSupplement;

  /// Hôm nay: lọc không ra vi chất nào.
  ///
  /// In vi, this message translates to:
  /// **'Không có vi chất nào thuộc mục lọc này.'**
  String get todayFilterEmpty;

  /// Hôm nay, cuối trang: nút mở màn Nguồn số liệu, cạnh câu lưu ý (rà mật độ 09/12/2026, D6).
  ///
  /// In vi, this message translates to:
  /// **'Nguồn số liệu'**
  String get todayDisclaimerSources;

  /// Hôm nay: dòng cuối màn.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ để tham khảo, không thay chẩn đoán hay tư vấn của bác sĩ.'**
  String get todayDisclaimer;

  /// Hôm nay: thẻ lần uống khi đã xong.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống hôm nay'**
  String get todayDosesDoneTitle;

  /// Hôm nay: thẻ lần uống khi đã xong.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tất các lần uống theo lịch hôm nay.'**
  String get todayDosesDoneBody;

  /// Hôm nay: giờ của lần uống kế tiếp.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống {time}'**
  String todayNextDoseAt(String time);

  /// Hôm nay: sản phẩm không còn trong danh mục.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm #{id}'**
  String todayProductFallback(int id);

  /// Hôm nay: ghi mọi sản phẩm cùng giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống cả {count}'**
  String todayTakeAll(int count);

  /// Hôm nay: ghi lần uống.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống'**
  String get todayTakeOne;

  /// Hôm nay: chưa tới khung giờ.
  ///
  /// In vi, this message translates to:
  /// **'Uống sớm?'**
  String get todayTakeEarly;

  /// Hôm nay, thẻ lần uống khi chưa tới giờ: nút ✕.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn tới giờ uống'**
  String get todayHideDoseTooltip;

  /// Hôm nay: thông báo ngắn sau khi bấm ✕ trên thẻ lần uống.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn thẻ tới {time}'**
  String todayDoseHidden(String time);

  /// Hôm nay: dòng nhắc tự tăng tuổi.
  ///
  /// In vi, this message translates to:
  /// **'Tuổi trong hồ sơ đã được cập nhật thành {age}.'**
  String todayAgeBumped(int age);

  /// Hôm nay: mở Hồ sơ từ dòng nhắc tuổi.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get todayAgeBumpedEdit;

  /// Hôm nay: đóng dòng nhắc tuổi.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get todayAgeBumpedClose;

  /// Thẻ Nước uống: nhãn trình đọc màn hình của dấu tích xanh khi nước đã uống đạt từ 90% mức tham chiếu.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống từ 90% mức tham chiếu'**
  String get todayWaterNearReferenceSemantics;

  /// Thẻ Nước uống: mức tham chiếu tổng nước theo giới và tuổi; chỉ tham khảo, không so (đặc tả water-reference).
  ///
  /// In vi, this message translates to:
  /// **'Tham chiếu {liters} L/ngày (cả thức ăn)'**
  String todayWaterReference(String liters);

  /// Bảng chuông: tiêu đề (đặc tả today-alerts-bell).
  ///
  /// In vi, this message translates to:
  /// **'Cảnh báo hôm nay'**
  String get todayAlertsTitle;

  /// Nhãn trợ năng nút − ở ô số lượng (màn Khẩu phần, Sửa món).
  ///
  /// In vi, this message translates to:
  /// **'Giảm số lượng'**
  String get foodPortionDecrease;

  /// Nhãn trợ năng nút + ở ô số lượng (màn Khẩu phần, Sửa món).
  ///
  /// In vi, this message translates to:
  /// **'Tăng số lượng'**
  String get foodPortionIncrease;

  /// Bảng chuông: nút ở góc trên bên phải, ghi đã đọc mọi cảnh báo và lưu ý (đặc tả alerts-mark-all-read).
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã đọc'**
  String get todayAlertsMarkAllRead;

  /// Nhãn trợ năng của nút Đánh dấu đã đọc trong bảng chuông.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã đọc mọi cảnh báo và lưu ý hôm nay'**
  String get todayAlertsMarkAllReadSemantics;

  /// Bảng chuông: tiêu đề phần chất vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Vượt giới hạn an toàn ({count})'**
  String todayAlertsUlSection(int count);

  /// Bảng chuông: phần chất vượt trống.
  ///
  /// In vi, this message translates to:
  /// **'Không có chất nào vượt giới hạn an toàn.'**
  String get todayAlertsUlEmpty;

  /// Bảng chuông: tiêu đề phần lưu ý lịch.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý lịch hôm nay ({count})'**
  String todayAlertsNoticeSection(int count);

  /// Nhãn trợ năng của chuông: mọi chất vượt và lưu ý đang có, cả đã đọc; unread là số trên huy hiệu.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh báo hôm nay: {ul} chất vượt giới hạn, {notices} lưu ý lịch, {unread, plural, =0{đã đọc hết} other{{unread} mục chưa đọc}}'**
  String todayAlertsBellSemantics(int ul, int notices, int unread);

  /// Hôm nay: thẻ nước.
  ///
  /// In vi, this message translates to:
  /// **'Nước uống'**
  String get todayWaterTitle;

  /// Hôm nay, thẻ Nước uống (gọn, dưới chữ Nước uống): tổng nước đã uống trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'{ml} ml'**
  String todayWaterTotal(String ml);

  /// Hôm nay, thẻ Nước uống (gọn, dưới chữ Nước uống): chưa ghi nước trong ngày đang xem.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi'**
  String get todayWaterNone;

  /// Hôm nay: nhóm năng lượng.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng'**
  String get todayEnergyHeader;

  /// Hôm nay: số kcal.
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal'**
  String todayKcal(int kcal);

  /// Hôm nay: chưa có số.
  ///
  /// In vi, this message translates to:
  /// **'—'**
  String get todayNoValue;

  /// Hôm nay: năng lượng tiêu hao khi tập.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu hao khi tập'**
  String get todayWorkoutBurn;

  /// Hôm nay, dưới vòng năng lượng: có buổi tập là hoạt động tự thêm để trống calo, cộng với buổi đã có số.
  ///
  /// In vi, this message translates to:
  /// **'Chưa gồm {count} buổi tập chưa có số calo.'**
  String todayWorkoutMissingKcal(int count);

  /// Hôm nay, dưới vòng năng lượng: có món chưa có số năng lượng, hoặc mới biết một phần.
  ///
  /// In vi, this message translates to:
  /// **'Có {count} món chưa rõ hết năng lượng, số thật có thể cao hơn.'**
  String todayMissingEnergy(int count);

  /// Hôm nay, phần Năng lượng đến từ: không đánh giá tỷ lệ vì thiếu số.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh giá tỷ lệ: {count} món chưa rõ hết đạm, béo, carb.'**
  String todayMacroNotRated(int count);

  /// Hôm nay: tiêu đề thanh chồng tỷ lệ năng lượng từ đạm, béo, carb.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng đến từ'**
  String get todayMacroHeader;

  /// Hôm nay: chưa ghi món.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi bữa ăn nào hôm nay.'**
  String get todayNoFood;

  /// Hôm nay: phần trăm năng lượng.
  ///
  /// In vi, this message translates to:
  /// **'{pct}%'**
  String todayPercent(int pct);

  /// Hôm nay: đa lượng trong khoảng.
  ///
  /// In vi, this message translates to:
  /// **'Trong khoảng'**
  String get todayMacroWithin;

  /// Hôm nay: đa lượng thấp hơn khoảng.
  ///
  /// In vi, this message translates to:
  /// **'Thấp hơn'**
  String get todayMacroBelow;

  /// Hôm nay: đa lượng cao hơn khoảng.
  ///
  /// In vi, this message translates to:
  /// **'Cao hơn'**
  String get todayMacroAbove;

  /// Hôm nay: khoảng khuyến nghị của đa lượng (cột Khuyến nghị).
  ///
  /// In vi, this message translates to:
  /// **'{min}–{max}%'**
  String todayMacroRangeShort(int min, int max);

  /// Hôm nay: khoảng khuyến nghị của đa lượng khi chữ lớn (dòng thứ hai).
  ///
  /// In vi, this message translates to:
  /// **'Khuyến nghị {min}–{max}%'**
  String todayMacroRangeLong(int min, int max);

  /// Hôm nay: tiêu đề cột khoảng khuyến nghị đạm, béo, carb.
  ///
  /// In vi, this message translates to:
  /// **'Khuyến nghị'**
  String get todayMacroRangeHeader;

  /// Hôm nay: nhãn trợ năng của thanh đa lượng.
  ///
  /// In vi, this message translates to:
  /// **'{name} {pct}, khoảng khuyến nghị {min} đến {max}%, {note}'**
  String todayMacroSemantics(String name, String pct, int min, int max, String note);

  /// Hôm nay: thẻ đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung'**
  String get todaySugarHeader;

  /// Hôm nay: tổng đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'{grams} g hôm nay'**
  String todaySugarTotal(String grams);

  /// Hôm nay: món chưa rõ đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Có {count} món chưa rõ hết đường bổ sung, số thật có thể cao hơn.'**
  String todaySugarUnknown(int count);

  /// Hôm nay: chú thích phần thực phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Thực phẩm'**
  String get todayLegendFood;

  /// Hôm nay: chú thích phần bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung'**
  String get todayLegendSupplement;

  /// Hôm nay: vi chất chỉ có mức ước tính.
  ///
  /// In vi, this message translates to:
  /// **'{name} · ước tính'**
  String todayNutrientEstimate(String name);

  /// Hôm nay: lượng so với mức.
  ///
  /// In vi, this message translates to:
  /// **'{amount}/{target} {unit} · {pct}%'**
  String todayNutrientValueTarget(String amount, String target, String unit, int pct);

  /// Hôm nay: lượng của vi chất không có mức.
  ///
  /// In vi, this message translates to:
  /// **'{amount} {unit}'**
  String todayNutrientValue(String amount, String unit);

  /// Nhãn đỏ sau tên chất vượt giới hạn an toàn trong danh sách vi chất ở Hôm nay
  ///
  /// In vi, this message translates to:
  /// **'Vượt'**
  String get todayNutrientOverTag;

  /// Dòng vi chất ở Hôm nay khi thư viện món hầu như không có số liệu chất này và tổng trong ngày bằng 0 (later-batch-1, mục 4).
  ///
  /// In vi, this message translates to:
  /// **'Chưa có số liệu từ món ăn'**
  String get todayNutrientNoFoodData;

  /// Hôm nay: nhãn trợ năng của dòng vi chất.
  ///
  /// In vi, this message translates to:
  /// **'{name}, {value}'**
  String todayNutrientSemantics(String name, String value);

  /// Hôm nay: phạm vi giới hạn chỉ bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'chỉ tính từ thuốc, thực phẩm bổ sung'**
  String get todayUlScopeSupplement;

  /// Bảng chuông: phần chất vượt trống trong ngày có món chưa tách axit folic, hoặc không đọc được thư viện món (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 3).
  ///
  /// In vi, this message translates to:
  /// **'Chưa thấy chất nào vượt giới hạn an toàn.'**
  String get todayAlertsUlEmptyPartial;

  /// Bảng chuông: số món mà thư viện không tách phần axit folic thêm vào (đặc tả kiem-toan-dinh-duong-quyet-dinh, mục 3).
  ///
  /// In vi, this message translates to:
  /// **'Chưa tính được axit folic thêm vào {count} món.'**
  String todayAlertsFolicAcidUnseparated(int count);

  /// Hôm nay: phạm vi giới hạn của niacin, vitamin E, axit folic (kể cả vitamin E tự nhiên trong viên).
  ///
  /// In vi, this message translates to:
  /// **'chỉ tính bổ sung và thực phẩm tăng cường'**
  String get todayUlScopeSynthetic;

  /// Hôm nay: dưới thẻ vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn.'**
  String get todayUlFooter;

  /// Màn trạng thái CSDL: chờ mở khóa máy.
  ///
  /// In vi, this message translates to:
  /// **'Mở khóa máy để xem dữ liệu.'**
  String get dataStatusWaitingForUnlock;

  /// Màn trạng thái CSDL: chưa đọc được khóa.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được khóa dữ liệu trên máy này.'**
  String get dataStatusKeyStuck;

  /// Màn trạng thái CSDL: không mở được CSDL.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được dữ liệu đã lưu trên máy.'**
  String get dataStatusCannotOpen;

  /// Màn trạng thái CSDL: bản cài hỏng.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được dữ liệu đã lưu trên máy. Hãy cài lại WholeWell từ cửa hàng ứng dụng.'**
  String get dataStatusInstallBroken;

  /// Màn trạng thái CSDL: CSDL mới hơn bản app.
  ///
  /// In vi, this message translates to:
  /// **'Cần cập nhật WholeWell. Dữ liệu của bạn vẫn còn nguyên trên máy. Hãy cập nhật app từ cửa hàng ứng dụng.'**
  String get dataStatusNeedsUpdate;

  /// Màn trạng thái CSDL: đầy bộ nhớ.
  ///
  /// In vi, this message translates to:
  /// **'Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ rồi mở lại.'**
  String get dataStatusLowStorage;

  /// Màn trạng thái CSDL: nền tảng chưa hỗ trợ.
  ///
  /// In vi, this message translates to:
  /// **'Bản này chưa chạy được trên thiết bị của bạn.'**
  String get dataStatusUnsupported;

  /// Màn trạng thái CSDL: nút và nút xác nhận xóa dữ liệu cũ.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu lại'**
  String get dataStatusStartOver;

  /// Màn trạng thái CSDL: tiêu đề hộp thoại xóa dữ liệu cũ.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu lại?'**
  String get dataStatusStartOverTitle;

  /// Màn trạng thái CSDL: hộp thoại xóa dữ liệu cũ (từ cần gõ là wipeConfirmWord).
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu cũ trên máy sẽ bị xóa. Gõ XÓA để xác nhận.'**
  String get dataStatusStartOverBody;

  /// Nút hoàn tác trên snack.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get undoAction;

  /// Nút đóng thẻ hoặc bảng đã đọc.
  ///
  /// In vi, this message translates to:
  /// **'Đã hiểu'**
  String get gotItAction;

  /// Nút chọn bữa: sáng.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get mealBreakfastShort;

  /// Nút chọn bữa: trưa.
  ///
  /// In vi, this message translates to:
  /// **'Trưa'**
  String get mealLunchShort;

  /// Nút chọn bữa: tối.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get mealDinnerShort;

  /// Nút chọn bữa: phụ.
  ///
  /// In vi, this message translates to:
  /// **'Phụ'**
  String get mealSnackShort;

  /// Tên bữa viết thường trong câu ("Bữa sáng có…").
  ///
  /// In vi, this message translates to:
  /// **'sáng'**
  String get mealInSentenceBreakfast;

  /// Tên bữa viết thường trong câu.
  ///
  /// In vi, this message translates to:
  /// **'trưa'**
  String get mealInSentenceLunch;

  /// Tên bữa viết thường trong câu.
  ///
  /// In vi, this message translates to:
  /// **'tối'**
  String get mealInSentenceDinner;

  /// Tên bữa viết thường trong câu.
  ///
  /// In vi, this message translates to:
  /// **'phụ'**
  String get mealInSentenceSnack;

  /// Nhãn nhỏ cho món công thức hoặc giá trị ước tính.
  ///
  /// In vi, this message translates to:
  /// **'ước tính'**
  String get estimateChip;

  /// Hôm nay: thẻ "Bạn có biết".
  ///
  /// In vi, this message translates to:
  /// **'Bạn có biết'**
  String get tipCardTitle;

  /// Hôm nay: thẻ "Bạn có biết", mở nguồn.
  ///
  /// In vi, this message translates to:
  /// **'Xem nguồn ›'**
  String get tipCardViewSource;

  /// Thanh tiến độ các bước thiết lập (trình đọc màn hình).
  ///
  /// In vi, this message translates to:
  /// **'Bước {current} trên {total}'**
  String stepProgress(int current, int total);

  /// Snack sau khi ghi nước.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {ml} ml nước'**
  String waterLoggedSnack(String ml);

  /// Ngày ngắn: hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'hôm nay, {day}/{month}'**
  String shortDayToday(int day, int month);

  /// Ngày ngắn: hôm qua.
  ///
  /// In vi, this message translates to:
  /// **'hôm qua, {day}/{month}'**
  String shortDayYesterday(int day, int month);

  /// Ngày ngắn: ngày khác.
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}'**
  String shortDayOther(int day, int month);

  /// Ngày ngắn: ngày của năm khác năm nay (rà tải 2 năm: không để 4/12/2024 trông như 4/12 năm nay).
  ///
  /// In vi, this message translates to:
  /// **'{day}/{month}/{year}'**
  String shortDayOtherYear(int day, int month, String year);

  /// Bảng Ghi: tiêu đề khi ngày đang xem không phải hôm nay (thiết kế ux-ra-soat-21-12, mục C).
  ///
  /// In vi, this message translates to:
  /// **'Ghi bù cho {day}'**
  String logSheetBackfillTitle(String day);

  /// Bảng Ghi: tiêu đề (ngày đang xem).
  ///
  /// In vi, this message translates to:
  /// **'Ghi cho {day}'**
  String logSheetTitle(String day);

  /// Vòng năng lượng (trình đọc màn hình).
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng {consumed} trên {target} kilocalo'**
  String energyGaugeLabel(int consumed, int target);

  /// Vòng năng lượng khi chưa có mục tiêu (trình đọc màn hình).
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng {consumed} kilocalo'**
  String energyGaugeLabelNoTarget(int consumed);

  /// Phản hồi ghi món: đường bổ sung quá giới hạn mỗi bữa.
  ///
  /// In vi, this message translates to:
  /// **'Bữa {meal} có {grams} g đường bổ sung, quá giới hạn {limit} g mỗi bữa.'**
  String feedbackSugarOverMeal(String meal, String grams, String limit);

  /// Bảng cảnh báo sau khi ghi: kho đã hết.
  ///
  /// In vi, this message translates to:
  /// **'Kho đã hết'**
  String get feedbackStockOut;

  /// Bảng cảnh báo sau khi ghi: hoàn tác.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác lần ghi'**
  String get feedbackUndoLog;

  /// Bảng sau khi ghi: tiêu đề khi có chất mới vượt giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Vừa vượt giới hạn an toàn'**
  String get feedbackUlSheetTitle;

  /// Bảng sau khi ghi: thẻ của cờ trung bình nhiều ngày (không có cờ trong ngày cùng chất).
  ///
  /// In vi, this message translates to:
  /// **'Tính theo trung bình {days} ngày qua'**
  String feedbackUlAverageOnly(int days);

  /// Bảng sau khi ghi: dòng thêm khi trung bình nhiều ngày (từ 2 ngày) cũng vượt.
  ///
  /// In vi, this message translates to:
  /// **'Trung bình {days} ngày qua cũng vượt: {amount}'**
  String feedbackUlAverageAlso(int days, String amount);

  /// Hồ sơ cơ thể: nhóm giới tính.
  ///
  /// In vi, this message translates to:
  /// **'Giới tính sinh học'**
  String get bodySexTitle;

  /// Giới tính: nam.
  ///
  /// In vi, this message translates to:
  /// **'Nam'**
  String get sexMale;

  /// Giới tính: nữ.
  ///
  /// In vi, this message translates to:
  /// **'Nữ'**
  String get sexFemale;

  /// Hồ sơ cơ thể: ô chiều cao.
  ///
  /// In vi, this message translates to:
  /// **'Chiều cao'**
  String get bodyHeight;

  /// Hồ sơ cơ thể: ô cân nặng.
  ///
  /// In vi, this message translates to:
  /// **'Cân nặng'**
  String get bodyWeight;

  /// Hồ sơ cơ thể: ô mức vận động.
  ///
  /// In vi, this message translates to:
  /// **'Mức vận động'**
  String get bodyActivityLevel;

  /// Hồ sơ cơ thể: mô tả mức vận động thấp nhất.
  ///
  /// In vi, this message translates to:
  /// **'Dưới {minutes} phút vận động vừa mỗi ngày'**
  String bodyActivityBelow(int minutes);

  /// Hồ sơ cơ thể: mô tả mức vận động giữa.
  ///
  /// In vi, this message translates to:
  /// **'{from}–{to} phút vận động vừa mỗi ngày'**
  String bodyActivityRange(int from, int to);

  /// Hồ sơ cơ thể: mô tả mức vận động cao nhất.
  ///
  /// In vi, this message translates to:
  /// **'Từ {minutes} phút vận động vừa mỗi ngày'**
  String bodyActivityFrom(int minutes);

  /// Hồ sơ cơ thể: câu chung dưới bốn mức vận động.
  ///
  /// In vi, this message translates to:
  /// **'Phút vận động mạnh tính gấp đôi. Đây là cách ước lượng của WholeWell.'**
  String get bodyActivityNote;

  /// Hồ sơ cơ thể: chiều cao không hợp lệ.
  ///
  /// In vi, this message translates to:
  /// **'Nhập chiều cao hợp lệ (1–300 cm).'**
  String get bodyHeightInvalid;

  /// Hồ sơ cơ thể: chiều cao ngoài khoảng thường gặp.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại chiều cao.'**
  String get bodyHeightCheck;

  /// Hồ sơ cơ thể: cân nặng không hợp lệ.
  ///
  /// In vi, this message translates to:
  /// **'Nhập cân nặng hợp lệ (1–300 kg).'**
  String get bodyWeightInvalid;

  /// Hồ sơ cơ thể: cân nặng ngoài khoảng thường gặp.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra lại cân nặng.'**
  String get bodyWeightCheck;

  /// Hồ sơ: mức vận động gợi ý từ buổi tập 7 ngày tới hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý từ 7 ngày qua ({count} buổi, trung bình {minutes} phút vận động vừa mỗi ngày): {level}.'**
  String bodySuggestedLevel(int count, int minutes, String level);

  /// Mức vận động.
  ///
  /// In vi, this message translates to:
  /// **'Ít vận động'**
  String get activityInactive;

  /// Mức vận động.
  ///
  /// In vi, this message translates to:
  /// **'Vận động nhẹ'**
  String get activityLowActive;

  /// Mức vận động.
  ///
  /// In vi, this message translates to:
  /// **'Vận động vừa'**
  String get activityActive;

  /// Mức vận động.
  ///
  /// In vi, this message translates to:
  /// **'Vận động nhiều'**
  String get activityVeryActive;

  /// Đa lượng: đạm.
  ///
  /// In vi, this message translates to:
  /// **'Đạm'**
  String get macroProtein;

  /// Đa lượng: béo.
  ///
  /// In vi, this message translates to:
  /// **'Béo'**
  String get macroFat;

  /// Thẻ Năng lượng: phần năng lượng của cồn trong rượu, bia (không gồm carb, đạm của rượu, bia).
  ///
  /// In vi, this message translates to:
  /// **'Cồn'**
  String get macroAlcohol;

  /// Đa lượng: carb (carbohydrate).
  ///
  /// In vi, this message translates to:
  /// **'Carb'**
  String get macroCarbohydrate;

  /// Dòng nhắc chung của chế độ thận trọng.
  ///
  /// In vi, this message translates to:
  /// **'Các mức trong app dành cho người khỏe mạnh. Với tình trạng của bạn, mức phù hợp có thể khác; hãy hỏi bác sĩ.'**
  String get cautionBanner;

  /// Vòng năng lượng ở Hôm nay: dưới số đã nạp, mục tiêu ghi cạnh vòng.
  ///
  /// In vi, this message translates to:
  /// **'kcal đã nạp'**
  String get energyConsumedUnit;

  /// Tên mục tiêu calo.
  ///
  /// In vi, this message translates to:
  /// **'Mục tiêu calo'**
  String get calorieGoalLabel;

  /// Tên mục tiêu calo ở chế độ thận trọng.
  ///
  /// In vi, this message translates to:
  /// **'Mức calo tham chiếu'**
  String get calorieGoalLabelCaution;

  /// Giải thích mục tiêu calo.
  ///
  /// In vi, this message translates to:
  /// **'Mục tiêu là mức giữ cân, đã tính mức vận động trong hồ sơ.'**
  String get calorieGoalExplainer;

  /// Giải thích mục tiêu calo (thận trọng).
  ///
  /// In vi, this message translates to:
  /// **'Mức calo tham chiếu là mức giữ cân, đã tính mức vận động trong hồ sơ.'**
  String get calorieGoalExplainerCaution;

  /// Hôm nay: lọc chất dưới mức.
  ///
  /// In vi, this message translates to:
  /// **'Dưới mức khuyến nghị'**
  String get underTargetFilter;

  /// Hôm nay: lọc chất dưới mức (thận trọng).
  ///
  /// In vi, this message translates to:
  /// **'Dưới mức tham chiếu'**
  String get underTargetFilterCaution;

  /// Không có mục tiêu calo cho tuổi 18.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mục tiêu calo cho người 18 tuổi.'**
  String get under19NoCalorieGoal;

  /// Không có mục tiêu calo cho tuổi 18 (thận trọng).
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mức calo tham chiếu cho người 18 tuổi.'**
  String get under19NoCalorieGoalCaution;

  /// Lý do chưa tính: thiếu tuần thai.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tuần thai để tính mục tiêu calo.'**
  String get reasonMissingGestationWeek;

  /// Lý do chưa tính: thiếu tuần thai (thận trọng).
  ///
  /// In vi, this message translates to:
  /// **'Nhập tuần thai để tính mức calo tham chiếu.'**
  String get reasonMissingGestationWeekCaution;

  /// Lý do chưa tính: thiếu BMI trước khi mang thai.
  ///
  /// In vi, this message translates to:
  /// **'Chọn cân nặng trước khi mang thai (thiếu cân, bình thường…) để tính mục tiêu calo.'**
  String get reasonMissingPrePregnancyBmi;

  /// Lý do chưa tính: thiếu BMI trước khi mang thai (thận trọng).
  ///
  /// In vi, this message translates to:
  /// **'Chọn cân nặng trước khi mang thai (thiếu cân, bình thường…) để tính mức calo tham chiếu.'**
  String get reasonMissingPrePregnancyBmiCaution;

  /// Lý do chưa tính: tuổi chưa hỗ trợ.
  ///
  /// In vi, this message translates to:
  /// **'App dành cho người từ 18 tuổi.'**
  String get reasonAgeUnsupported;

  /// Lý do chưa tính: hoạt động lạ.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động không có trong danh sách.'**
  String get reasonUnknownActivity;

  /// Lý do chưa tính: thiếu hệ số beta-caroten.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hệ số beta-caroten trong thức ăn.'**
  String get reasonMissingFoodBetaCaroteneFactor;

  /// Lý do chưa tính: thiếu tỷ lệ este vitamin E.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tỷ lệ tocopherol của este vitamin E.'**
  String get reasonMissingEsterRatio;

  /// Lý do chưa tính: thiếu tỷ lệ nguyên tố.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tỷ lệ nguyên tố của hợp chất.'**
  String get reasonMissingCompoundRatio;

  /// Lý do chưa tính: chất chưa có trong gói.
  ///
  /// In vi, this message translates to:
  /// **'Chất này chưa có trong gói dữ liệu tham chiếu.'**
  String get reasonMissingNutrientInPack;

  /// Lý do chưa đánh giá tỷ lệ: có món thiếu số.
  ///
  /// In vi, this message translates to:
  /// **'Có món chưa rõ hết đạm, béo, carb.'**
  String get reasonIncompleteMacroData;

  /// Thẻ Năng lượng: ngày chỉ có món không có đạm, béo, carb (vd. nước lọc, rượu mạnh) nên không so với khoảng khuyến nghị.
  ///
  /// In vi, this message translates to:
  /// **'Món đã ghi không có đạm, béo, carb.'**
  String get reasonNoMacroEnergy;

  /// Lý do chưa tính: hoạt động tự thêm để trống số calo.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động tự thêm chưa có số calo.'**
  String get reasonCustomActivityNoKcal;

  /// Đơn vị đếm: viên nén.
  ///
  /// In vi, this message translates to:
  /// **'viên'**
  String get countUnitTablet;

  /// Đơn vị đếm: viên nang.
  ///
  /// In vi, this message translates to:
  /// **'viên nang'**
  String get countUnitCapsule;

  /// Đơn vị đếm: viên nang mềm.
  ///
  /// In vi, this message translates to:
  /// **'viên nang mềm'**
  String get countUnitSoftgel;

  /// Đơn vị đếm: gói.
  ///
  /// In vi, this message translates to:
  /// **'gói'**
  String get countUnitSachet;

  /// Đơn vị đếm: giọt.
  ///
  /// In vi, this message translates to:
  /// **'giọt'**
  String get countUnitDrop;

  /// Bảng Ghi: ô món ăn.
  ///
  /// In vi, this message translates to:
  /// **'Món ăn'**
  String get logSheetFood;

  /// Bảng Ghi: ô bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung'**
  String get logSheetSupplement;

  /// Bảng Ghi: ô nước.
  ///
  /// In vi, this message translates to:
  /// **'Nước'**
  String get logSheetWater;

  /// Bảng Ghi: ô buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập'**
  String get logSheetWorkout;

  /// Thêm sản phẩm: khung quét mã vạch khi người dùng từ chối quyền máy ảnh.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có quyền máy ảnh.'**
  String get scanLiveCameraDenied;

  /// Thêm sản phẩm: khung quét mã vạch khi máy ảnh không chạy (máy không hỗ trợ hoặc lỗi).
  ///
  /// In vi, this message translates to:
  /// **'Không mở được máy ảnh để quét mã vạch. Bạn vẫn có thể chọn ảnh từ thư viện hoặc nhập tay.'**
  String get scanLiveCameraUnavailable;

  /// Vòng năng lượng: phần nạp hơn mục tiêu calo.
  ///
  /// In vi, this message translates to:
  /// **'Hơn mục tiêu {kcal} kcal'**
  String energyOverTarget(int kcal);

  /// Vòng năng lượng, trình đọc màn hình: vượt mục tiêu.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng {consumed} trên {target} kilocalo, hơn mục tiêu {over} kilocalo'**
  String energyGaugeLabelOver(int consumed, int target, int over);

  /// Thẻ Năng lượng: dòng tóm tắt khi đạm, béo, carb đều trong khoảng; chạm mở hoặc thu bảng (đặc tả today-compact, phần 3).
  ///
  /// In vi, this message translates to:
  /// **'Trong khoảng khuyến nghị'**
  String get todayMacroAllWithin;

  /// Như todayMacroAllWithin ở ngày có phần Cồn: nêu rõ ba chất được xét, vì cồn không có mức khuyến nghị.
  ///
  /// In vi, this message translates to:
  /// **'Đạm, béo, carb trong khoảng khuyến nghị'**
  String get todayMacroAllWithinAlcohol;

  /// Thẻ Năng lượng, trình đọc màn hình: nút tóm tắt khi đạm, béo, carb đều trong khoảng.
  ///
  /// In vi, this message translates to:
  /// **'Đạm {protein}%, béo {fat}%, carb {carb}%, cả ba trong khoảng khuyến nghị'**
  String todayMacroAllWithinSemantics(int protein, int fat, int carb);

  /// Thẻ Năng lượng: một mục của hàng chú thích khi bảng thu gọn, vd. Đạm 13%.
  ///
  /// In vi, this message translates to:
  /// **'{name} {pct}%'**
  String todayMacroLegendItem(String name, int pct);

  /// Hôm nay, trình đọc màn hình: thanh chồng tỷ lệ năng lượng; ngày không có cồn thì không đọc phần cồn.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng đến từ: đạm {protein}%, béo {fat}%, carb {carb}%{alcohol, plural, =0{} other{, cồn {alcohol}%}}'**
  String todayMacroBarSemantics(int protein, int fat, int carb, int alcohol);

  /// Hôm nay: dòng gom các bữa vượt giới hạn đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Vượt {max} g mỗi bữa: {meals}'**
  String todaySugarMealsOver(String max, String meals);

  /// Hôm nay: một bữa trong dòng gom đường bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'bữa {meal} {grams} g'**
  String todaySugarMealItem(String meal, String grams);

  /// Tên chất đường bổ sung trong thành phần sản phẩm bổ sung (không thuộc gói dữ liệu).
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung'**
  String get addedSugarName;

  /// Thẻ vượt giới hạn: lượng đã nạp (đỏ, lớn).
  ///
  /// In vi, this message translates to:
  /// **'{amount} {unit}'**
  String todayUlAmount(String amount, String unit);

  /// Khung cảnh báo hôm nay: nối phạm vi giới hạn (vd. chỉ tính từ thuốc, thực phẩm bổ sung) vào dòng thứ hai.
  ///
  /// In vi, this message translates to:
  /// **' · {scope}'**
  String todayUlScopeAppend(String scope);

  /// Thẻ vượt giới hạn: nút mở Chi tiết chất.
  ///
  /// In vi, this message translates to:
  /// **'Xem chi tiết'**
  String get todayUlSeeDetail;

  /// Một chất vượt giới hạn an toàn (mọi chỗ): phần đầu dòng giới hạn, trước phần vượt.
  ///
  /// In vi, this message translates to:
  /// **'Giới hạn {ul} {unit}/ngày · '**
  String ulLimitPart(String ul, String unit);

  /// Một chất vượt giới hạn an toàn (mọi chỗ): phần vượt của dòng giới hạn (đỏ).
  ///
  /// In vi, this message translates to:
  /// **'vượt {excess} {unit} ({pct}%)'**
  String ulExcessPart(String excess, String unit, int pct);

  /// Nhãn trợ năng của một chất vượt giới hạn an toàn; lượng, giới hạn, mức vượt đã kèm đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'{name}, {amount}, giới hạn {limit} mỗi ngày, vượt {excess}, {pct}%'**
  String ulRowSemantics(String name, String amount, String limit, String excess, int pct);

  /// Khung vượt giới hạn ở Lần uống hôm nay: việc chạm một chất làm (cuối nhãn trợ năng).
  ///
  /// In vi, this message translates to:
  /// **'Xem cảnh báo lịch'**
  String get ulOpenScheduleWarning;

  /// Hôm nay: tỷ lệ năng lượng khi xem ngày khác, chưa ghi món.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi bữa ăn nào.'**
  String get todayNoFoodDay;

  /// Hôm nay: tổng đường bổ sung khi xem ngày khác hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'{grams} g'**
  String todaySugarTotalDay(String grams);

  /// Hôm nay: lọc vi chất vượt giới hạn an toàn trong ngày đang xem.
  ///
  /// In vi, this message translates to:
  /// **'Vượt giới hạn an toàn'**
  String get todayFilterOverLimit;

  /// Cảnh báo vượt giới hạn: lượng từ bổ sung và từ món ăn (đặc tả alerts-improve-1, mục A).
  ///
  /// In vi, this message translates to:
  /// **'Từ bổ sung {supplement} {unit} · từ món ăn {other} {unit}'**
  String todayUlSplit(String supplement, String other, String unit);

  /// Cảnh báo vượt giới hạn: chất chỉ tính dạng tổng hợp, lượng từ bổ sung và từ thực phẩm tăng cường.
  ///
  /// In vi, this message translates to:
  /// **'Từ bổ sung {supplement} {unit} · từ thực phẩm tăng cường {other} {unit}'**
  String todayUlSplitFortified(String supplement, String other, String unit);

  /// Cảnh báo vượt giới hạn: cả lượng đến từ món ăn.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả từ món ăn'**
  String get todayUlAllFood;

  /// Cảnh báo vượt giới hạn: chất chỉ tính dạng tổng hợp, cả lượng đến từ thực phẩm tăng cường.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả từ thực phẩm tăng cường'**
  String get todayUlAllFortified;

  /// Cảnh báo vượt giới hạn: cả lượng đến từ bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả từ bổ sung'**
  String get todayUlAllSupplement;

  /// Cảnh báo vượt giới hạn: câu thay câu khuyên về bổ sung khi không có phần từ bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa.'**
  String get todayUlFoodAdvice;

  /// Ghi bổ sung: khung báo trước trên nút Lưu (đặc tả alerts-improve-1, mục B).
  ///
  /// In vi, this message translates to:
  /// **'Sau lần này sẽ vượt giới hạn an toàn:'**
  String get dosePreviewTitle;

  /// Lưu ý lịch: sản phẩm (nối bằng ' + ') và giờ của một lần liên quan; các lần nối bằng '; ' (mục C).
  ///
  /// In vi, this message translates to:
  /// **'{products} lúc {time}'**
  String scheduleNoticeOccurrence(String products, String time);

  /// Lưu ý lịch: tên thay cho sản phẩm không còn trong kho.
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm đã xóa'**
  String get scheduleNoticeDeletedProduct;

  /// Hôm nay, lưu ý lịch: mở đủ các mục.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm {count} lưu ý'**
  String scheduleNoteShowMore(int count);

  /// Hôm nay, lưu ý lịch: về một mục.
  ///
  /// In vi, this message translates to:
  /// **'Thu gọn'**
  String get scheduleNoteShowLess;

  /// Hôm nay, thẻ lần uống kế tiếp: nhãn trợ năng của hàng đầu (chạm mở Lần uống hôm nay; đặc tả next-dose-card).
  ///
  /// In vi, this message translates to:
  /// **'Lần uống {time}, {products}. Xem tất cả lần uống hôm nay'**
  String todayNextDoseSemantics(String time, String products);

  /// Nhật ký, xếp theo giờ: không có mục nào theo bộ lọc.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi gì trong ngày này.'**
  String get diaryTimelineEmpty;

  /// Nhật ký: nhãn nút xếp khi đang theo bữa (đặc tả diary-sort).
  ///
  /// In vi, this message translates to:
  /// **'Đang xếp theo bữa. Chạm để xếp theo giờ'**
  String get diarySortTimeOff;

  /// Nhật ký: nhãn nút xếp khi đang theo giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đang xếp theo giờ. Chạm để xếp theo bữa'**
  String get diarySortTimeOn;

  /// Thêm sản phẩm: bỏ mã vừa quét (không có trong dữ liệu) để quét mã khác (đặc tả ui-batch-3, mục A).
  ///
  /// In vi, this message translates to:
  /// **'Quét mã khác'**
  String get scanRescan;

  /// Tôi → Hiển thị: chọn đơn vị hiện vitamin D (mục C).
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị vitamin D'**
  String get meVitaminDUnit;

  /// Tôi → Hiển thị: vitamin D theo microgam.
  ///
  /// In vi, this message translates to:
  /// **'µg'**
  String get meVitaminDUnitUg;

  /// Tôi → Hiển thị: vitamin D theo IU (1 IU = 0,025 mcg).
  ///
  /// In vi, this message translates to:
  /// **'IU'**
  String get meVitaminDUnitIu;

  /// Tôi → Hiển thị: chọn bên đặt nút tròn ghi món, thêm sản phẩm (chủ dự án duyệt 11/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Nút ghi'**
  String get displayFabSide;

  /// Tôi → Hiển thị: nút tròn bên trái.
  ///
  /// In vi, this message translates to:
  /// **'Bên trái'**
  String get displayFabLeft;

  /// Tôi → Hiển thị: nút tròn bên phải (mặc định).
  ///
  /// In vi, this message translates to:
  /// **'Bên phải'**
  String get displayFabRight;

  /// Thêm sản phẩm, thẻ kết quả: mã vừa quét không có trong sản phẩm đã lưu và thư viện nhãn (đặc tả scan-screen-layout).
  ///
  /// In vi, this message translates to:
  /// **'Mã {barcode} chưa có trong thư viện nhãn.'**
  String scanNotInLibraryCode(String barcode);

  /// Thêm sản phẩm, thẻ kết quả: dòng phụ khi mã không có.
  ///
  /// In vi, this message translates to:
  /// **'Hãy chụp bảng thành phần hoặc nhập tay.'**
  String get scanNotInLibraryHint;

  /// Thêm sản phẩm: tiêu đề danh sách các cách thêm khác (tìm theo tên, chụp ảnh, chọn ảnh, nhập tay).
  ///
  /// In vi, this message translates to:
  /// **'Cách khác'**
  String get scanOtherWays;

  /// Dòng cần kiểm: số kiểu 1.000 có hai cách đọc.
  ///
  /// In vi, this message translates to:
  /// **'Dấu chấm hoặc phẩy trong số này có thể là hàng nghìn hoặc phần thập phân. Bấm Sửa để so với nhãn.'**
  String get reviewAmbiguousNumber;

  /// Dòng cần kiểm: số có số 0 đầu hay bắt đầu bằng dấu chấm, OCR có thể mất dấu thập phân.
  ///
  /// In vi, this message translates to:
  /// **'Số này có thể thiếu dấu thập phân (vd. 05 là 0,5). Bấm Sửa để so với nhãn.'**
  String get reviewLostDecimal;

  /// Dòng cần kiểm: hàng trên nhãn có nhiều chất hay nhiều số (thiết kế label-reading-accuracy).
  ///
  /// In vi, this message translates to:
  /// **'Hàng này trên nhãn có nhiều chất, app chưa chắc số nào của chất nào. Bấm Sửa và nhập theo nhãn.'**
  String get reviewRowUnclear;

  /// Dòng cần kiểm: lượng đọc được lệch hẳn lượng mà % in trên nhãn ngụ ý (thiết kế label-reading-accuracy).
  ///
  /// In vi, this message translates to:
  /// **'Số này chưa khớp với % in trên nhãn ({percent}%): theo đó khoảng {amount} {unit}. Bấm Sửa để so với nhãn.'**
  String reviewPercentMismatch(String percent, String amount, String unit);

  /// Dòng cần kiểm: lượng đã chọn theo cách đọc khớp với % in trên nhãn (thiết kế label-reading-accuracy).
  ///
  /// In vi, this message translates to:
  /// **'Số này đọc theo % in trên nhãn ({percent}%): {amount} {unit}. Bấm Sửa nếu khác nhãn.'**
  String reviewReadByPercent(String percent, String amount, String unit);

  /// Sửa dòng: lượng đã chọn theo cách đọc khớp với % in trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Số này đọc theo % in trên nhãn ({percent}%): {amount} {unit}. So với nhãn rồi bấm Xác nhận.'**
  String editLineReadByPercent(String percent, String amount, String unit);

  /// Sửa dòng: lượng lệch hẳn lượng mà % in trên nhãn ngụ ý.
  ///
  /// In vi, this message translates to:
  /// **'Số này chưa khớp với % in trên nhãn ({percent}%): theo đó khoảng {amount} {unit}. So với nhãn rồi bấm Xác nhận.'**
  String editLinePercentMismatch(String percent, String amount, String unit);

  /// Sửa dòng: hàng trên nhãn có nhiều chất hay nhiều số.
  ///
  /// In vi, this message translates to:
  /// **'Hàng này trên nhãn có nhiều chất, app chưa chắc số nào của chất nào. So với nhãn rồi bấm Xác nhận.'**
  String get editLineRowUnclear;

  /// Sửa dòng: số kiểu 1.000 có hai cách đọc.
  ///
  /// In vi, this message translates to:
  /// **'Dấu chấm hoặc phẩy trong số này có thể là hàng nghìn hoặc phần thập phân. So số với nhãn rồi bấm Xác nhận.'**
  String get editLineAmbiguousNumber;

  /// Sửa dòng: số có số 0 đầu hay bắt đầu bằng dấu chấm, OCR có thể mất dấu thập phân.
  ///
  /// In vi, this message translates to:
  /// **'Số này có thể thiếu dấu thập phân (vd. 05 là 0,5). So số với nhãn rồi bấm Xác nhận.'**
  String get editLineLostDecimal;

  /// Xác nhận thành phần: dòng cùng chất, cùng dạng với dòng khác (đặc tả audit-logic-2026-12, mục 3).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn có hai dòng cùng chất này. So với nhãn: xóa dòng thừa, hoặc bấm Sửa để xác nhận từng dòng.'**
  String get reviewDuplicateNutrient;

  /// Bảng sửa dòng thành phần: dòng đang trùng chất với dòng khác.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách có dòng khác cùng chất này. Chỉ xác nhận khi nhãn thật sự ghi cả hai lượng cho một khẩu phần.'**
  String get editLineDuplicateNutrient;

  /// Dòng cần kiểm: nhãn chỉ ghi tên hợp chất khoáng, vd. Magnesium oxide 400 mg (đặc tả label-scan-inventory, mục B1.8).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn ghi tên hợp chất, số này có thể nhiều hơn lượng {nutrient} thật. Bấm Sửa để so với nhãn.'**
  String reviewCompoundName(String nutrient);

  /// Sửa dòng: nhãn chỉ ghi tên hợp chất khoáng, app không tự quy đổi (đặc tả label-scan-inventory, mục B1.8).
  ///
  /// In vi, this message translates to:
  /// **'Số này có thể là của cả hợp chất, nhiều hơn lượng {nutrient} thật. Nhãn có ghi riêng lượng {nutrient} thì nhập số đó. Nếu không, bấm Xác nhận: app tính cả số này là {nutrient}.'**
  String editLineCompoundName(String nutrient);

  /// Dòng cần kiểm: DSLD có nhiều nhóm đối tượng, lượng khác nhau.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn ghi lượng khác nhau cho từng nhóm đối tượng. Bấm Sửa để nhập lượng cho người lớn.'**
  String get reviewGroupsDiffer;

  /// Sửa dòng: DSLD có nhiều nhóm đối tượng, lượng khác nhau.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn ghi lượng khác nhau cho từng nhóm đối tượng. Nhập lượng cho người lớn theo nhãn rồi bấm Xác nhận.'**
  String get editLineGroupsDiffer;

  /// Ghi một lần: dạng vitamin E khi nhãn không ghi (tính giới hạn theo cách thận trọng).
  ///
  /// In vi, this message translates to:
  /// **'Nhãn không ghi'**
  String get doseVitEUnknown;

  /// Sau khi ghi món: chất vẫn vượt giới hạn, kèm lượng trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'{name} vẫn vượt giới hạn: {amount} {unit}'**
  String feedbackStillOverAmount(String name, String amount, String unit);

  /// Sau khi ghi: nhiều chất vẫn vượt giới hạn, gộp một câu.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn vượt giới hạn {names}'**
  String feedbackStillOverMany(String names);

  /// Sau khi ghi lần uống: chất đã vượt giới hạn trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đã vượt giới hạn {name}'**
  String feedbackStillOver(String name);

  /// Thẻ chờ xóa Drive: đăng nhập tài khoản khác tài khoản đã yêu cầu xóa.
  ///
  /// In vi, this message translates to:
  /// **'Đây không phải tài khoản đã yêu cầu xóa. Chưa xóa gì trên tài khoản này.'**
  String get pendingDeleteWrongAccount;

  /// Thẻ chờ xóa Drive: nút đăng nhập lại sau khi chọn nhầm tài khoản.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập lại'**
  String get pendingDeleteSignInAgain;

  /// Hộp xác nhận xóa bản trên Drive khi cờ chờ xóa chưa ghi tài khoản.
  ///
  /// In vi, this message translates to:
  /// **'Xóa bản sao lưu trên Google Drive?'**
  String get pendingDeleteConfirmTitle;

  /// Hộp xác nhận xóa bản trên Drive: nội dung kèm email tài khoản đang đăng nhập.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản: {email}. Chỉ xóa các bản sao lưu của WholeWell trong tài khoản này.'**
  String pendingDeleteConfirmBody(String email);

  /// Hộp thoại khi lưu hỏng ở biểu mẫu toàn màn hình: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được'**
  String get saveFailedDialogTitle;

  /// Màn chọn ngày toàn màn hình: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày'**
  String get datePickerTitle;

  /// Màn chọn ngày: nút đổi sang gõ ngày.
  ///
  /// In vi, this message translates to:
  /// **'Gõ ngày'**
  String get datePickerInputMode;

  /// Màn chọn ngày: nút đổi về lịch.
  ///
  /// In vi, this message translates to:
  /// **'Xem lịch'**
  String get datePickerCalendarMode;

  /// Hộp thoại không đồng ý: nút ở lại xem lại.
  ///
  /// In vi, this message translates to:
  /// **'Xem lại'**
  String get onbDeclineStay;

  /// Chào mừng, Trạng thái dữ liệu: nút khôi phục từ bản sao lưu.
  ///
  /// In vi, this message translates to:
  /// **'Khôi phục dữ liệu'**
  String get restoreDataAction;

  /// Hoàn tác xóa hỏng.
  ///
  /// In vi, this message translates to:
  /// **'Chưa hoàn tác được.'**
  String get undoFailedSnack;

  /// Ghi nhanh gần giờ lịch, bằng lượng lịch.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name}, tính cho lần {time}'**
  String feedbackLoggedLinked(String name, String time);

  /// Ghi nhanh gần giờ lịch, khác lượng lịch.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi {name}, uống thêm'**
  String feedbackLoggedNearExtra(String name);

  /// Ghi lần uống: nhãn ô lượng theo đơn vị của sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Lượng uống'**
  String get doseAmountLabel;

  /// Ghi lần uống: lỗi ô lượng.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lượng lớn hơn 0.'**
  String get doseAmountInvalid;

  /// Đặt lịch: nhãn ô lượng.
  ///
  /// In vi, this message translates to:
  /// **'Lượng mỗi lần'**
  String get scheduleAmountLabel;

  /// Đặt lịch: lỗi ô lượng.
  ///
  /// In vi, this message translates to:
  /// **'Lượng phải lớn hơn 0.'**
  String get scheduleAmountError;

  /// Ghi lần uống gần giờ lịch: tên nhóm lựa chọn.
  ///
  /// In vi, this message translates to:
  /// **'Tính lần này là'**
  String get doseLinkTitle;

  /// Thế chỗ giờ của lịch không giờ cố định trong các câu Lần {time} theo lịch, Lịch {time} vẫn chưa đánh dấu, tính cho lần {time}.
  ///
  /// In vi, this message translates to:
  /// **'trong ngày'**
  String get doseLinkAnytime;

  /// Sửa lần uống, dưới ô lượng theo nhãn: lượng app tính (đã đổi đơn vị, đổi từ hợp chất), khi khác số trên nhãn.
  ///
  /// In vi, this message translates to:
  /// **'Tính vào ngày: {amount}'**
  String doseLineCounted(String amount);

  /// Lựa chọn theo lịch khi lịch thuộc hôm trước.
  ///
  /// In vi, this message translates to:
  /// **'Lần {time} hôm qua theo lịch'**
  String doseLinkYesterday(String time);

  /// Dòng phụ của lựa chọn theo lịch.
  ///
  /// In vi, this message translates to:
  /// **'Lịch {amount} {unit}'**
  String doseLinkScheduledSub(String amount, String unit);

  /// Dòng phụ của lựa chọn uống thêm khi lần theo lịch chưa tới giờ.
  ///
  /// In vi, this message translates to:
  /// **'Lịch {time} vẫn chờ và vẫn nhắc'**
  String doseLinkExtraWaiting(String time);

  /// Dòng phụ của lựa chọn uống thêm khi lần theo lịch đã qua giờ.
  ///
  /// In vi, this message translates to:
  /// **'Lịch {time} vẫn chưa đánh dấu'**
  String doseLinkExtraUnmarked(String time);

  /// Ghi lần uống mới cho ngày khác hôm nay (ghi bù hoặc đang xem ngày khác): dòng ngày đang ghi.
  ///
  /// In vi, this message translates to:
  /// **'Ghi cho {day}'**
  String doseLoggingDay(String day);

  /// Tên thứ trong tuần; weekday là d1 (thứ hai) tới d7.
  ///
  /// In vi, this message translates to:
  /// **'{weekday, select, d1{thứ hai} d2{thứ ba} d3{thứ tư} d4{thứ năm} d5{thứ sáu} d6{thứ bảy} other{chủ nhật}}'**
  String weekdayName(String weekday);

  /// Đầu nhóm ngày ở màn Chưa đánh dấu: hôm qua.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua, {weekday} {date}'**
  String dayYesterdayWithWeekday(String weekday, String date);

  /// Đầu nhóm ngày ở màn Chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'{weekday} {date}'**
  String dayWithWeekday(String weekday, String date);

  /// Thẻ, dòng mở màn Chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'{count} lần chưa đánh dấu'**
  String unmarkedCount(int count);

  /// Dòng phụ của thẻ chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Trong 7 ngày trước hôm nay'**
  String get unmarkedWindow;

  /// Tiêu đề màn lần theo lịch chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh dấu'**
  String get unmarkedTitle;

  /// Đầu màn Chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Lần theo lịch trong 7 ngày trước hôm nay. Chưa đánh dấu thì không trừ kho.'**
  String get unmarkedIntro;

  /// Màn Chưa đánh dấu khi trống.
  ///
  /// In vi, this message translates to:
  /// **'Không còn lần nào chưa đánh dấu.'**
  String get unmarkedEmpty;

  /// Nhãn trợ năng của nút Đã uống cả N dưới tiêu đề một ngày ở màn Chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã uống cả {count} lần của {day}'**
  String unmarkedTakeDaySemantics(int count, String day);

  /// Thông báo nhỏ sau khi bỏ qua một lần của ngày trước.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua lần {time}'**
  String unmarkedSkipped(String time);

  /// Kho: đủ lịch tới hết ngày. Giữa dòng chữ của thẻ sản phẩm (Còn … · … · HSD …) nên viết thường (rà mật độ 09/12/2026, D7).
  ///
  /// In vi, this message translates to:
  /// **'đến {date}'**
  String forecastUntil(String date);

  /// Chi tiết sản phẩm: đủ lịch tới hết ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đủ uống đến hết {date}'**
  String forecastUntilDetail(String date);

  /// Kho: chỉ đủ hôm nay. Giữa dòng chữ của thẻ sản phẩm (Còn … · … · HSD …) nên viết thường (rà mật độ 09/12/2026, D7).
  ///
  /// In vi, this message translates to:
  /// **'đến hết hôm nay'**
  String get forecastToday;

  /// Chi tiết sản phẩm: chỉ đủ hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Đủ uống đến hết hôm nay'**
  String get forecastTodayDetail;

  /// Kho: không đủ cho lần còn lại hôm nay. Giữa dòng chữ của thẻ sản phẩm (Còn … · … · HSD …) nên viết thường (rà mật độ 09/12/2026, D7).
  ///
  /// In vi, this message translates to:
  /// **'không đủ cho hôm nay'**
  String get forecastShortToday;

  /// Chi tiết: không đủ cho lần còn lại hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Không đủ cho lịch hôm nay'**
  String get forecastShortTodayDetail;

  /// Kho: lịch kết thúc trước khi hết hàng. Giữa dòng chữ của thẻ sản phẩm (Còn … · … · HSD …) nên viết thường (rà mật độ 09/12/2026, D7).
  ///
  /// In vi, this message translates to:
  /// **'đủ tới khi hết lịch'**
  String get forecastWholeSchedule;

  /// Chi tiết: lịch kết thúc trước khi hết hàng.
  ///
  /// In vi, this message translates to:
  /// **'Đủ uống tới khi lịch kết thúc'**
  String get forecastWholeScheduleDetail;

  /// Kho: đủ hơn 2 năm. Giữa dòng chữ của thẻ sản phẩm (Còn … · … · HSD …) nên viết thường (rà mật độ 09/12/2026, D7).
  ///
  /// In vi, this message translates to:
  /// **'đủ hơn 2 năm'**
  String get forecastBeyond;

  /// Chi tiết: đủ hơn 2 năm.
  ///
  /// In vi, this message translates to:
  /// **'Đủ uống hơn 2 năm theo lịch'**
  String get forecastBeyondDetail;

  /// Chi tiết: phần quá hạn trước khi dùng tới.
  ///
  /// In vi, this message translates to:
  /// **'{amount} {unit} sẽ quá hạn trước khi dùng tới'**
  String forecastExpiring(String amount, String unit);

  /// Lựa chọn theo lịch khi lịch thuộc ngày trước của một ngày đã qua.
  ///
  /// In vi, this message translates to:
  /// **'Lần {time} hôm trước theo lịch'**
  String doseLinkDayBefore(String time);

  /// Màn Chưa đánh dấu: tên sản phẩm và lượng của lịch.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {amount} {unit}'**
  String unmarkedRow(String name, String amount, String unit);

  /// Tiêu đề màn, thẻ ở tab Bổ sung, nút ở Lần uống hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu uống'**
  String get timetableTitle;

  /// Màn trống: chưa có lịch.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch uống.'**
  String get timetableEmpty;

  /// Lần uống hôm nay trống: nút mở thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Lập thời gian biểu'**
  String get timetableSetUp;

  /// Lần uống hôm nay khi mọi lịch tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Lịch uống đang tạm dừng. Uống lại từ {date}.'**
  String timetableAllPaused(String date);

  /// Nút mở thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Mở thời gian biểu'**
  String get timetableOpen;

  /// Nhóm lịch hằng ngày.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày'**
  String get timetableDaily;

  /// Nhóm lịch đang tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạm dừng'**
  String get timetablePausedSection;

  /// Dòng sản phẩm ở một giờ.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {amount} {unit}'**
  String timetableRow(String name, String amount, String unit);

  /// Dòng giờ của sản phẩm đang tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'{time} · {amount} {unit}'**
  String timetablePausedRow(String time, String amount, String unit);

  /// Ngày sản phẩm uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Uống lại từ {date}'**
  String timetableResumeFrom(String date);

  /// Dòng mở bảng tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng…'**
  String get timetablePauseEntry;

  /// Thời gian biểu khi kho trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có sản phẩm nào trong kho.'**
  String get timetableNoProducts;

  /// Thời gian biểu đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được lịch.'**
  String get timetableLoadFailed;

  /// Tiêu đề màn thêm một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Thêm giờ uống'**
  String get slotAddTitle;

  /// Tiêu đề màn sửa một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Sửa giờ {time}'**
  String slotEditTitle(String time);

  /// Tiêu đề màn sửa một giờ lặp theo thứ; {days} như "Thứ 2, 4, 6".
  ///
  /// In vi, this message translates to:
  /// **'Sửa giờ {time} · {days}'**
  String slotEditTitleWeekly(String time, String days);

  /// Danh sách sản phẩm của một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Uống vào giờ này'**
  String get slotProducts;

  /// Nút bỏ mọi lịch của một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ cả giờ này'**
  String get slotRemove;

  /// Hỏi trước khi bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ cả giờ {time}?'**
  String slotRemoveTitle(String time);

  /// Hỏi trước khi bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'{count} lịch uống kết thúc. Lần uống đã ghi vẫn giữ.'**
  String slotRemoveBody(int count);

  /// Nút xác nhận bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ cả giờ'**
  String get slotRemoveAction;

  /// Đổi sang giờ đã có lịch.
  ///
  /// In vi, this message translates to:
  /// **'Giờ {time} đã có lịch; lưu thì gộp chung.'**
  String slotMerge(String time);

  /// Đổi sang giờ và các thứ đã có lịch (lặp theo thứ).
  ///
  /// In vi, this message translates to:
  /// **'Giờ {time} ({days}) đã có lịch; lưu thì gộp chung.'**
  String slotMergeWeekly(String time, String days);

  /// Sản phẩm đã có lịch ở giờ đang chọn.
  ///
  /// In vi, this message translates to:
  /// **'Đã có lịch {amount} {unit} lúc {time}; lưu thì uống hai lần.'**
  String slotDuplicate(String amount, String unit, String time);

  /// Tích sản phẩm đang tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạm dừng, uống lại từ {date}. Lịch thêm ở đây uống từ hôm nay.'**
  String slotPausedProduct(String date);

  /// Thông báo nhỏ sau khi thêm giờ uống lúc Nhắc giờ đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu giờ {time}. Nhắc giờ đang tắt nên sẽ không có thông báo.'**
  String slotSavedRemindersOff(String time);

  /// Thông báo sau khi lưu một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu giờ {time}'**
  String slotSaved(String time);

  /// Thông báo khi có thay đổi chỉ áp dụng từ ngày mai.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu. {count} thay đổi áp dụng từ ngày mai vì hôm nay đã đánh dấu.'**
  String slotSavedLater(int count);

  /// Thông báo sau khi bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ giờ {time}'**
  String slotRemoved(String time);

  /// Tiêu đề bảng tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng lịch uống'**
  String get pauseTitle;

  /// Giải thích tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Trong thời gian này không có lần uống, không nhắc, không tính vào ngày đủ uống.'**
  String get pauseBody;

  /// Chọn mọi sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Cả lịch uống'**
  String get pauseAll;

  /// Chọn ngày uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Uống lại từ'**
  String get pauseResumeDate;

  /// Ghi chú ở bảng tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Lần hôm nay đã đánh dấu giữ nguyên.'**
  String get pauseTodayNote;

  /// Nút tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get pauseAction;

  /// Thông báo sau khi tạm dừng hay đổi ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạm dừng, uống lại từ {date}'**
  String pauseDone(String date);

  /// Trạng thái tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng, uống lại từ {date}'**
  String pausedUntil(String date);

  /// Cho uống lại ngay.
  ///
  /// In vi, this message translates to:
  /// **'Uống lại từ hôm nay'**
  String get resumeToday;

  /// Thông báo sau khi cho uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Đã cho uống lại từ hôm nay'**
  String get resumeDone;

  /// Cho uống lại khi lần hôm nay đã đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Đã cho uống lại từ ngày mai vì lần hôm nay đã đánh dấu'**
  String get resumeDoneTomorrow;

  /// Xác nhận uống lại dù vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Vẫn uống lại'**
  String get resumeAnyway;

  /// Đổi ngày uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngày uống lại'**
  String get resumeChangeDate;

  /// Bảng sản phẩm đang tạm dừng chưa rõ ngày uống lại: chọn một ngày thật.
  ///
  /// In vi, this message translates to:
  /// **'Đặt ngày uống lại'**
  String get resumeSetDate;

  /// Bảng Tạm dừng: ô tích tạm dừng không hẹn ngày uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Chưa biết ngày uống lại'**
  String get pauseResumeUnknown;

  /// Giá trị dòng Uống lại từ khi chưa biết ngày uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ'**
  String get pauseResumeUnknownValue;

  /// Thông báo sau khi tạm dừng không hẹn ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạm dừng, chưa rõ ngày uống lại'**
  String get pauseDoneUnknown;

  /// Trạng thái tạm dừng không hẹn ngày.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng, chưa rõ ngày uống lại'**
  String get pausedUnknown;

  /// Mục Đang tạm dừng: sản phẩm chưa rõ ngày uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ ngày uống lại'**
  String get timetableResumeUnknown;

  /// Tích sản phẩm đang tạm dừng không hẹn ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạm dừng, chưa rõ ngày uống lại. Lịch thêm ở đây uống từ hôm nay.'**
  String get slotPausedUnknown;

  /// Lần uống hôm nay khi mọi lịch tạm dừng và chưa rõ ngày uống lại.
  ///
  /// In vi, this message translates to:
  /// **'Lịch uống đang tạm dừng, chưa rõ ngày uống lại.'**
  String get timetableAllPausedUnknown;

  /// Hỏi trước khi xóa lịch đang tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Xóa lịch của {name}?'**
  String pausedDeleteTitle(String name);

  /// Hỏi trước khi xóa lịch đang tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Kho và lần uống đã ghi giữ nguyên.'**
  String get pausedDeleteBody;

  /// Chi tiết sản phẩm: mở bảng tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng sản phẩm này'**
  String get productPause;

  /// Ghi lần uống, giờ chưa tới: nút lưu đặt nhắc một lần.
  ///
  /// In vi, this message translates to:
  /// **'Đặt nhắc'**
  String get reminderSetAction;

  /// Ghi lần uống, giờ chưa tới: lời báo dưới ô giờ.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tới giờ này. Lưu thì app nhắc bạn lúc {time} hôm nay; chưa ghi vào nhật ký, kho hay lượng chất đã nạp.'**
  String reminderNote(String time);

  /// Thông báo nhỏ sau khi đặt nhắc một lần.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt nhắc lúc {time}'**
  String reminderSetSnack(String time);

  /// Thông báo nhỏ sau khi đặt nhắc một lần khi nhắc giờ đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt lúc {time}. Nhắc giờ đang tắt nên sẽ không có thông báo.'**
  String reminderSetSnackOff(String time);

  /// Nhóm và nhãn của lịch chỉ có hôm nay (lịch một lần).
  ///
  /// In vi, this message translates to:
  /// **'Chỉ hôm nay'**
  String get scheduleOnlyToday;

  /// Chi tiết sản phẩm: dòng lịch chỉ có hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ hôm nay: {amount} {unit} lúc {time}'**
  String productScheduleOnlyToday(String amount, String unit, String time);

  /// Nhắc giờ: công tắc thông báo sắp hết.
  ///
  /// In vi, this message translates to:
  /// **'Báo khi sản phẩm sắp hết'**
  String get remindersLowStock;

  /// Nhắc giờ: giải thích công tắc thông báo sắp hết.
  ///
  /// In vi, this message translates to:
  /// **'Một thông báo lúc 9 giờ sáng, nêu tên sản phẩm và số còn lại.'**
  String get remindersLowStockHint;

  /// Đặt lịch: tiêu đề nhóm kiểu lặp.
  ///
  /// In vi, this message translates to:
  /// **'Lặp lại'**
  String get scheduleRepeat;

  /// Đặt lịch: kiểu lặp mỗi ngày.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi ngày'**
  String get scheduleRepeatDaily;

  /// Đặt lịch: kiểu lặp theo thứ.
  ///
  /// In vi, this message translates to:
  /// **'Theo thứ'**
  String get scheduleRepeatWeekly;

  /// Ô chọn thứ hai.
  ///
  /// In vi, this message translates to:
  /// **'T2'**
  String get weekdayShort1;

  /// Ô chọn thứ ba.
  ///
  /// In vi, this message translates to:
  /// **'T3'**
  String get weekdayShort2;

  /// Ô chọn thứ tư.
  ///
  /// In vi, this message translates to:
  /// **'T4'**
  String get weekdayShort3;

  /// Ô chọn thứ năm.
  ///
  /// In vi, this message translates to:
  /// **'T5'**
  String get weekdayShort4;

  /// Ô chọn thứ sáu.
  ///
  /// In vi, this message translates to:
  /// **'T6'**
  String get weekdayShort5;

  /// Ô chọn thứ bảy.
  ///
  /// In vi, this message translates to:
  /// **'T7'**
  String get weekdayShort6;

  /// Ô chọn chủ nhật.
  ///
  /// In vi, this message translates to:
  /// **'CN'**
  String get weekdayShort7;

  /// Tóm tắt các thứ, vd. Thứ 2, 4, 6.
  ///
  /// In vi, this message translates to:
  /// **'Thứ {days}'**
  String weekdaysNumbers(String days);

  /// Tóm tắt các thứ có chủ nhật, vd. Thứ 7, Chủ nhật.
  ///
  /// In vi, this message translates to:
  /// **'Thứ {days}, Chủ nhật'**
  String weekdaysNumbersSunday(String days);

  /// Tóm tắt khi chỉ có chủ nhật.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhật'**
  String get weekdaysSundayOnly;

  /// Đặt lịch uống, lịch tập: lặp theo một thứ mà khoảng ngày không có thứ đó; weekday là tên thứ viết thường.
  ///
  /// In vi, this message translates to:
  /// **'Không có {weekday} trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.'**
  String scheduleNoRunInRange(String weekday);

  /// Đặt lịch uống, lịch tập: lặp theo nhiều thứ mà khoảng ngày không có thứ nào đã chọn.
  ///
  /// In vi, this message translates to:
  /// **'Không có thứ nào đã chọn trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.'**
  String get scheduleNoRunInRangeMany;

  /// Đặt lịch: lỗi chưa chọn thứ nào.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất một thứ.'**
  String get scheduleWeekdaysNone;

  /// Đặt lịch: ngày bắt đầu.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu'**
  String get scheduleStart;

  /// Đặt lịch: ngày kết thúc.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc'**
  String get scheduleEnd;

  /// Đặt lịch: không có ngày kết thúc.
  ///
  /// In vi, this message translates to:
  /// **'Không có'**
  String get scheduleEndNone;

  /// Đặt lịch: ngày bắt đầu là hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get scheduleStartToday;

  /// Lịch mới chưa tới ngày bắt đầu (sau ngày mai).
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu từ {date}'**
  String scheduleStartsFrom(String date);

  /// Lịch có ngày kết thúc: đến hết ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đến hết {date}'**
  String scheduleUntil(String date);

  /// Đặt lịch: lỗi ngày kết thúc.
  ///
  /// In vi, this message translates to:
  /// **'Ngày kết thúc phải sau ngày bắt đầu.'**
  String get scheduleEndBeforeStart;

  /// Đặt lịch: uống lúc nào trong ngày cũng được.
  ///
  /// In vi, this message translates to:
  /// **'Không có giờ cố định'**
  String get scheduleAnytime;

  /// Đặt lịch không giờ: công tắc nhắc.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc nếu chưa uống'**
  String get scheduleRemind;

  /// Đặt lịch không giờ: giờ nhắc.
  ///
  /// In vi, this message translates to:
  /// **'Giờ nhắc'**
  String get scheduleRemindTime;

  /// Bảng vượt giới hạn: các thứ bị vượt.
  ///
  /// In vi, this message translates to:
  /// **'Vào: {days}'**
  String scheduleUlOnDays(String days);

  /// Thời gian biểu: nhóm lịch theo thứ.
  ///
  /// In vi, this message translates to:
  /// **'Theo thứ'**
  String get timetableWeekly;

  /// Thời gian biểu: nhóm lịch không giờ.
  ///
  /// In vi, this message translates to:
  /// **'Không giờ cố định'**
  String get timetableAnytime;

  /// Thời gian biểu, Lần uống hôm nay: nhóm lịch không giờ.
  ///
  /// In vi, this message translates to:
  /// **'Trong ngày'**
  String get timetableAnytimeCard;

  /// Thời gian biểu: lịch không giờ có nhắc.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc lúc {time} nếu chưa uống'**
  String timetableRemindAt(String time);

  /// Thời gian biểu: tiêu đề thẻ lịch theo thứ.
  ///
  /// In vi, this message translates to:
  /// **'{time} · {days}'**
  String timetableWeeklyCard(String time, String days);

  /// Thời gian biểu: tiêu đề thẻ lịch không giờ.
  ///
  /// In vi, this message translates to:
  /// **'Trong ngày · {days}'**
  String timetableAnytimeDays(String days);

  /// Lần uống hôm nay: có lịch nhưng không trúng thứ hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay không có lần uống theo lịch.'**
  String get todayDosesNoneToday;

  /// Hôm nay: thẻ lịch không giờ chưa uống.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống trong ngày'**
  String get todayAnytimeTitle;

  /// Hôm nay: thẻ lịch không giờ chưa uống.
  ///
  /// In vi, this message translates to:
  /// **'{count} sản phẩm chưa uống'**
  String todayAnytimeBody(int count);

  /// Chi tiết sản phẩm: dòng lịch theo thứ.
  ///
  /// In vi, this message translates to:
  /// **'{days}: {amount} {unit} lúc {time}'**
  String productScheduleKindLine(String days, String amount, String unit, String time);

  /// Chi tiết sản phẩm: dòng lịch không giờ.
  ///
  /// In vi, this message translates to:
  /// **'{days}: {amount} {unit}, không giờ cố định'**
  String productScheduleAnytimeLine(String days, String amount, String unit);

  /// Tab Tôi: dòng có thanh chọn cỡ chữ riêng của app.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ chữ'**
  String get textSizeTitle;

  /// Cỡ chữ đang dùng hoặc đang kéo tới.
  ///
  /// In vi, this message translates to:
  /// **'{percent}%'**
  String textSizePercent(int percent);

  /// Trình đọc màn hình đọc nấc của thanh cỡ chữ.
  ///
  /// In vi, this message translates to:
  /// **'{percent} phần trăm'**
  String textSizePercentSpoken(int percent);

  /// Tôi → Hiển thị: tiêu đề nhóm chọn giao diện.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get displayThemeHeader;

  /// Tôi → Hiển thị: giao diện theo máy.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get displayThemeSystem;

  /// Tôi → Hiển thị: giao diện sáng.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get displayThemeLight;

  /// Tôi → Hiển thị: giao diện tối.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get displayThemeDark;

  /// Thời gian biểu, Lần uống hôm nay: tiêu đề thẻ chi tiết lịch vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Lịch hôm nay vượt giới hạn an toàn'**
  String get scheduleUlTodayTitle;

  /// Tab Bổ sung, thẻ lịch uống: tiêu đề hàng dưới, một dòng gồm số lần đã uống trên số lần theo lịch hôm nay (không tính lần đã bỏ qua); chật thì tự xuống dòng.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay (đã uống {done}/{total})'**
  String supplementsTodayCount(int done, int total);

  /// Tab Bổ sung, thẻ lịch uống: tên đọc của dòng xem trước giờ đã uống gần nhất (giờ và tên sản phẩm).
  ///
  /// In vi, this message translates to:
  /// **'Đã uống: {line}'**
  String supplementsPreviewTaken(String line);

  /// Tab Bổ sung, thẻ lịch uống: tên đọc của dòng xem trước giờ chưa uống kế tiếp (giờ và tên sản phẩm).
  ///
  /// In vi, this message translates to:
  /// **'Chưa uống: {line}'**
  String supplementsPreviewNext(String line);

  /// Thời gian biểu uống: nút nổi thêm thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Thêm thời gian biểu'**
  String get setAdd;

  /// Hộp thoại tạo thời gian biểu: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu mới'**
  String get setNewTitle;

  /// Hộp thoại thời gian biểu: nhãn ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên'**
  String get setNameLabel;

  /// Hộp thoại tạo thời gian biểu: nhãn ô chọn thời gian biểu để chép.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép từ (tùy chọn)'**
  String get setCopyLabel;

  /// Hộp thoại tạo thời gian biểu: lựa chọn mặc định, không chép.
  ///
  /// In vi, this message translates to:
  /// **'Không sao chép'**
  String get setCopyNone;

  /// Hộp thoại tạo thời gian biểu: lời giải thích khi chọn chép.
  ///
  /// In vi, this message translates to:
  /// **'Giờ và lượng được chép từ hôm nay; sửa thoải mái sau đó.'**
  String get setCopyHint;

  /// Hộp thoại tạo thời gian biểu: nút tạo.
  ///
  /// In vi, this message translates to:
  /// **'Tạo'**
  String get setCreate;

  /// Hộp thoại đổi tên thời gian biểu: tiêu đề.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên thời gian biểu'**
  String get setRenameTitle;

  /// Hộp thoại đổi tên thời gian biểu: nút lưu.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get setSave;

  /// Lỗi dưới ô tên thời gian biểu: để trống.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên.'**
  String get setNameEmpty;

  /// Lỗi dưới ô tên thời gian biểu: quá dài.
  ///
  /// In vi, this message translates to:
  /// **'Tên tối đa 40 ký tự.'**
  String get setNameTooLong;

  /// Lỗi dưới ô tên thời gian biểu: trùng.
  ///
  /// In vi, this message translates to:
  /// **'Tên này đã có.'**
  String get setNameTaken;

  /// Thời gian biểu đang bật: dòng phụ đếm giờ và sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'{hours} giờ · {products} sản phẩm'**
  String setSummary(int hours, int products);

  /// Thời gian biểu đang tắt: dòng phụ.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt · {hours} giờ · {products} sản phẩm'**
  String setSummaryOff(int hours, int products);

  /// Thời gian biểu đang bật mà chưa có giờ.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giờ nào. Thêm giờ uống cho thời gian biểu này.'**
  String get setEmpty;

  /// Nút thêm giờ trong thẻ thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Thêm giờ'**
  String get setAddTime;

  /// Công tắc bật tắt thời gian biểu: tên đọc.
  ///
  /// In vi, this message translates to:
  /// **'Bật thời gian biểu {name}'**
  String setToggleSemantics(String name);

  /// Menu thời gian biểu: đổi tên.
  ///
  /// In vi, this message translates to:
  /// **'Đổi tên'**
  String get setMenuRename;

  /// Menu thời gian biểu: sao chép thành thời gian biểu mới.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép'**
  String get setMenuCopy;

  /// Menu thời gian biểu: xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa'**
  String get setMenuDelete;

  /// Nút ba chấm của thời gian biểu: gợi ý.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chọn thời gian biểu'**
  String get setMenuTooltip;

  /// Hỏi xác nhận xóa thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Xóa thời gian biểu \"{name}\"?'**
  String setDeleteTitle(String name);

  /// Xác nhận xóa thời gian biểu: nội dung.
  ///
  /// In vi, this message translates to:
  /// **'Các giờ của nó kết thúc từ hôm nay. Lần uống đã ghi vẫn giữ.'**
  String get setDeleteBody;

  /// Xác nhận xóa thời gian biểu: nút xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa'**
  String get setDeleteAction;

  /// Thông báo nhỏ sau khi xóa thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa thời gian biểu \"{name}\"'**
  String setDeleted(String name);

  /// Thông báo nhỏ sau khi xóa thời gian biểu: nút hoàn tác.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get setUndo;

  /// Thông báo nhỏ sau khi bật thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật thời gian biểu \"{name}\"'**
  String setEnabledOn(String name);

  /// Thông báo nhỏ sau khi tắt thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt thời gian biểu \"{name}\"'**
  String setEnabledOff(String name);

  /// Thông báo nhỏ sau khi tạo thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo thời gian biểu \"{name}\"'**
  String setCreated(String name);

  /// Màn Đặt lịch: nhãn ô chọn thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu'**
  String get setPickLabel;

  /// Màn Thời gian biểu uống khi chưa có thời gian biểu nào.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thời gian biểu. Lập giờ uống cho cả ngày.'**
  String get setNoneYet;

  /// Hộp thoại tạo thời gian biểu: báo thời gian biểu đang chạy sẽ tắt vì chỉ một cái chạy một lúc.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu \"{name}\" đang chạy sẽ tắt.'**
  String setNewReplaces(String name);

  /// Thông báo nhỏ sau khi bật một thời gian biểu làm thời gian biểu đang chạy tắt đi.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật \"{name}\", tắt \"{other}\"'**
  String setEnabledOnReplacing(String name, String other);

  /// Thẻ lịch uống ở tab Bổ sung (hàng trên, không dòng phụ) và Lần uống hôm nay trống: không thời gian biểu nào chạy.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thời gian biểu nào đang chạy'**
  String get setNoneRunning;

  /// Thẻ lịch uống ở tab Bổ sung: phần Lần uống hôm nay khi không thời gian biểu nào chạy.
  ///
  /// In vi, this message translates to:
  /// **'Không có lịch uống hôm nay.'**
  String get todayDosesNoRunning;

  /// Đặt lịch khi không thời gian biểu nào chạy: lựa chọn tạo thời gian biểu mới.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu mới'**
  String get setPickNew;

  /// Đặt lịch khi chưa có thời gian biểu nào: lời giải thích dưới ô Thời gian biểu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thời gian biểu nào. Lịch này vào thời gian biểu mới.'**
  String get setPickNoSetsHint;

  /// Đặt lịch khi không thời gian biểu nào chạy: lời giải thích dưới ô chọn.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thời gian biểu nào đang chạy. Chọn một cái có sẵn để chạy lại, hoặc tạo mới.'**
  String get setPickNoneRunningHint;

  /// Hôm nay: nhãn trợ năng của dòng nhóm vi chất gập mở được (đặc tả nutrient-groups); {state} là todayGroupOpen hoặc todayGroupClosed.
  ///
  /// In vi, this message translates to:
  /// **'{name}, {value}, {state}'**
  String todayGroupSemantics(String name, String value, String state);

  /// Hôm nay: trạng thái nhóm vi chất đang mở (nhãn trợ năng).
  ///
  /// In vi, this message translates to:
  /// **'đang mở'**
  String get todayGroupOpen;

  /// Hôm nay: trạng thái nhóm vi chất đang đóng (nhãn trợ năng).
  ///
  /// In vi, this message translates to:
  /// **'đang đóng'**
  String get todayGroupClosed;

  /// Hôm nay, dòng nhóm vi chất: chưa chất nào trong nhóm có lượng nạp (chưa ghi món hay lần uống có các chất này).
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lượng nạp'**
  String get todayGroupNothingYet;

  /// Hôm nay: tóm tắt nhóm nhiều chất, số chất đủ mức khuyến nghị trên số chất của nhóm.
  ///
  /// In vi, this message translates to:
  /// **'Đủ {count}/{total}'**
  String todayGroupAdequate(int count, int total);

  /// Hôm nay: tóm tắt nhóm nhiều chất, số chất có lượng đã ghi dưới mức khuyến nghị hoặc mức tham chiếu. Không dùng chữ "Thiếu": app chỉ biết lượng đã ghi, chưa đủ để kết luận thiếu chất (chủ dự án duyệt 11/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'{count} dưới mức'**
  String todayGroupUnder(int count);

  /// Hôm nay: tóm tắt nhóm nhiều chất, số chất vượt giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Vượt {count}'**
  String todayGroupOver(int count);

  /// Hôm nay: tóm tắt nhóm Omega-3, tổng EPA và DHA trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'EPA + DHA {amount} mg'**
  String todayGroupEpaDha(String amount);

  /// Hôm nay: hàng nguồn của nhóm một chất, lượng từ mọi món ăn.
  ///
  /// In vi, this message translates to:
  /// **'Từ thực phẩm'**
  String get todayGroupFromFood;

  /// Hôm nay: dòng phụ của hàng sản phẩm khi nhãn không rõ dạng (giới hạn tính thận trọng nhất).
  ///
  /// In vi, this message translates to:
  /// **'Dạng chưa rõ'**
  String get todayGroupFormUnknown;

  /// Hôm nay: dòng gập mở gom chất của sản phẩm không có mức khuyến nghị (creatine, bo…; đặc tả nutrient-groups-from-products).
  ///
  /// In vi, this message translates to:
  /// **'Không có mức khuyến nghị ({count})'**
  String todayNoTargetTitle(int count);

  /// Hôm nay: một chất trong dòng phụ của "Không có mức khuyến nghị", vd. "Creatine 5 g".
  ///
  /// In vi, this message translates to:
  /// **'{name} {value}'**
  String todayNoTargetItem(String name, String value);

  /// Hôm nay: dòng phụ của bo, niken, vanadi trong "Không có mức khuyến nghị" (chỉ có giới hạn an toàn).
  ///
  /// In vi, this message translates to:
  /// **'Giới hạn {amount} {unit}/ngày'**
  String todayNoTargetLimit(String amount, String unit);

  /// Hôm nay: dòng gập mở các vi chất ngoài nhóm, cùng kiểu "Thành phần mỗi khẩu phần" ở Chi tiết sản phẩm (chủ dự án yêu cầu 07/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Các chất khác ({count})'**
  String todayOthersTitle(int count);

  /// Hôm nay: tên dòng EPA và DHA trong nhóm Omega-3.
  ///
  /// In vi, this message translates to:
  /// **'EPA + DHA'**
  String get todayEpaDhaName;

  /// Hôm nay: lượng EPA và DHA trong ngày; chuẩn Mỹ chưa có mức tham chiếu nên không thanh, không cờ.
  ///
  /// In vi, this message translates to:
  /// **'{amount} mg · chưa có mức tham chiếu'**
  String todayEpaDhaValue(String amount);

  /// Thẻ Năng lượng: tên dòng chất xơ, dòng cuối bảng đạm, béo, carb (chủ dự án chọn 07/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Chất xơ'**
  String get todayFiberName;

  /// Thẻ Năng lượng: số gam chất xơ trong ngày.
  ///
  /// In vi, this message translates to:
  /// **'{grams} g'**
  String todayFiberGrams(String grams);

  /// Thẻ Năng lượng: mức ước tính của chất xơ ở cột Khuyến nghị.
  ///
  /// In vi, this message translates to:
  /// **'≥ {target} g'**
  String todayFiberTargetShort(String target);

  /// Thẻ Năng lượng, chữ lớn: mức ước tính của chất xơ.
  ///
  /// In vi, this message translates to:
  /// **'Mức ước tính từ {target} g'**
  String todayFiberTargetLong(String target);

  /// Thẻ Năng lượng: chất xơ đã tới mức ước tính.
  ///
  /// In vi, this message translates to:
  /// **'Đủ'**
  String get todayFiberMet;

  /// Thẻ Năng lượng: nhãn trợ năng của dòng chất xơ (chạm mở Chi tiết chất).
  ///
  /// In vi, this message translates to:
  /// **'Chất xơ {grams} g, mức ước tính từ {target} g, {note}. Xem chi tiết'**
  String todayFiberSemantics(String grams, String target, String note);

  /// Thẻ Năng lượng: ghi chú dưới bảng đạm, béo, carb khi có dòng chất xơ.
  ///
  /// In vi, this message translates to:
  /// **'Chất xơ tính theo gam, so với mức ước tính.'**
  String get todayFiberNote;

  /// Hôm nay: nút ✕ ẩn thẻ cảnh báo đường hay natri (chủ dự án chọn 08/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Ẩn, xem lại ở chuông'**
  String get todayAlertHideTooltip;

  /// Hôm nay: thông báo sau khi ẩn thẻ cảnh báo đường hay natri.
  ///
  /// In vi, this message translates to:
  /// **'Đã ẩn. Xem lại ở chuông cảnh báo.'**
  String get todayAlertHidden;

  /// Bảng chuông: tiêu đề mục đường bổ sung quá giới hạn mỗi bữa.
  ///
  /// In vi, this message translates to:
  /// **'Đường bổ sung quá mức mỗi bữa'**
  String get todayAlertsSugarSection;

  /// Hôm nay: tiêu đề khung gom mọi cảnh báo chưa đọc, có ✕ đóng cả khung (chủ dự án chọn 08/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Cảnh báo hôm nay ({count})'**
  String todayWarningsTitle(int count);

  /// Thông báo "Có sản phẩm sắp hết": một dòng mỗi sản phẩm, số còn lại dự kiến sáng ngày báo (chủ dự án yêu cầu 08/12/2026); luôn hiện (chủ dự án bỏ công tắc ẩn tên 11/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'{name}: còn {amount} {unit}'**
  String lowStockNotifLine(String name, String amount, String unit);

  /// Hôm nay: tiêu đề mục các lần ghi mới nhất (đặc tả today-diary-merge).
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi hôm nay'**
  String get diaryRecentToday;

  /// Hôm nay khi xem ngày khác: tiêu đề mục các lần ghi mới nhất.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi ngày {day}/{month}'**
  String diaryRecentDay(int day, int month);

  /// Cuối mục Đã ghi khi ngày có hơn 6 lần ghi: mở Nhật ký ngày.
  ///
  /// In vi, this message translates to:
  /// **'Xem tất cả ({count})'**
  String diaryRecentSeeAll(int count);

  /// Cuối mục Đã ghi khi ngày có từ 6 lần ghi trở xuống: mở Nhật ký ngày (lọc, xếp theo bữa).
  ///
  /// In vi, this message translates to:
  /// **'Mở Nhật ký ngày'**
  String get diaryRecentOpenDay;

  /// Tiêu đề màn Nhật ký ngày (màn con mở từ Hôm nay) khi xem hôm nay; chạm mở chọn ngày. Ghi ngày như thanh trên của Hôm nay (chủ dự án yêu cầu 10/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký, hôm nay {day}/{month}'**
  String diaryDayTitleToday(int day, int month);

  /// Tiêu đề màn Nhật ký ngày khi xem hôm qua.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký, hôm qua {day}/{month}'**
  String diaryDayTitleYesterday(int day, int month);

  /// Tiêu đề màn Nhật ký ngày khi xem một ngày khác trong năm nay; weekday là thứ viết thường (weekdayName), vd. "Nhật ký, thứ ba 8/12".
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký, {weekday} {day}/{month}'**
  String diaryDayTitleWeekday(String weekday, int day, int month);

  /// Tiêu đề màn Nhật ký ngày khi xem một ngày của năm khác.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký, {day}/{month}/{year}'**
  String diaryDayTitleOtherYear(int day, int month, String year);

  /// Thẻ Nước, đuôi tiêu đề: giờ uống nước chưa đánh dấu kế tiếp.
  ///
  /// In vi, this message translates to:
  /// **'Lần tới {time}'**
  String waterNextAt(String time);

  /// Thẻ Nước, đuôi tiêu đề sau giờ cuối của ngày: số giờ đã uống trên số giờ của hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống {taken}/{total}'**
  String waterTakenCount(int taken, int total);

  /// Thẻ Nước khi tới giờ uống nước (từ đúng giờ tới 2 giờ sau), trước lượng.
  ///
  /// In vi, this message translates to:
  /// **'Đến giờ {time}'**
  String waterDueAt(String time);

  /// Trình đọc màn hình: dòng tới giờ của thẻ Nước.
  ///
  /// In vi, this message translates to:
  /// **'Đến giờ uống nước {time}, {ml} mililit'**
  String waterDueSemantics(String time, String ml);

  /// Tiêu đề màn thời gian biểu uống nước; tên dòng ở Tôi → Nhắc giờ.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu uống nước'**
  String get waterScheduleTitle;

  /// Màn thời gian biểu uống nước khi chưa có.
  ///
  /// In vi, this message translates to:
  /// **'Đặt các giờ uống nước trong ngày. Tới giờ máy nhắc, bạn chạm một lần là ghi.'**
  String get waterScheduleEmpty;

  /// Nút chính khi chưa có thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Tạo nhanh'**
  String get waterScheduleQuickCreate;

  /// Nút phụ khi chưa có thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Thêm từng giờ'**
  String get waterScheduleAddEach;

  /// Dòng đầu màn thời gian biểu uống nước: số giờ và tổng lượng mỗi ngày.
  ///
  /// In vi, this message translates to:
  /// **'{count} giờ · {total} ml/ngày'**
  String waterScheduleSummary(int count, String total);

  /// Dòng phụ khi thời gian biểu uống nước đang bật và nhắc giờ đang bật.
  ///
  /// In vi, this message translates to:
  /// **'Tới giờ máy nhắc'**
  String get waterScheduleOnHint;

  /// Dòng phụ khi thời gian biểu uống nước đang bật mà nhắc giờ ở tab Tôi chưa bật.
  ///
  /// In vi, this message translates to:
  /// **'Không có thông báo'**
  String get waterScheduleNoNotices;

  /// Dòng phụ khi thời gian biểu uống nước đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt, không nhắc'**
  String get waterScheduleOffHint;

  /// Trình đọc màn hình: công tắc của thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Bật thời gian biểu uống nước'**
  String get waterScheduleToggleSemantics;

  /// Nút ba chấm của thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chọn thời gian biểu'**
  String get waterScheduleMenuTooltip;

  /// Menu ba chấm: thay mọi giờ bằng Tạo nhanh.
  ///
  /// In vi, this message translates to:
  /// **'Tạo lại nhanh'**
  String get waterScheduleRecreate;

  /// Menu ba chấm: xóa thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Xóa thời gian biểu'**
  String get waterScheduleDelete;

  /// Thông báo nhỏ khi bật thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật. Hôm nay nhắc từ {time}'**
  String waterScheduleOnFrom(String time);

  /// Thông báo nhỏ khi bật mà hôm nay hết giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật. Nhắc từ ngày mai'**
  String get waterScheduleOnTomorrow;

  /// Thông báo nhỏ khi tắt thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt thời gian biểu uống nước'**
  String get waterScheduleOffSnack;

  /// Mục của màn thời gian biểu uống nước: các giờ của hôm nay để đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get waterScheduleTabToday;

  /// Mục của màn thời gian biểu uống nước: danh sách giờ để sửa.
  ///
  /// In vi, this message translates to:
  /// **'Các giờ'**
  String get waterScheduleTabSlots;

  /// Mục Hôm nay khi mọi giờ chỉ có từ ngày mai.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay không còn giờ nào. Từ mai nhắc đủ {count} giờ.'**
  String waterScheduleNoneToday(int count);

  /// Dòng thêm một giờ uống nước; tiêu đề màn thêm giờ.
  ///
  /// In vi, this message translates to:
  /// **'Thêm giờ'**
  String get waterScheduleAddSlot;

  /// Thay dòng Thêm giờ khi đã đủ 24 giờ.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 24 giờ một ngày.'**
  String get waterScheduleMaxSlots;

  /// Lời cuối màn thời gian biểu uống nước, không so sánh tổng với mức tham chiếu.
  ///
  /// In vi, this message translates to:
  /// **'Tham chiếu {liters} L/ngày (cả thức ăn). Lượng mỗi giờ do bạn chọn.'**
  String waterScheduleNote(String liters);

  /// Lời cuối màn thời gian biểu uống nước khi chưa có mức tham chiếu.
  ///
  /// In vi, this message translates to:
  /// **'Lượng mỗi giờ do bạn chọn.'**
  String get waterScheduleOwnAmounts;

  /// Thẻ báo ở đầu màn thời gian biểu uống nước khi nhắc giờ ở tab Tôi chưa bật.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ đang tắt nên tới giờ không có thông báo. Vẫn đánh dấu được ở đây.'**
  String get waterScheduleRemindersOff;

  /// Màn thời gian biểu uống nước khi đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được thời gian biểu'**
  String get waterScheduleLoadFailed;

  /// Tiêu đề màn Tạo nhanh thời gian biểu uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Tạo thời gian biểu'**
  String get waterCreateTitle;

  /// Nút lưu của màn Tạo nhanh.
  ///
  /// In vi, this message translates to:
  /// **'Tạo'**
  String get waterCreateAction;

  /// Tiêu đề màn Tạo lại nhanh.
  ///
  /// In vi, this message translates to:
  /// **'Tạo lại thời gian biểu'**
  String get waterRecreateTitle;

  /// Nút lưu của màn Tạo lại nhanh; nút xác nhận thay các giờ.
  ///
  /// In vi, this message translates to:
  /// **'Tạo lại'**
  String get waterRecreateAction;

  /// Tạo nhanh: giờ đầu.
  ///
  /// In vi, this message translates to:
  /// **'Từ'**
  String get waterCreateFrom;

  /// Tạo nhanh: giờ cuối.
  ///
  /// In vi, this message translates to:
  /// **'Đến'**
  String get waterCreateTo;

  /// Tạo nhanh: khoảng cách giữa hai giờ.
  ///
  /// In vi, this message translates to:
  /// **'Cách nhau'**
  String get waterCreateInterval;

  /// Tạo nhanh: một mức cách nhau, vd. "1,5 giờ".
  ///
  /// In vi, this message translates to:
  /// **'{hours} giờ'**
  String waterIntervalHours(String hours);

  /// Tạo nhanh, Thêm giờ, Sửa giờ: các mức chọn nhanh như màn Ghi nước.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi lần, chọn nhanh (ml)'**
  String get waterCreateAmount;

  /// Tạo nhanh: tiêu đề phần xem trước các giờ.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước'**
  String get waterCreatePreview;

  /// Tạo nhanh: xem trước khi chưa chọn lượng.
  ///
  /// In vi, this message translates to:
  /// **'{count} giờ'**
  String waterCreatePreviewCount(int count);

  /// Tạo nhanh: có giờ đã qua lúc này.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay nhắc từ {time}; các giờ đã qua tính từ ngày mai. Tạo xong vẫn sửa được từng giờ.'**
  String waterCreatePastNote(String time);

  /// Tạo nhanh: mọi giờ đã qua lúc này.
  ///
  /// In vi, this message translates to:
  /// **'Các giờ này hôm nay đã qua, nhắc từ ngày mai.'**
  String get waterCreateAllPastNote;

  /// Tạo nhanh: lỗi dưới dòng Đến.
  ///
  /// In vi, this message translates to:
  /// **'Giờ “Đến” sớm hơn giờ “Từ”.'**
  String get waterCreateToBeforeFrom;

  /// Thông báo nhỏ sau khi tạo.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo thời gian biểu uống nước. Hôm nay nhắc từ {time}.'**
  String waterCreatedFrom(String time);

  /// Thông báo nhỏ sau khi tạo mà hôm nay hết giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo thời gian biểu uống nước. Nhắc từ ngày mai.'**
  String get waterCreatedTomorrow;

  /// Hộp hỏi trước khi Tạo lại nhanh.
  ///
  /// In vi, this message translates to:
  /// **'Thay các giờ hiện có?'**
  String get waterRecreateConfirmTitle;

  /// Hộp hỏi trước khi Tạo lại nhanh.
  ///
  /// In vi, this message translates to:
  /// **'{old} giờ hiện có được thay bằng {count} giờ mới. Nước đã ghi vẫn ở Nhật ký.'**
  String waterRecreateConfirmBody(int old, int count);

  /// Thông báo nhỏ sau khi tạo lại.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo lại thời gian biểu. Hôm nay nhắc từ {time}.'**
  String waterRecreatedFrom(String time);

  /// Thông báo nhỏ sau khi tạo lại mà hôm nay hết giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã tạo lại thời gian biểu. Nhắc từ ngày mai.'**
  String get waterRecreatedTomorrow;

  /// Nút lưu của màn Thêm giờ.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get waterSlotAddAction;

  /// Tiêu đề màn sửa một giờ uống nước.
  ///
  /// In vi, this message translates to:
  /// **'Sửa giờ {time}'**
  String waterSlotEditTitle(String time);

  /// Thêm giờ, Sửa giờ: dòng giờ.
  ///
  /// In vi, this message translates to:
  /// **'Giờ uống'**
  String get waterSlotTime;

  /// Thêm giờ: giờ chưa chọn.
  ///
  /// In vi, this message translates to:
  /// **'Chọn giờ'**
  String get waterSlotPickTime;

  /// Thêm giờ, Sửa giờ: lỗi trùng giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đã có giờ {time}.'**
  String waterSlotDuplicate(String time);

  /// Thêm giờ, Sửa giờ: giờ mới đã qua lúc này.
  ///
  /// In vi, this message translates to:
  /// **'{time} hôm nay đã qua, tính từ ngày mai.'**
  String waterSlotPastNote(String time);

  /// Sửa giờ: nút bỏ.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ giờ này'**
  String get waterSlotRemove;

  /// Hộp hỏi trước khi bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ giờ {time}?'**
  String waterSlotRemoveTitle(String time);

  /// Hộp hỏi trước khi bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Từ hôm nay không còn giờ này. Nước đã ghi vẫn ở Nhật ký.'**
  String get waterSlotRemoveBody;

  /// Nút xác nhận bỏ một giờ.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ giờ'**
  String get waterSlotRemoveAction;

  /// Hộp hỏi trước khi xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa thời gian biểu uống nước?'**
  String get waterDeleteTitle;

  /// Hộp hỏi trước khi xóa.
  ///
  /// In vi, this message translates to:
  /// **'Các giờ và dấu đã uống bị xóa. Nước đã ghi vẫn ở Nhật ký.'**
  String get waterDeleteBody;

  /// Thông báo nhỏ sau khi xóa, kèm Hoàn tác.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa thời gian biểu uống nước'**
  String get waterDeletedSnack;

  /// Tôi → Nhắc giờ, dòng thời gian biểu uống nước khi đang bật.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật · {count} giờ mỗi ngày'**
  String remindersWaterOn(int count);

  /// Tôi → Nhắc giờ, dòng thời gian biểu uống nước khi đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt'**
  String get remindersWaterOff;

  /// Tôi → Nhắc giờ, dòng thời gian biểu uống nước khi chưa tạo.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có'**
  String get remindersWaterNone;

  /// Chi tiết chất: phần thứ ba của nút chọn chế độ (đặc tả nutrient-history-30d).
  ///
  /// In vi, this message translates to:
  /// **'30 ngày'**
  String get nutrientMode30Days;

  /// Chi tiết chất, 30 ngày: dòng cách tính dưới nút chọn.
  ///
  /// In vi, this message translates to:
  /// **'Trung bình {count} ngày có ghi, {from}–{to}'**
  String nutrientHistoryAverageRange(int count, String from, String to);

  /// Chi tiết chất, 30 ngày: không có ngày nào có ghi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có ngày nào có ghi, {from}–{to}'**
  String nutrientHistoryNoneRange(String from, String to);

  /// Chi tiết chất, 30 ngày: số trung bình mỗi ngày.
  ///
  /// In vi, this message translates to:
  /// **'{amount} {unit}/ngày'**
  String nutrientPerDay(String amount, String unit);

  /// Chi tiết chất, 30 ngày: số ngày vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Vượt giới hạn an toàn {count} ngày'**
  String nutrientHistoryOverDays(int count);

  /// Chi tiết chất, 30 ngày: chất có giới hạn nhưng không ngày nào vượt.
  ///
  /// In vi, this message translates to:
  /// **'Không ngày nào vượt giới hạn an toàn'**
  String get nutrientHistoryNoOverDays;

  /// Chi tiết chất: tiêu đề biểu đồ 30 ngày khi đang xem hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'30 ngày qua'**
  String get nutrient30DaysHeader;

  /// Chi tiết chất: tiêu đề biểu đồ 30 ngày khi xem ngày khác.
  ///
  /// In vi, this message translates to:
  /// **'30 ngày đến {day}'**
  String nutrient30DaysHeaderDay(String day);

  /// Chi tiết chất, 30 ngày: tiêu đề biểu đồ tổng khi có biểu đồ phần tính giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Tổng mọi nguồn'**
  String get nutrientHistoryTotalTitle;

  /// Chi tiết chất, 30 ngày: tiêu đề biểu đồ phần tính giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Phần tính vào giới hạn an toàn'**
  String get nutrientHistoryUlTitle;

  /// Chi tiết chất, 30 ngày: tiêu đề danh sách ngày vượt.
  ///
  /// In vi, this message translates to:
  /// **'Ngày vượt giới hạn an toàn'**
  String get nutrientHistoryOverListTitle;

  /// Chi tiết chất, 30 ngày: một dòng ngày vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'{amount} / {ul} {unit} · vượt {percent}%'**
  String nutrientHistoryOverRow(String amount, String ul, String unit, int percent);

  /// Chi tiết chất, 30 ngày: đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được nhật ký 30 ngày.'**
  String get nutrientHistoryLoadFailed;

  /// Chi tiết chất, 30 ngày: nhãn trợ năng của một cột.
  ///
  /// In vi, this message translates to:
  /// **'{day}: {amount} {unit}, thực phẩm {food}, bổ sung {supplement}'**
  String nutrientHistoryBarSemantics(String day, String amount, String unit, String food, String supplement);

  /// Chi tiết chất, 30 ngày: đuôi nhãn trợ năng của cột vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **', vượt giới hạn an toàn'**
  String get nutrientHistoryBarOver;

  /// Chi tiết chất, 30 ngày: nhãn trợ năng của ngày không ghi.
  ///
  /// In vi, this message translates to:
  /// **'{day}: không ghi'**
  String nutrientHistoryBarEmpty(String day);

  /// Chi tiết chất, 30 ngày: nhãn trợ năng của cột phần tính giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'{day}: tính vào giới hạn {amount} {unit}'**
  String nutrientHistoryUlBarSemantics(String day, String amount, String unit);

  /// Chi tiết chất, 30 ngày: tóm tắt biểu đồ cho trình đọc màn hình.
  ///
  /// In vi, this message translates to:
  /// **'Biểu đồ 30 ngày. Trung bình {average} {unit}. Cao nhất {max} {unit} ngày {day}.'**
  String nutrientHistorySummary(String average, String unit, String max, String day);

  /// Chi tiết chất, 30 ngày: đuôi tóm tắt khi có ngày vượt.
  ///
  /// In vi, this message translates to:
  /// **' {count} ngày vượt giới hạn an toàn.'**
  String nutrientHistorySummaryOver(int count);

  /// Tổng các chất theo lịch: tiêu đề màn của chủ máy (đặc tả tong-chat-theo-lich).
  ///
  /// In vi, this message translates to:
  /// **'Tổng các chất theo lịch'**
  String get totalsTitle;

  /// Tổng các chất theo lịch: tiêu đề màn của một người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Tổng các chất của {name}'**
  String totalsTitleOf(String name);

  /// Tổng các chất theo lịch: dòng mở màn ở Thời gian biểu và thời gian biểu của người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Tổng các chất theo lịch ({count})'**
  String totalsRow(int count);

  /// Tổng các chất theo lịch: ghi chú đầu màn.
  ///
  /// In vi, this message translates to:
  /// **'Theo lịch trong 7 ngày tới, không phải lượng đã uống. Chưa tính thức ăn.'**
  String get totalsNote;

  /// Tổng các chất theo lịch: câu thêm ở ghi chú khi có chất mà tổng khác nhau giữa các ngày.
  ///
  /// In vi, this message translates to:
  /// **'Ngày nào lịch khác nhau thì lấy ngày nhiều nhất.'**
  String get totalsNoteVaries;

  /// Tổng các chất theo lịch: câu thêm ở ghi chú khi không so giới hạn cho người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Lịch này không so với giới hạn an toàn.'**
  String get totalsNoLimits;

  /// Tổng các chất theo lịch: tiêu đề nhóm chất không vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Các chất ({count})'**
  String totalsSection(int count);

  /// Tổng các chất theo lịch: có sản phẩm chưa rõ lượng nên số là mức ít nhất; value gồm đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'Ít nhất {value}'**
  String totalsAtLeast(String value);

  /// Tổng các chất theo lịch: nhãn có chất này nhưng không đổi được ra lượng.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ lượng'**
  String get totalsUnknown;

  /// Tổng các chất theo lịch: tổng khác nhau giữa các ngày; số là của ngày nhiều nhất.
  ///
  /// In vi, this message translates to:
  /// **'Ngày nhiều nhất'**
  String get totalsMaxDay;

  /// Tổng các chất theo lịch: phần tính vào giới hạn khi khác lượng của chất; value gồm đơn vị.
  ///
  /// In vi, this message translates to:
  /// **'{value} tính vào giới hạn'**
  String totalsCounted(String value);

  /// Tổng các chất theo lịch: đơn vị của phần tính vào giới hạn của folate, vd. "µg axit folic".
  ///
  /// In vi, this message translates to:
  /// **'{unit} axit folic'**
  String totalsUnitFolicAcid(String unit);

  /// Tổng các chất theo lịch: đơn vị của phần tính vào giới hạn của vitamin A, vd. "µg retinol".
  ///
  /// In vi, this message translates to:
  /// **'{unit} retinol'**
  String totalsUnitRetinol(String unit);

  /// Tổng các chất theo lịch: trạng thái trống khi có lịch.
  ///
  /// In vi, this message translates to:
  /// **'Các sản phẩm trong lịch chưa có thành phần.'**
  String get totalsNoIngredients;

  /// Tổng các chất theo lịch: lỗi đọc.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được lịch uống.'**
  String get totalsLoadFailed;

  /// Chi tiết sản phẩm: tiêu đề mục chất trùng.
  ///
  /// In vi, this message translates to:
  /// **'Cũng có trong sản phẩm khác'**
  String get productOverlapTitle;

  /// Chi tiết sản phẩm: ghi chú mục chất trùng.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ xét sản phẩm đang có lịch uống.'**
  String get productOverlapNote;

  /// Chi tiết sản phẩm: một sản phẩm khác cũng có chất này.
  ///
  /// In vi, this message translates to:
  /// **'{name} · {amount} {unit}/khẩu phần'**
  String productOverlapOther(String name, String amount, String unit);

  /// Chọn khẩu phần: thẻ báo trước khi món làm tổng ngày vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Sau món này sẽ vượt giới hạn an toàn:'**
  String get foodPreviewTitle;

  /// Xem lại lịch uống (đặc tả dose-adherence): tiêu đề màn và dòng lối vào ở Thời gian biểu, tab Bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Xem lại lịch uống'**
  String get adherenceTitle;

  /// Xem lại lịch uống (đặc tả dose-adherence): nút chọn khoảng 30 ngày.
  ///
  /// In vi, this message translates to:
  /// **'30 ngày'**
  String get adherence30Days;

  /// Xem lại lịch uống (đặc tả dose-adherence): khoảng ngày đang xem (d/m).
  ///
  /// In vi, this message translates to:
  /// **'{from}–{to} · tính tới hôm qua'**
  String adherenceRange(String from, String to);

  /// Xem lại lịch uống (đặc tả dose-adherence): tổng của khoảng.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống {taken} / {due} lần đến hạn ({percent}%)'**
  String adherenceTotal(int taken, int due, int percent);

  /// Xem lại lịch uống (đặc tả dose-adherence): dòng phụ dưới tổng.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua {skipped} · Chưa đánh dấu {unmarked}'**
  String adherenceSub(int skipped, int unmarked);

  /// Xem lại lịch uống (đặc tả dose-adherence): số lần uống ghi ngoài lịch trong khoảng (không tính vào đến hạn).
  ///
  /// In vi, this message translates to:
  /// **'Ngoài lịch: {count} lần'**
  String adherenceExtra(int count);

  /// Xem lại lịch uống (đặc tả dose-adherence): hôm nay tính riêng, không vào tỷ lệ.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay: {marked} / {due} lần đã đánh dấu'**
  String adherenceToday(int marked, int due);

  /// Xem lại lịch uống (đặc tả dose-adherence): tiêu đề mục các lịch.
  ///
  /// In vi, this message translates to:
  /// **'Theo lịch'**
  String get adherenceBySchedule;

  /// Xem lại lịch uống (đặc tả dose-adherence): số của một lịch.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống {taken} · Bỏ qua {skipped} · Chưa {unmarked}'**
  String adherenceRowCounts(int taken, int skipped, int unmarked);

  /// Xem lại lịch uống (đặc tả dose-adherence): lịch đã kết thúc trong khoảng (d/m).
  ///
  /// In vi, this message translates to:
  /// **'Đã kết thúc {day}'**
  String adherenceEnded(String day);

  /// Xem lại lịch uống (đặc tả dose-adherence): khoảng tạm dừng trong khoảng xem (d/m).
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng {from}–{to}'**
  String adherencePaused(String from, String to);

  /// Xem lại lịch uống (đặc tả dose-adherence): lịch đang tạm dừng.
  ///
  /// In vi, this message translates to:
  /// **'Đang tạm dừng'**
  String get adherencePausedNow;

  /// Xem lại lịch uống (đặc tả dose-adherence): chú giải ô đã uống.
  ///
  /// In vi, this message translates to:
  /// **'Đã uống'**
  String get adherenceLegendTaken;

  /// Xem lại lịch uống (đặc tả dose-adherence): chú giải ô bỏ qua.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get adherenceLegendSkipped;

  /// Xem lại lịch uống (đặc tả dose-adherence): chú giải ô chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh dấu'**
  String get adherenceLegendUnmarked;

  /// Xem lại lịch uống (đặc tả dose-adherence): chú giải ô không đến hạn.
  ///
  /// In vi, this message translates to:
  /// **'Không đến hạn'**
  String get adherenceLegendNotDue;

  /// Xem lại lịch uống (đặc tả dose-adherence): trình đọc màn hình, một ô; day là "thứ d/m".
  ///
  /// In vi, this message translates to:
  /// **'{day}: đã uống'**
  String adherenceCellTaken(String day);

  /// Xem lại lịch uống (đặc tả dose-adherence): trình đọc màn hình, một ô.
  ///
  /// In vi, this message translates to:
  /// **'{day}: bỏ qua'**
  String adherenceCellSkipped(String day);

  /// Xem lại lịch uống (đặc tả dose-adherence): trình đọc màn hình, ô không chạm được (quá 7 ngày hoặc lịch không giờ cố định).
  ///
  /// In vi, this message translates to:
  /// **'{day}: chưa đánh dấu'**
  String adherenceCellUnmarked(String day);

  /// Xem lại lịch uống (đặc tả dose-adherence): trình đọc màn hình, ô chạm được.
  ///
  /// In vi, this message translates to:
  /// **'{day}: chưa đánh dấu, chạm để đánh dấu'**
  String adherenceCellUnmarkedTap(String day);

  /// Xem lại lịch uống (đặc tả dose-adherence): trình đọc màn hình, một ô.
  ///
  /// In vi, this message translates to:
  /// **'{day}: không đến hạn'**
  String adherenceCellNotDue(String day);

  /// Xem lại lịch uống (đặc tả dose-adherence): trạng thái trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch uống nào trong {days} ngày qua.'**
  String adherenceEmpty(int days);

  /// Xem lại lịch uống (đặc tả dose-adherence): lỗi đọc.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được lịch uống.'**
  String get adherenceLoadFailed;

  /// Tab Bổ sung: tiêu đề danh sách sản phẩm (bộ lọc kho bên dưới; đặc tả stock-overview-expiry).
  ///
  /// In vi, this message translates to:
  /// **'Sản phẩm'**
  String get supplementsProductsHeader;

  /// Tab Bổ sung, bộ lọc danh sách Sản phẩm (thiết kế stock-overview-expiry, đổi 20/12/2026): mọi sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get stockFilterAll;

  /// Tab Bổ sung, bộ lọc danh sách Sản phẩm: sản phẩm có lịch của người nhà (khi bật kho dùng chung).
  ///
  /// In vi, this message translates to:
  /// **'Dùng chung ({count})'**
  String stockFilterShared(int count);

  /// Tab Bổ sung, bộ lọc danh sách Sản phẩm (đặc tả stock-overview-expiry): sản phẩm sắp hết.
  ///
  /// In vi, this message translates to:
  /// **'Sắp hết ({count})'**
  String stockGroupLow(int count);

  /// Tab Bổ sung, bộ lọc danh sách Sản phẩm: sản phẩm có hộp hạn tháng này hoặc tháng sau.
  ///
  /// In vi, this message translates to:
  /// **'Sắp hết hạn ({count})'**
  String stockGroupExpiring(int count);

  /// Tab Bổ sung, bộ lọc danh sách Sản phẩm: sản phẩm có hộp còn số đã qua tháng hết hạn.
  ///
  /// In vi, this message translates to:
  /// **'Đã hết hạn ({count})'**
  String stockGroupExpired(int count);

  /// Thẻ sản phẩm (đặc tả stock-overview-expiry): sản phẩm chưa thêm hộp nào.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hộp'**
  String get stockNoBoxes;

  /// Thẻ sản phẩm khi lọc theo hạn (đặc tả stock-overview-expiry): dòng hộp của nhóm hạn dùng: số hộp cùng tháng hết hạn, tổng số còn, tháng (MM/yyyy).
  ///
  /// In vi, this message translates to:
  /// **'{count} hộp còn {amount} {unit} · hạn {month}'**
  String stockExpiryGroupLine(int count, String amount, String unit, String month);

  /// Chi tiết sản phẩm, mục Kho: mở danh sách hộp đã dùng hết (đặc tả stock-overview-expiry).
  ///
  /// In vi, this message translates to:
  /// **'Hộp đã dùng hết ({count})'**
  String finishedBoxesRow(int count);

  /// Tiêu đề màn lịch sử hộp (đặc tả stock-overview-expiry).
  ///
  /// In vi, this message translates to:
  /// **'Hộp đã dùng hết'**
  String get finishedBoxesTitle;

  /// Màn Hộp đã dùng hết: ngày thêm (dd/MM/yyyy) và ngày dùng hết (dd/MM).
  ///
  /// In vi, this message translates to:
  /// **'Thêm {added} · dùng hết {finished}'**
  String finishedBoxAdded(String added, String finished);

  /// Màn Hộp đã dùng hết: hộp cũ chưa có ngày dùng hết.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {added} · chưa rõ ngày dùng hết'**
  String finishedBoxAddedUnknown(String added);

  /// Màn Hộp đã dùng hết: số ngày dùng một hộp.
  ///
  /// In vi, this message translates to:
  /// **'{days} ngày'**
  String finishedBoxDays(int days);

  /// Màn Hộp đã dùng hết: tháng hết hạn (MM/yyyy).
  ///
  /// In vi, this message translates to:
  /// **'hạn {month}'**
  String finishedBoxExpiry(String month);

  /// Màn Hộp đã dùng hết: đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được danh sách hộp.'**
  String get finishedBoxesLoadFailed;

  /// Thông báo "Có hộp tới tháng hết hạn": một dòng mỗi hộp, tên sản phẩm và tháng hết hạn (MM/yyyy); luôn hiện tên như thông báo sắp hết (quyết định 11/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'{name} · hạn {month}'**
  String expiryNotifLine(String name, String month);

  /// Xuất báo cáo CSV: dòng ở Quyền riêng tư và tiêu đề màn
  ///
  /// In vi, this message translates to:
  /// **'Xuất báo cáo'**
  String get reportExport;

  /// Xuất báo cáo CSV: dòng phụ ở Quyền riêng tư
  ///
  /// In vi, this message translates to:
  /// **'Tệp CSV theo khoảng ngày, mở bằng bảng tính.'**
  String get reportExportSubtitle;

  /// Xuất báo cáo CSV: tiêu đề nhóm chọn khoảng; cũng là nhãn dòng khoảng ngày trong tệp
  ///
  /// In vi, this message translates to:
  /// **'Khoảng ngày'**
  String get reportRangeHeader;

  /// Xuất báo cáo CSV: thẻ chọn 7 ngày tới hôm nay
  ///
  /// In vi, this message translates to:
  /// **'7 ngày'**
  String get reportRange7;

  /// Xuất báo cáo CSV: thẻ chọn 14 ngày tới hôm nay
  ///
  /// In vi, this message translates to:
  /// **'14 ngày'**
  String get reportRange14;

  /// Xuất báo cáo CSV: thẻ chọn 30 ngày tới hôm nay
  ///
  /// In vi, this message translates to:
  /// **'30 ngày'**
  String get reportRange30;

  /// Xuất báo cáo CSV: thẻ tự chọn ngày đầu, ngày cuối
  ///
  /// In vi, this message translates to:
  /// **'Tự chọn'**
  String get reportRangeCustom;

  /// Xuất báo cáo CSV: khoảng đang chọn
  ///
  /// In vi, this message translates to:
  /// **'{from} – {to} ({count} ngày)'**
  String reportRangeLine(String from, String to, int count);

  /// Xuất báo cáo CSV: dòng chọn ngày đầu (tự chọn)
  ///
  /// In vi, this message translates to:
  /// **'Từ ngày'**
  String get reportFromDate;

  /// Xuất báo cáo CSV: dòng chọn ngày cuối (tự chọn)
  ///
  /// In vi, this message translates to:
  /// **'Tới ngày'**
  String get reportToDate;

  /// Xuất báo cáo CSV: khi chọn quá 30 ngày, đầu kia tự dời
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 30 ngày.'**
  String get reportMaxDaysNote;

  /// Xuất báo cáo CSV: khoảng không có ghi; cũng ghi trong tệp
  ///
  /// In vi, this message translates to:
  /// **'Không có ngày nào được ghi trong khoảng này.'**
  String get reportNoLoggedDays;

  /// Xuất báo cáo CSV: tiêu đề nhóm nội dung tệp
  ///
  /// In vi, this message translates to:
  /// **'Tệp gồm'**
  String get reportContentsHeader;

  /// Xuất báo cáo CSV: nội dung tệp
  ///
  /// In vi, this message translates to:
  /// **'Vi chất theo ngày, so với mức khuyến nghị và giới hạn an toàn'**
  String get reportContentsNutrients;

  /// Xuất báo cáo CSV: nội dung tệp; cũng là tiêu đề phần trong tệp
  ///
  /// In vi, this message translates to:
  /// **'Trung bình các ngày có ghi'**
  String get reportContentsAverage;

  /// Xuất báo cáo CSV: nội dung tệp khi hiện số calo
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng, đạm, béo, carb'**
  String get reportContentsEnergy;

  /// Xuất báo cáo CSV: nội dung tệp khi ẩn số calo
  ///
  /// In vi, this message translates to:
  /// **'Đạm, béo, carb'**
  String get reportContentsMacros;

  /// Xuất báo cáo CSV: nội dung tệp
  ///
  /// In vi, this message translates to:
  /// **'Lần uống bổ sung, món đã ghi'**
  String get reportContentsDosesFoods;

  /// Xuất báo cáo CSV: nội dung tệp
  ///
  /// In vi, this message translates to:
  /// **'Nước uống, buổi tập'**
  String get reportContentsWaterWorkouts;

  /// Xuất báo cáo CSV: ghi chú dưới nội dung tệp
  ///
  /// In vi, this message translates to:
  /// **'Không có tên bạn trong tệp.'**
  String get reportNoName;

  /// Xuất báo cáo CSV: hướng dẫn mở tệp
  ///
  /// In vi, this message translates to:
  /// **'Mở bằng Excel tiếng Việt mà số bị lệch cột: dùng Dữ liệu → Từ văn bản, chọn dấu phẩy ngăn cột.'**
  String get reportExcelHint;

  /// Xuất báo cáo CSV: nút xuất
  ///
  /// In vi, this message translates to:
  /// **'Xuất CSV'**
  String get reportExportAction;

  /// Xuất báo cáo CSV: tiêu đề hộp thoại tệp không mã hóa
  ///
  /// In vi, this message translates to:
  /// **'Xuất báo cáo?'**
  String get reportExportDialogTitle;

  /// Xuất báo cáo CSV: thanh báo sau khi lưu
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu báo cáo.'**
  String get reportSaved;

  /// Xuất báo cáo CSV: thanh báo lỗi ghi
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được báo cáo. Thử lại, hoặc chọn chỗ lưu khác.'**
  String get reportSaveFailed;

  /// Xuất báo cáo CSV: đọc nhật ký lỗi
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được nhật ký. Thử lại.'**
  String get reportLoadFailed;

  /// Xuất báo cáo CSV, chữ trong tệp: dòng đầu
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo WholeWell'**
  String get reportCsvTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: nhãn
  ///
  /// In vi, this message translates to:
  /// **'Ngày xuất'**
  String get reportCsvExportedOn;

  /// Xuất báo cáo CSV, chữ trong tệp: nhãn
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản dữ liệu'**
  String get reportCsvPackVersion;

  /// Xuất báo cáo CSV, chữ trong tệp: nhãn
  ///
  /// In vi, this message translates to:
  /// **'Nhóm tham chiếu'**
  String get reportCsvReferenceGroup;

  /// Xuất báo cáo CSV, chữ trong tệp: nhãn
  ///
  /// In vi, this message translates to:
  /// **'Chế độ thận trọng'**
  String get reportCsvCautionMode;

  /// Xuất báo cáo CSV, chữ trong tệp: nhãn
  ///
  /// In vi, this message translates to:
  /// **'Nguồn'**
  String get reportCsvSources;

  /// Xuất báo cáo CSV, chữ trong tệp: tên tổ chức nguồn (giữ nguyên tên riêng)
  ///
  /// In vi, this message translates to:
  /// **'NASEM; Dietary Guidelines 2025–2030; Physical Activity Guidelines, bản 2'**
  String get reportCsvSourcesValue;

  /// Xuất báo cáo CSV, chữ trong tệp: nhãn
  ///
  /// In vi, this message translates to:
  /// **'Ghi chú'**
  String get reportCsvNote;

  /// Xuất báo cáo CSV, chữ trong tệp: ô trống nghĩa là gì, tổng tính những gì
  ///
  /// In vi, this message translates to:
  /// **'Ô trống là app chưa có số liệu, không có nghĩa là bằng 0. Tổng và cột Vượt giới hạn chỉ tính phần đã có số liệu; trung bình chia cho số ngày có ghi.'**
  String get reportCsvNoteValue;

  /// Xuất báo cáo CSV, chữ trong tệp: giá trị Có
  ///
  /// In vi, this message translates to:
  /// **'Có'**
  String get reportCsvYes;

  /// Xuất báo cáo CSV, chữ trong tệp: giá trị Không
  ///
  /// In vi, this message translates to:
  /// **'Không'**
  String get reportCsvNo;

  /// Xuất báo cáo CSV, chữ trong tệp: cột Vượt giới hạn khi chưa có số liệu để so
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ'**
  String get reportCsvUnknown;

  /// Xuất báo cáo CSV, chữ trong tệp: nhóm tham chiếu không theo giới
  ///
  /// In vi, this message translates to:
  /// **'Người lớn'**
  String get reportCsvAdult;

  /// Xuất báo cáo CSV, chữ trong tệp: tuổi của nhóm tham chiếu
  ///
  /// In vi, this message translates to:
  /// **'{min}–{max} tuổi'**
  String reportCsvAgeRange(int min, int max);

  /// Xuất báo cáo CSV, chữ trong tệp: tuổi của nhóm tham chiếu không có mốc trên
  ///
  /// In vi, this message translates to:
  /// **'từ {min} tuổi'**
  String reportCsvAgeFrom(int min);

  /// Xuất báo cáo CSV, chữ trong tệp: tiêu đề phần
  ///
  /// In vi, this message translates to:
  /// **'Vi chất theo ngày'**
  String get reportCsvDailyTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, ngăn bằng dấu phẩy, đúng 14 cột
  ///
  /// In vi, this message translates to:
  /// **'Ngày,Chất,Đơn vị,Tổng mọi nguồn,Từ thực phẩm,Từ bổ sung,Mức khuyến nghị,% mức khuyến nghị,Ước tính,Phần tính giới hạn,Giới hạn an toàn,Vượt giới hạn,Chất tính giới hạn,Đơn vị giới hạn'**
  String get reportCsvDailyHeader;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột ở chế độ thận trọng, đúng 14 cột
  ///
  /// In vi, this message translates to:
  /// **'Ngày,Chất,Đơn vị,Tổng mọi nguồn,Từ thực phẩm,Từ bổ sung,Mức tham chiếu,% mức tham chiếu,Ước tính,Phần tính giới hạn,Giới hạn an toàn,Vượt giới hạn,Chất tính giới hạn,Đơn vị giới hạn'**
  String get reportCsvDailyHeaderCaution;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, đúng 6 cột
  ///
  /// In vi, this message translates to:
  /// **'Chất,Đơn vị,Trung bình mỗi ngày,Số ngày có ghi,Số ngày vượt giới hạn,Số ngày có số liệu'**
  String get reportCsvAverageHeader;

  /// Xuất báo cáo CSV, chữ trong tệp: tiêu đề phần
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng và đa lượng theo ngày'**
  String get reportCsvEnergyTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, đúng 8 cột; cột thứ hai và thứ bảy về năng lượng (bỏ khi ẩn số calo)
  ///
  /// In vi, this message translates to:
  /// **'Ngày,Năng lượng (kcal),Đạm (g),Béo (g),Carb (g),Chất xơ (g),Số món chưa rõ năng lượng,Số món chưa rõ đạm/béo/carb'**
  String get reportCsvEnergyHeader;

  /// Xuất báo cáo CSV, chữ trong tệp: tiêu đề phần
  ///
  /// In vi, this message translates to:
  /// **'Lần uống bổ sung'**
  String get reportCsvDosesTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, đúng 4 cột
  ///
  /// In vi, this message translates to:
  /// **'Ngày giờ,Sản phẩm,Số khẩu phần,Loại'**
  String get reportCsvDosesHeader;

  /// Xuất báo cáo CSV, chữ trong tệp: loại lần uống
  ///
  /// In vi, this message translates to:
  /// **'Theo lịch'**
  String get reportCsvDoseScheduled;

  /// Xuất báo cáo CSV, chữ trong tệp: loại lần uống
  ///
  /// In vi, this message translates to:
  /// **'Uống thêm'**
  String get reportCsvDoseExtra;

  /// Xuất báo cáo CSV, chữ trong tệp: loại lần uống
  ///
  /// In vi, this message translates to:
  /// **'Ngoài lịch'**
  String get reportCsvDoseOneOff;

  /// Xuất báo cáo CSV, chữ trong tệp: tiêu đề phần
  ///
  /// In vi, this message translates to:
  /// **'Món đã ghi'**
  String get reportCsvFoodsTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, đúng 6 cột
  ///
  /// In vi, this message translates to:
  /// **'Ngày giờ,Bữa,Món,Lượng,Đơn vị,Ước tính'**
  String get reportCsvFoodsHeader;

  /// Xuất báo cáo CSV, chữ trong tệp: tiêu đề phần
  ///
  /// In vi, this message translates to:
  /// **'Nước uống'**
  String get reportCsvWaterTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, đúng 2 cột
  ///
  /// In vi, this message translates to:
  /// **'Ngày,Tổng (ml)'**
  String get reportCsvWaterHeader;

  /// Xuất báo cáo CSV, chữ trong tệp: tiêu đề phần
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập'**
  String get reportCsvWorkoutsTitle;

  /// Xuất báo cáo CSV, chữ trong tệp: tên cột, đúng 5 cột
  ///
  /// In vi, this message translates to:
  /// **'Ngày giờ,Hoạt động,Phút,Mức gắng sức,Tăng cơ'**
  String get reportCsvWorkoutsHeader;

  /// Món nhà nấu (đặc tả home-recipes): dòng ở Ghi món và tiêu đề màn tạo
  ///
  /// In vi, this message translates to:
  /// **'Tạo món nhà nấu'**
  String get homeRecipeCreate;

  /// Món nhà nấu (đặc tả home-recipes): tiêu đề màn sửa
  ///
  /// In vi, this message translates to:
  /// **'Sửa món nhà nấu'**
  String get homeRecipeEditTitle;

  /// Món nhà nấu (đặc tả home-recipes): ô tên món
  ///
  /// In vi, this message translates to:
  /// **'Tên món'**
  String get homeRecipeName;

  /// Món nhà nấu (đặc tả home-recipes): lỗi tên trống
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên món.'**
  String get homeRecipeNameRequired;

  /// Món nhà nấu (đặc tả home-recipes): tiêu đề nhóm nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu ({count})'**
  String homeRecipeIngredients(int count);

  /// Món nhà nấu (đặc tả home-recipes): lượng của một nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'{grams} g'**
  String homeRecipeGrams(String grams);

  /// Món nhà nấu (đặc tả home-recipes): dòng thêm nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu'**
  String get homeRecipeAddIngredient;

  /// Món nhà nấu: mục menu đổi chỗ nguyên liệu với dòng trên
  ///
  /// In vi, this message translates to:
  /// **'Chuyển lên'**
  String get homeRecipeMoveUp;

  /// Món nhà nấu: mục menu đổi chỗ nguyên liệu với dòng dưới
  ///
  /// In vi, this message translates to:
  /// **'Chuyển xuống'**
  String get homeRecipeMoveDown;

  /// Món nhà nấu (đặc tả home-recipes): chưa có nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Thêm ít nhất một nguyên liệu.'**
  String get homeRecipeNeedIngredient;

  /// Món nhà nấu (đặc tả home-recipes): tổng gam nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Tổng {grams} g nguyên liệu sống'**
  String homeRecipeTotalGrams(String grams);

  /// Món nhà nấu (đặc tả home-recipes): ô số phần
  ///
  /// In vi, this message translates to:
  /// **'Chia mấy phần'**
  String get homeRecipeServings;

  /// Món nhà nấu (đặc tả home-recipes): lỗi số phần
  ///
  /// In vi, this message translates to:
  /// **'Số phần từ 0,5 đến 50.'**
  String get homeRecipeServingsInvalid;

  /// Món nhà nấu (đặc tả home-recipes): lỗi gam
  ///
  /// In vi, this message translates to:
  /// **'Lượng từ 1 đến 10.000 g.'**
  String get homeRecipeGramsInvalid;

  /// Món nhà nấu (đặc tả home-recipes): quá nhiều nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 40 nguyên liệu.'**
  String get homeRecipeTooMany;

  /// Tìm nguyên liệu: dòng đầu danh sách, các nguyên liệu đã thêm trong lượt này theo thứ tự thêm (đặc tả bot-thao-tac-thua, mục C).
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {count}: {names}'**
  String homeRecipeAddedLine(int count, String names);

  /// Món nhà nấu (đặc tả home-recipes): tiêu đề xem trước một phần
  ///
  /// In vi, this message translates to:
  /// **'Một phần ({grams} g)'**
  String homeRecipePreviewHeader(String grams);

  /// Món nhà nấu (đặc tả home-recipes): dòng năng lượng trong xem trước
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng'**
  String get homeRecipeEnergy;

  /// Món nhà nấu (đặc tả home-recipes): số năng lượng
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal'**
  String homeRecipeKcal(String kcal);

  /// Món nhà nấu, Khẩu phần: một số trong phần xem trước mới chỉ cộng được nguyên liệu đã có số
  ///
  /// In vi, this message translates to:
  /// **'Có nguyên liệu chưa đủ số, nên số thật có thể cao hơn.'**
  String get homeRecipePartialNote;

  /// Món nhà nấu: dòng phụ của nguyên liệu mà nguồn thiếu số; {amounts} là năng lượng, đạm, béo, carb
  ///
  /// In vi, this message translates to:
  /// **'Chưa có số {amounts}'**
  String homeRecipeItemNoData(String amounts);

  /// Món nhà nấu (đặc tả home-recipes): ghi chú cách tính
  ///
  /// In vi, this message translates to:
  /// **'Số tính từ nguyên liệu sống trong thư viện, chưa tính thay đổi khi nấu.'**
  String get homeRecipeRawNote;

  /// Món nhà nấu (đặc tả home-recipes): ô tìm nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Tìm nguyên liệu'**
  String get homeRecipeSearchHint;

  /// Món nhà nấu (đặc tả home-recipes): tìm không thấy
  ///
  /// In vi, this message translates to:
  /// **'Không thấy nguyên liệu nào khớp.'**
  String get homeRecipeNoMatch;

  /// Món nhà nấu (đặc tả home-recipes): ô gam trong bảng thêm nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Lượng'**
  String get homeRecipeAmount;

  /// Món nhà nấu (đặc tả home-recipes): chọn khẩu phần của nguyên liệu, đổi ra gam
  ///
  /// In vi, this message translates to:
  /// **'Hoặc theo khẩu phần'**
  String get homeRecipeByPortion;

  /// Món nhà nấu (đặc tả home-recipes): một khẩu phần của nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'{label} ({grams} g)'**
  String homeRecipePortionGrams(String label, String grams);

  /// Món nhà nấu (đặc tả home-recipes): nút thêm nguyên liệu
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get homeRecipeAddAction;

  /// Món nhà nấu (đặc tả home-recipes): nhóm kết quả ở Ghi món
  ///
  /// In vi, this message translates to:
  /// **'Món nhà nấu'**
  String get homeRecipeGroup;

  /// Món nhà nấu (đặc tả home-recipes): nhóm kết quả thư viện khi có món nhà nấu
  ///
  /// In vi, this message translates to:
  /// **'Thư viện'**
  String get homeRecipeLibraryGroup;

  /// Món nhà nấu (đặc tả home-recipes): dòng phụ của món nhà nấu
  ///
  /// In vi, this message translates to:
  /// **'{servings} phần'**
  String homeRecipeRowSubtitle(String servings);

  /// Món nhà nấu (đặc tả home-recipes): món có nguyên liệu bị bỏ khỏi thư viện
  ///
  /// In vi, this message translates to:
  /// **'Có nguyên liệu không còn trong thư viện: {names}. Sửa món để ghi tiếp.'**
  String homeRecipeMissing(String names);

  /// Món nhà nấu (đặc tả home-recipes): mở màn sửa món
  ///
  /// In vi, this message translates to:
  /// **'Sửa món'**
  String get homeRecipeEditAction;

  /// Chọn khẩu phần của món Việt mẫu (đặc tả home-recipe-from-template): dòng chép công thức sang Món nhà nấu
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh nguyên liệu cho nhà mình'**
  String get homeRecipeFromTemplate;

  /// Chọn khẩu phần của món Việt mẫu (đặc tả home-recipe-from-template): dòng phụ
  ///
  /// In vi, this message translates to:
  /// **'Chép công thức sang Món nhà nấu để sửa gam.'**
  String get homeRecipeFromTemplateHint;

  /// Tên điền sẵn khi chép món Việt mẫu sang Món nhà nấu (đặc tả home-recipe-from-template)
  ///
  /// In vi, this message translates to:
  /// **'{name} nhà mình'**
  String homeRecipeFromTemplateName(String name);

  /// Menu của dòng món nhà nấu (đặc tả home-recipe-from-template): tạo món mới chép từ món này
  ///
  /// In vi, this message translates to:
  /// **'Nhân bản'**
  String get homeRecipeDuplicate;

  /// Tên điền sẵn khi nhân bản món nhà nấu (đặc tả home-recipe-from-template)
  ///
  /// In vi, this message translates to:
  /// **'{name} (bản sao)'**
  String homeRecipeDuplicateName(String name);

  /// Món nhà nấu (đặc tả home-recipes): dòng phụ của nguyên liệu bị bỏ khỏi thư viện
  ///
  /// In vi, this message translates to:
  /// **'Không còn trong thư viện'**
  String get homeRecipeMissingItem;

  /// Thẻ Vận động ở Hôm nay khi đang xem tuần này (activity-weekly); range là "08/12–14/12".
  ///
  /// In vi, this message translates to:
  /// **'Vận động tuần này · {range}'**
  String activityCardTitle(String range);

  /// Thẻ Vận động khi đang xem ngày của tuần khác.
  ///
  /// In vi, this message translates to:
  /// **'Vận động · {range}'**
  String activityCardTitleOther(String range);

  /// Số chính: phút vừa cộng phút mạnh tính gấp đôi.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút vận động vừa (tương đương)'**
  String activityModerateEquivalent(String minutes);

  /// Số ngày có buổi tập tăng cơ trong tuần so với mức khuyến nghị.
  ///
  /// In vi, this message translates to:
  /// **'Tập tăng cơ {days} / {target} ngày'**
  String activityStrengthDays(String days, String target);

  /// Thẻ Vận động khi tuần chưa có buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Chưa ghi buổi tập nào tuần này.'**
  String get activityCardEmpty;

  /// Trình đọc màn hình đọc thanh phút vận động.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút vận động vừa tương đương, mức khuyến nghị {low} đến {high} phút mỗi tuần'**
  String activityBarSemantics(String minutes, String low, String high);

  /// Tiêu đề màn Vận động theo tuần.
  ///
  /// In vi, this message translates to:
  /// **'Vận động'**
  String get activityScreenTitle;

  /// Đầu phần tuần này ở màn Vận động.
  ///
  /// In vi, this message translates to:
  /// **'Tuần này · {range}'**
  String activityThisWeek(String range);

  /// Phút vừa và phút mạnh của tuần.
  ///
  /// In vi, this message translates to:
  /// **'Vừa {moderate} phút · Mạnh {vigorous} phút'**
  String activityMinutesDetail(String moderate, String vigorous);

  /// Câu mức khuyến nghị theo Physical Activity Guidelines bản 2; số đọc từ gói dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Mức khuyến nghị cho người lớn: {moderateLow}–{moderateHigh} phút vận động vừa mỗi tuần, hoặc {vigorousLow}–{vigorousHigh} phút vận động mạnh, hoặc kết hợp hai mức tương đương. 1 phút mạnh tính bằng 2 phút vừa. Tập tăng cơ từ {days} ngày mỗi tuần.'**
  String activityGuideline(
    String moderateLow,
    String moderateHigh,
    String vigorousLow,
    String vigorousHigh,
    String days,
  );

  /// Đầu danh sách buổi tập của tuần này.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập tuần này'**
  String get activityWorkoutsThisWeek;

  /// Thứ và ngày của buổi tập, vd. "T2 08/12".
  ///
  /// In vi, this message translates to:
  /// **'{weekday} {date}'**
  String activityWorkoutDate(String weekday, String date);

  /// Số phút của buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút'**
  String activityWorkoutMinutes(String minutes);

  /// Buổi tập nhẹ: không tính vào phút vận động.
  ///
  /// In vi, this message translates to:
  /// **'nhẹ · không tính vào phút'**
  String get activityIntensityLight;

  /// Mức gắng sức vừa.
  ///
  /// In vi, this message translates to:
  /// **'vừa'**
  String get activityIntensityModerate;

  /// Mức gắng sức mạnh.
  ///
  /// In vi, this message translates to:
  /// **'mạnh'**
  String get activityIntensityVigorous;

  /// Màn Vận động: buổi chỉ tập tăng cơ (tạ, chống đẩy) tính ngày tập tăng cơ, không tính vào phút vừa, mạnh (Physical Activity Guidelines; chủ dự án duyệt 17/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'tăng cơ · không tính vào phút'**
  String get activityStrengthOnlyTag;

  /// Buổi tập tăng cơ.
  ///
  /// In vi, this message translates to:
  /// **'tăng cơ'**
  String get activityStrengthTag;

  /// Đầu phần các tuần trước ở màn Vận động.
  ///
  /// In vi, this message translates to:
  /// **'{count} tuần trước'**
  String activityPastWeeks(int count);

  /// Tóm tắt một tuần trước: phút vừa tương đương và số ngày tập tăng cơ.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút · tăng cơ {days}'**
  String activityPastWeekSummary(String minutes, String days);

  /// Tuần trước không có buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Không có buổi tập'**
  String get activityPastWeekNone;

  /// Màn Vận động khi 5 tuần chưa có buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có buổi tập nào. Ghi buổi tập bằng nút Ghi ở Hôm nay.'**
  String get activityScreenEmpty;

  /// Màn Vận động đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được buổi tập.'**
  String get activityLoadFailed;

  /// Công tắc thẻ Vận động ở Tôi → Hiển thị.
  ///
  /// In vi, this message translates to:
  /// **'Vận động tuần này'**
  String get displayShowActivityCard;

  /// Mô tả công tắc thẻ Vận động.
  ///
  /// In vi, this message translates to:
  /// **'Phút vận động vừa trong tuần và số ngày tập tăng cơ.'**
  String get displayShowActivityCardHint;

  /// Tiêu đề màn Lịch tập; dòng mở màn ở Vận động và Nhắc giờ.
  ///
  /// In vi, this message translates to:
  /// **'Lịch tập'**
  String get planListTitle;

  /// Tiêu đề màn Thêm lịch tập; nút nổi ở màn Lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Thêm lịch tập'**
  String get planAddTitle;

  /// Tiêu đề màn Sửa lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lịch tập'**
  String get planEditTitle;

  /// Tiêu đề màn Chọn hoạt động của lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hoạt động'**
  String get planPickActivityTitle;

  /// Lịch tập: nhóm buổi của hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get planGroupToday;

  /// Lịch tập: nhóm buổi chưa đánh dấu của 7 ngày trước.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đánh dấu'**
  String get planGroupUnmarked;

  /// Lịch tập: nhóm các lịch.
  ///
  /// In vi, this message translates to:
  /// **'Các lịch'**
  String get planGroupPlans;

  /// Lịch tập: nhóm tổng theo lịch của tuần này.
  ///
  /// In vi, this message translates to:
  /// **'Theo lịch tuần này (dự kiến)'**
  String get planGroupWeek;

  /// Buổi theo lịch: giờ và tên lịch.
  ///
  /// In vi, this message translates to:
  /// **'{time} · {name}'**
  String planSessionHeader(String time, String name);

  /// Buổi chưa đánh dấu của ngày trước: thứ ngày, giờ, tên lịch.
  ///
  /// In vi, this message translates to:
  /// **'{day} · {time} · {name}'**
  String planSessionHeaderDay(String day, String time, String name);

  /// Một hoạt động của buổi theo lịch và số phút.
  ///
  /// In vi, this message translates to:
  /// **'{activity} · {minutes} phút'**
  String planItemLine(String activity, int minutes);

  /// Số hoạt động và tổng phút của lịch hay buổi theo lịch; cũng là dòng dưới của thông báo Đến giờ tập.
  ///
  /// In vi, this message translates to:
  /// **'{count} hoạt động · {minutes} phút'**
  String planCountLine(int count, int minutes);

  /// Nút ghi buổi theo lịch đúng dự kiến.
  ///
  /// In vi, this message translates to:
  /// **'Đã tập'**
  String get planDoneAction;

  /// Nút ghi buổi theo lịch khi chưa tới giờ buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Tập sớm?'**
  String get planEarlyAction;

  /// Menu của buổi theo lịch: mở bảng Ghi buổi tập.
  ///
  /// In vi, this message translates to:
  /// **'Ghi khác dự kiến…'**
  String get planLogDifferent;

  /// Menu của buổi theo lịch: bỏ qua buổi.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get planSkipAction;

  /// Buổi đã bỏ qua: trả về chưa đánh dấu.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu lại'**
  String get planUnskipAction;

  /// Gợi ý trợ năng của nút ⋮ ở buổi theo lịch.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác khác cho buổi {time}'**
  String planSessionMenu(String time);

  /// Buổi theo lịch đã tập.
  ///
  /// In vi, this message translates to:
  /// **'Đã tập lúc {time} · {count} hoạt động · {minutes} phút'**
  String planDoneLine(String time, int count, String minutes);

  /// Buổi theo lịch đã bỏ qua.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua'**
  String get planSkippedLine;

  /// Tên của lịch tập khi người dùng để trống.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập'**
  String get planDefaultName;

  /// Dòng lịch ở Các lịch: kiểu lặp và giờ.
  ///
  /// In vi, this message translates to:
  /// **'{repeat} · {time}'**
  String planRowSchedule(String repeat, String time);

  /// Trợ năng của biểu tượng chuông ở dòng lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Có nhắc giờ'**
  String get planRemindOn;

  /// Tổng theo lịch của tuần này.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút vận động vừa (tương đương) · Tập tăng cơ {days} ngày'**
  String planWeekTotals(int minutes, int days);

  /// Lời dưới tổng theo lịch của tuần; số lấy từ gói dữ liệu.
  ///
  /// In vi, this message translates to:
  /// **'Khuyến nghị cho người lớn: {low}–{high} phút mỗi tuần, tập tăng cơ từ {days} ngày. Số ở màn Vận động chỉ tính buổi đã ghi.'**
  String planWeekNote(int low, int high, int days);

  /// Tổng theo lịch: số hoạt động không vào tổng.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tính {count} hoạt động chưa rõ mức gắng sức'**
  String planWeekUnknown(int count);

  /// Lịch tập: chưa có lịch nào.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch tập. Đặt giờ và các hoạt động để được nhắc và đánh dấu một chạm.'**
  String get planEmpty;

  /// Lịch tập: nhóm Hôm nay trống.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay không có buổi theo lịch.'**
  String get planTodayNone;

  /// Lịch tập: đọc lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc được lịch tập.'**
  String get planLoadFailed;

  /// Lịch tập: có lịch bật nhắc mà Nhắc giờ của app đang tắt.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ đang tắt nên tới giờ tập không có thông báo.'**
  String get planRemindersOff;

  /// Nút bật Nhắc giờ ở thẻ Nhắc giờ đang tắt của Lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Bật'**
  String get planRemindersTurnOn;

  /// Biểu mẫu lịch tập: ô tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên (tùy chọn)'**
  String get planNameLabel;

  /// Biểu mẫu lịch tập: nhóm hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Hoạt động'**
  String get planActivitiesHeader;

  /// Biểu mẫu lịch tập: thêm một hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Thêm hoạt động'**
  String get planAddActivity;

  /// Biểu mẫu lịch tập: ô số phút của một hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Số phút'**
  String get planMinutesLabel;

  /// Gợi ý trợ năng của nút ✕ bỏ một hoạt động khỏi lịch.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ {activity}'**
  String planRemoveActivity(String activity);

  /// Biểu mẫu lịch tập: giờ của buổi.
  ///
  /// In vi, this message translates to:
  /// **'Giờ'**
  String get planTime;

  /// Biểu mẫu lịch tập: công tắc nhắc giờ.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc giờ'**
  String get planRemind;

  /// Biểu mẫu lịch tập: nút xóa.
  ///
  /// In vi, this message translates to:
  /// **'Xóa lịch này'**
  String get planDelete;

  /// Hỏi trước khi xóa lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Xóa lịch tập này?'**
  String get planDeleteTitle;

  /// Lời của hộp hỏi xóa lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Các buổi đã ghi vẫn ở nhật ký.'**
  String get planDeleteBody;

  /// Thông báo nhỏ sau khi xóa lịch tập.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa lịch'**
  String get planDeleted;

  /// Biểu mẫu lịch tập: chưa có hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Thêm ít nhất một hoạt động.'**
  String get planNeedActivity;

  /// Biểu mẫu lịch tập, bảng Ghi buổi tập: số phút sai.
  ///
  /// In vi, this message translates to:
  /// **'Số phút từ 1 đến 600.'**
  String get planMinutesError;

  /// Tiêu đề bảng Ghi khác dự kiến.
  ///
  /// In vi, this message translates to:
  /// **'Ghi buổi tập · {name} {time}'**
  String planLogSheetTitle(String name, String time);

  /// Bảng Ghi buổi tập: bỏ tích hết.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất một hoạt động.'**
  String get planLogPickOne;

  /// Tiêu đề thẻ ở Hôm nay; công tắc ở Hiển thị.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập theo lịch'**
  String get planCardTitle;

  /// Thẻ Buổi tập theo lịch: số buổi khác chưa đánh dấu hôm nay.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} buổi khác hôm nay'**
  String planCardMore(int count);

  /// Thông báo nhỏ sau khi bấm Đã tập.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi buổi tập {time}'**
  String planLoggedSnack(String time);

  /// Mô tả công tắc thẻ Buổi tập theo lịch.
  ///
  /// In vi, this message translates to:
  /// **'Buổi tập theo lịch chưa đánh dấu của hôm nay và nút Đã tập.'**
  String get displayPlanCardHint;

  /// Thêm buổi tập: giờ chọn chưa tới.
  ///
  /// In vi, this message translates to:
  /// **'Giờ này chưa tới: app đặt lịch một lần hôm nay, chưa ghi vào nhật ký.'**
  String get workoutFutureNote;

  /// Thêm buổi tập, giờ chưa tới: công tắc nhắc.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc lúc {time}'**
  String workoutFutureRemind(String time);

  /// Thêm buổi tập, giờ chưa tới: nút lưu.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lịch'**
  String get workoutFutureSave;

  /// Thêm buổi tập: có buổi theo lịch cùng hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay có buổi {name} {time} theo lịch, gồm hoạt động này.'**
  String workoutPlanMatch(String name, String time);

  /// Thêm buổi tập: buổi này thay cho buổi theo lịch.
  ///
  /// In vi, this message translates to:
  /// **'Thay cho buổi theo lịch'**
  String get workoutPlanReplace;

  /// Thêm buổi tập: ghi thêm, buổi theo lịch vẫn chờ.
  ///
  /// In vi, this message translates to:
  /// **'Ghi thêm'**
  String get workoutPlanExtra;

  /// Sửa buổi tập: buổi ghi từ lịch.
  ///
  /// In vi, this message translates to:
  /// **'Thuộc buổi {name} {time} theo lịch'**
  String workoutFromPlan(String name, String time);

  /// Tiêu đề màn và dòng ở tab Tôi, tab Bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Kho dùng chung'**
  String get householdTitle;

  /// Kho dùng chung: chữ giải thích.
  ///
  /// In vi, this message translates to:
  /// **'Bạn mua và nhập kho cho cả nhà, đặt lịch uống cho từng người. Kho tự trừ theo lịch của mọi người và cho biết khi nào hết.'**
  String get householdIntro;

  /// Kho dùng chung: gạch đầu dòng.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi người nhà cần tên gọi, tuổi, giới. Chỉ nhập khi người nhà đồng ý.'**
  String get householdBulletConsent;

  /// Kho dùng chung: gạch đầu dòng.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định ai cũng uống đúng lịch. Hôm nào ai không uống thì bạn sửa lịch sử uống của người đó.'**
  String get householdBulletDefault;

  /// Kho dùng chung: gạch đầu dòng.
  ///
  /// In vi, this message translates to:
  /// **'WholeWell báo khi lịch của người nhà vượt giới hạn an toàn theo tuổi và giới của họ, không so mức khuyến nghị.'**
  String get householdBulletLimits;

  /// Kho dùng chung: gạch đầu dòng.
  ///
  /// In vi, this message translates to:
  /// **'Lần uống của người nhà không tính vào số liệu của bạn. Không có nhắc giờ cho người nhà.'**
  String get householdBulletSeparate;

  /// Kho dùng chung đang tắt mà có người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn.'**
  String get householdOffNote;

  /// Tab Tôi, dòng công tắc Kho dùng chung khi đang tắt: tính năng làm gì.
  ///
  /// In vi, this message translates to:
  /// **'Cả nhà dùng chung kho'**
  String get householdMeHint;

  /// Tab Tôi, dòng công tắc Kho dùng chung: đang bật mà chưa có người nhà; chỉ chỗ vào màn Kho dùng chung.
  ///
  /// In vi, this message translates to:
  /// **'Thêm người nhà ở tab Bổ sung'**
  String get householdMeOnEmpty;

  /// Tab Tôi, dòng công tắc Kho dùng chung: đang bật, số người nhà (chủ dự án 21/12/2026).
  ///
  /// In vi, this message translates to:
  /// **'Tôi và {n} người nhà'**
  String householdMeOnMembers(int n);

  /// Tab Tôi, tab Bổ sung: đang bật, số người nhà.
  ///
  /// In vi, this message translates to:
  /// **'{n} người nhà'**
  String householdMeMembers(int n);

  /// Tab Tôi: đang bật mà chưa có người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Đang bật · chưa có người nhà'**
  String get householdMeEmpty;

  /// Dòng đầu người nhà nam.
  ///
  /// In vi, this message translates to:
  /// **'{name} · Nam {age}'**
  String householdMemberMale(String name, int age);

  /// Dòng đầu người nhà nữ.
  ///
  /// In vi, this message translates to:
  /// **'{name} · Nữ {age}'**
  String householdMemberFemale(String name, int age);

  /// Dòng cảnh báo lịch người nhà vượt giới hạn an toàn.
  ///
  /// In vi, this message translates to:
  /// **'Lịch vượt giới hạn: {nutrients}'**
  String householdUlLine(String nutrients);

  /// Nút, tiêu đề màn thêm người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Thêm người nhà'**
  String get householdAddMember;

  /// Chủ máy trong danh sách người dùng một sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Bạn'**
  String get householdYou;

  /// Người dùng và lượng mỗi ngày.
  ///
  /// In vi, this message translates to:
  /// **'{name} {amount} {unit}/ngày'**
  String householdPerDay(String name, String amount, String unit);

  /// Người dùng và lượng mỗi tuần (lịch theo thứ).
  ///
  /// In vi, this message translates to:
  /// **'{name} {amount} {unit}/tuần'**
  String householdPerWeek(String name, String amount, String unit);

  /// Tiêu đề màn sửa thông tin người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Sửa thông tin'**
  String get householdEditTitle;

  /// Ô tên gọi người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Tên gọi'**
  String get householdName;

  /// Ô tuổi người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Tuổi'**
  String get householdAge;

  /// Chọn giới nam.
  ///
  /// In vi, this message translates to:
  /// **'Nam'**
  String get householdMale;

  /// Chọn giới nữ.
  ///
  /// In vi, this message translates to:
  /// **'Nữ'**
  String get householdFemale;

  /// Câu hỏi khi chọn Nữ.
  ///
  /// In vi, this message translates to:
  /// **'Mang thai hoặc cho con bú?'**
  String get householdPregnant;

  /// Câu hỏi thận trọng.
  ///
  /// In vi, this message translates to:
  /// **'Dùng thuốc theo chỉ định của bác sĩ, hoặc bệnh mạn tính?'**
  String get householdCaution;

  /// Ô xác nhận người nhà đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'{name} đồng ý cho tôi nhập tuổi, giới và lịch uống của {name}.'**
  String householdConsent(String name);

  /// Ô xác nhận khi chưa nhập tên.
  ///
  /// In vi, this message translates to:
  /// **'Người nhà đồng ý cho tôi nhập tuổi, giới và lịch uống của họ.'**
  String get householdConsentNoName;

  /// Chữ phụ màn thêm người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Tuổi và giới chỉ dùng để báo khi lịch vượt giới hạn an toàn. Dữ liệu chỉ ở trên máy này.'**
  String get householdFormNote;

  /// Người nhà không đủ điều kiện so giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Không so giới hạn an toàn cho {name}: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. {name} vẫn dùng kho chung được.'**
  String householdNotChecked(String name);

  /// Đọc cho trình đọc màn hình: ô chọn màu.
  ///
  /// In vi, this message translates to:
  /// **'Màu {index}'**
  String householdColor(int index);

  /// Lỗi: chưa nhập tên.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên gọi.'**
  String get householdErrName;

  /// Lỗi: trùng tên.
  ///
  /// In vi, this message translates to:
  /// **'Tên này đã có.'**
  String get householdErrDuplicate;

  /// Lỗi: tuổi.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tuổi từ 1 đến 120.'**
  String get householdErrAge;

  /// Lỗi: chưa chọn giới.
  ///
  /// In vi, this message translates to:
  /// **'Chọn giới.'**
  String get householdErrSex;

  /// Lỗi: chưa trả lời câu có/không.
  ///
  /// In vi, this message translates to:
  /// **'Chọn Có hoặc Không.'**
  String get householdErrChoice;

  /// Lỗi: chưa tích ô đồng ý.
  ///
  /// In vi, this message translates to:
  /// **'Cần người nhà đồng ý trước khi lưu.'**
  String get householdErrConsent;

  /// Dòng phụ khối thời gian biểu của một người nhà.
  ///
  /// In vi, this message translates to:
  /// **'{hours} giờ · {products} sản phẩm'**
  String householdBlockSummary(int hours, int products);

  /// Trình đọc màn hình: tab người nhà có lịch vượt giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'{name}, lịch vượt giới hạn an toàn'**
  String householdTabUlSemantic(String name);

  /// Nút, tiêu đề thêm giờ cho người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Thêm giờ cho {name}'**
  String householdAddTimeFor(String name);

  /// Tiêu đề sửa giờ cho người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Sửa giờ cho {name}'**
  String householdEditTimeFor(String name);

  /// Khối thời gian biểu người nhà trống.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có giờ uống nào.'**
  String get householdNoTimes;

  /// Tiêu đề bảng cảnh báo lịch người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Lịch của {name} vượt giới hạn an toàn'**
  String householdUlTitle(String name);

  /// Dòng hồ sơ người nhà.
  ///
  /// In vi, this message translates to:
  /// **'{age} tuổi'**
  String householdAgeYears(int age);

  /// Dòng hồ sơ: người nhà trả lời Có câu thận trọng.
  ///
  /// In vi, this message translates to:
  /// **'Thận trọng'**
  String get householdCautionTag;

  /// Dòng hồ sơ người nhà chưa so giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Không so giới hạn an toàn'**
  String get householdNoLimitsLong;

  /// Dòng nhắc thận trọng ở màn một người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Các mức trong app dành cho người khỏe mạnh. Với tình trạng của {name}, mức phù hợp có thể khác; hãy hỏi bác sĩ.'**
  String householdCautionNote(String name);

  /// Tiêu đề nhóm lịch sử uống của người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử uống'**
  String get householdHistory;

  /// Lần hôm nay chưa tới giờ.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tới giờ'**
  String get householdNotYet;

  /// Lần đã uống mà kho không đủ để trừ.
  ///
  /// In vi, this message translates to:
  /// **'Kho đã hết, không trừ được'**
  String get householdOutOfStock;

  /// Lần đã uống của sản phẩm chưa thêm hộp nào.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có hộp, không trừ được'**
  String get householdNoBoxes;

  /// Dòng cuối thẻ lịch sử uống: bỏ tích mọi lần đã qua giờ của ngày đang xem.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu cả ngày: Không uống'**
  String get householdDaySkip;

  /// Dòng cuối thẻ lịch sử uống: tích lại mọi lần của ngày đang xem.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu cả ngày: Đã uống'**
  String get householdDayTake;

  /// Dòng cuối thẻ lịch sử uống khi hôm nay còn lần chưa tới giờ: bỏ tích các lần đã qua giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu các lần đã qua: Không uống'**
  String get householdPastSkip;

  /// Dòng cuối thẻ lịch sử uống khi hôm nay còn lần chưa tới giờ: tích lại các lần đã qua giờ.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu các lần đã qua: Đã uống'**
  String get householdPastTake;

  /// Ngày không có lịch của người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Không có lịch uống ngày này.'**
  String get householdNoSchedulesDay;

  /// Dòng ở thẻ trên cùng của tab một người nhà, mở thời gian biểu của người đó.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu'**
  String get householdTimetableRow;

  /// Tiêu đề màn thời gian biểu của một người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian biểu của {name}'**
  String householdTimetableOf(String name);

  /// Ghi chú duy nhất cuối tab một người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Kho trừ theo lịch từ {date}. Bỏ tích lần nào {name} không uống để trả lại kho. Cảnh báo chưa tính thức ăn.'**
  String householdFooter(String name, String date);

  /// Ghi chú duy nhất cuối tab khi người nhà chưa so giới hạn.
  ///
  /// In vi, this message translates to:
  /// **'Kho trừ theo lịch từ {date}. Bỏ tích lần nào {name} không uống để trả lại kho.'**
  String householdFooterNoLimits(String name, String date);

  /// Thông báo nhỏ khi bỏ tích một lần.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu không uống · trả {amount} {unit} {product} vào kho'**
  String householdSnackSkipped(String amount, String unit, String product);

  /// Thông báo nhỏ khi tích lại một lần.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu đã uống · trừ {amount} {unit} {product}'**
  String householdSnackTaken(String amount, String unit, String product);

  /// Thông báo nhỏ khi bỏ tích một lần mà kho không đổi (lần đó chưa trừ được viên nào, hay hộp đã xóa).
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu không uống'**
  String get householdSnackSkippedNoStock;

  /// Thông báo nhỏ khi tích lại một lần mà kho hết, không trừ được.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu đã uống · kho đã hết, không trừ được'**
  String get householdSnackTakenNoStock;

  /// Thông báo nhỏ khi tích lại một lần của sản phẩm chưa thêm hộp nào.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu đã uống · chưa có hộp, không trừ được'**
  String get householdSnackTakenNoBoxes;

  /// Thông báo nhỏ khi bỏ tích cả ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu cả ngày không uống'**
  String get householdSnackDaySkipped;

  /// Thông báo nhỏ khi tích lại cả ngày.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu cả ngày đã uống'**
  String get householdSnackDayTaken;

  /// Thông báo nhỏ khi bấm nút cả ngày (không uống) mà còn lần chưa tới giờ; times là các giờ còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ {count} lần. Lịch {times} vẫn giữ nguyên.'**
  String householdSnackPastSkipped(int count, String times);

  /// Thông báo nhỏ khi bấm nút cả ngày (đã uống) mà còn lần chưa tới giờ; times là các giờ còn lại.
  ///
  /// In vi, this message translates to:
  /// **'Đã đánh dấu {count} lần đã uống. Lịch {times} vẫn giữ nguyên.'**
  String householdSnackPastTaken(int count, String times);

  /// Nút ba chấm ở màn một người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chọn người nhà'**
  String get householdMenuTooltip;

  /// Menu: sửa thông tin người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Sửa thông tin'**
  String get householdMenuEdit;

  /// Menu ⋮ của Kho dùng chung: xóa người nhà của tab đang chọn.
  ///
  /// In vi, this message translates to:
  /// **'Xóa {name}'**
  String householdMenuDelete(String name);

  /// Tiêu đề hộp thoại xóa người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Xóa {name}?'**
  String householdDeleteTitle(String name);

  /// Nội dung hộp thoại xóa người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin, thời gian biểu và lịch sử uống của {name} bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên.'**
  String householdDeleteBody(String name);

  /// Thông báo nhỏ sau khi xóa người nhà.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa {name}'**
  String householdDeleted(String name);

  /// Chi tiết sản phẩm: nhóm người dùng sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Ai đang dùng'**
  String get householdWhoUses;

  /// Chi tiết sản phẩm: chữ dưới nhóm Ai đang dùng.
  ///
  /// In vi, this message translates to:
  /// **'Ngày hết tính theo lịch của mọi người.'**
  String get householdWhoUsesNote;

  /// Nút lùi một ngày ở lịch sử uống.
  ///
  /// In vi, this message translates to:
  /// **'Ngày trước'**
  String get householdPrevDay;

  /// Nút tiến một ngày ở lịch sử uống.
  ///
  /// In vi, this message translates to:
  /// **'Ngày sau'**
  String get householdNextDay;

  /// Trợ năng sau tên dạng được làm nổi bật mà NIH ODS gọi là dạng hoạt động (đặc tả dang-chat-hap-thu).
  ///
  /// In vi, this message translates to:
  /// **'dạng hoạt động'**
  String get formActive;

  /// Trợ năng sau tên dạng được làm nổi bật mà NIH ODS không gọi là dạng hoạt động (đặc tả dang-chat-hap-thu).
  ///
  /// In vi, this message translates to:
  /// **'dạng được làm nổi bật'**
  String get formHighlighted;

  /// Hôm nay, nhóm Vitamin tổng hợp: dòng cuối khi chất có hơn 3 dòng dạng (đặc tả dang-chat-hap-thu).
  ///
  /// In vi, this message translates to:
  /// **'+{count} dạng khác'**
  String todayFormMore(int count);

  /// Hôm nay: phần trợ năng đọc thêm sau dòng chất có dòng dạng; {lines} là các dòng dạng nối bằng dấu chấm phẩy.
  ///
  /// In vi, this message translates to:
  /// **'Dạng trên nhãn: {lines}'**
  String todayFormLinesSemantics(String lines);

  /// Chi tiết chất: dòng phụ của dòng đóng góp có dạng cơ thể chuyển sang dạng hoạt động (vd. cyanocobalamin).
  ///
  /// In vi, this message translates to:
  /// **'Cơ thể chuyển sang dạng hoạt động'**
  String get nutrientFormConverts;

  /// Chi tiết chất: tiêu đề mục liệt kê các dạng được làm nổi bật của chất.
  ///
  /// In vi, this message translates to:
  /// **'Dạng được làm nổi bật'**
  String get nutrientHighlightHeader;

  /// Chi tiết chất, mục Dạng được làm nổi bật: ghi chú dưới tên dạng mà NIH ODS gọi là dạng hoạt động.
  ///
  /// In vi, this message translates to:
  /// **'Dạng hoạt động'**
  String get nutrientHighlightActive;

  /// Chi tiết chất: tiêu đề mục câu NIH ODS so sánh các dạng trong viên bổ sung.
  ///
  /// In vi, this message translates to:
  /// **'Dạng trong viên bổ sung'**
  String get nutrientFormNotesHeader;

  /// Chi tiết chất, mục Dạng trong viên bổ sung: ghi chú dưới câu so sánh hấp thu hay hoạt tính.
  ///
  /// In vi, this message translates to:
  /// **'Lượng app tính không đổi theo dạng.'**
  String get nutrientFormSameAmount;

  /// Chi tiết chất vitamin E, mục Dạng trong viên bổ sung: ghi chú thay cho nutrientFormSameAmount.
  ///
  /// In vi, this message translates to:
  /// **'App đã tính theo dạng trên nhãn khi nhãn ghi rõ.'**
  String get nutrientFormVitEAmount;

  /// Chi tiết chất: dòng mở trang NIH ODS của câu tham khảo; {page} là tên trang (vd. Vitamin B12).
  ///
  /// In vi, this message translates to:
  /// **'Nguồn: NIH ODS, {page}'**
  String nutrientFormSource(String page);

  /// Chi tiết chất: trợ năng của dòng nguồn NIH ODS.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn: NIH ODS, {page}, mở trình duyệt'**
  String nutrientFormSourceSemantics(String page);

  /// Nhắc giờ: công tắc đọc to lời nhắc.
  ///
  /// In vi, this message translates to:
  /// **'Đọc to khi đến giờ uống'**
  String get remindersSpeech;

  /// Nhắc giờ: dòng phụ của công tắc đọc to.
  ///
  /// In vi, this message translates to:
  /// **'Đọc giờ, tên sản phẩm và lượng. Người xung quanh có thể nghe thấy. Không đọc khi máy im lặng, rung hoặc Không làm phiền.'**
  String get remindersSpeechHint;

  /// Nút đọc thử lời nhắc, tên sản phẩm.
  ///
  /// In vi, this message translates to:
  /// **'Nghe thử'**
  String get speechPreview;

  /// Nút dừng đọc thử.
  ///
  /// In vi, this message translates to:
  /// **'Dừng đọc'**
  String get speechStop;

  /// Cách đọc tên: hộp thoại khi bộ đọc của máy lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Máy không đọc được'**
  String get speechFailedTitle;

  /// Cách đọc tên: thân hộp thoại khi bộ đọc của máy lỗi.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại hoặc kiểm tra giọng đọc của máy.'**
  String get speechFailedBody;

  /// Nhắc giờ: hộp thoại khi bật đọc to mà máy thiếu giọng Việt.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa có giọng tiếng Việt'**
  String get speechNoVietnameseTitle;

  /// Nhắc giờ: thân hộp thoại thiếu giọng Việt.
  ///
  /// In vi, this message translates to:
  /// **'Tải giọng tiếng Việt trong cài đặt của máy rồi bật lại.'**
  String get speechNoVietnameseBody;

  /// Nhắc giờ: thẻ khi đang bật đọc to mà giọng Việt không còn.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa có giọng tiếng Việt nên chưa đọc được.'**
  String get speechMissingVietnamese;

  /// Nhắc giờ: thẻ khi máy thiếu giọng Anh.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa có giọng tiếng Anh. Tên tiếng Anh đang đọc bằng giọng Việt.'**
  String get speechMissingEnglish;

  /// Nút mở phần giọng đọc trong cài đặt máy.
  ///
  /// In vi, this message translates to:
  /// **'Tải giọng đọc'**
  String get speechGetVoices;

  /// Chi tiết sản phẩm: dòng và tiêu đề bảng đặt tên ngắn, chọn giọng đọc tên.
  ///
  /// In vi, this message translates to:
  /// **'Cách đọc tên'**
  String get speechLangTitle;

  /// Cách đọc tên: nhãn ô tên ngắn.
  ///
  /// In vi, this message translates to:
  /// **'Tên khi đọc'**
  String get speechNameLabel;

  /// Cách đọc tên: dòng dưới ô tên ngắn.
  ///
  /// In vi, this message translates to:
  /// **'Để trống thì đọc tên đầy đủ.'**
  String get speechNameHelper;

  /// Cách đọc tên: nút xóa chữ trong ô tên ngắn.
  ///
  /// In vi, this message translates to:
  /// **'Xóa tên khi đọc'**
  String get speechNameClear;

  /// Cách đọc tên: tên ngắn chỉ có dấu, không đọc được.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ít nhất một chữ hoặc số.'**
  String get speechNameInvalid;

  /// Cách đọc tên: tiêu đề phần chọn giọng.
  ///
  /// In vi, this message translates to:
  /// **'Giọng đọc'**
  String get speechVoiceSection;

  /// Cách đọc tên: app tự nhận tiếng của từng từ.
  ///
  /// In vi, this message translates to:
  /// **'Tự động'**
  String get speechLangAuto;

  /// Cách đọc tên: dòng phụ của Tự động; vd. "tiếng Việt và tiếng Anh".
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc bằng {languages}'**
  String speechLangReading(String languages);

  /// Cách đọc tên: nối tên các tiếng.
  ///
  /// In vi, this message translates to:
  /// **'{first} và {last}'**
  String speechLanguagesJoin(String first, String last);

  /// Cách đọc tên: tiếng máy chưa có giọng, không chọn được.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa có giọng này'**
  String get speechLangMissing;

  /// Tên các tiếng đọc được.
  ///
  /// In vi, this message translates to:
  /// **'{code, select, vi{Tiếng Việt} en{Tiếng Anh} fr{Tiếng Pháp} de{Tiếng Đức} es{Tiếng Tây Ban Nha} ja{Tiếng Nhật} ko{Tiếng Hàn} zh{Tiếng Trung} ru{Tiếng Nga} th{Tiếng Thái} other{Tiếng khác}}'**
  String speechLanguage(String code);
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
