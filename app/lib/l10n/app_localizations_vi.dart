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
  String feedbackLogged(String name, String portion) {
    return 'Đã ghi $name, $portion';
  }

  @override
  String feedbackLoggedName(String name) {
    return 'Đã ghi $name';
  }

  @override
  String feedbackLoggedScheduled(String time) {
    return 'Đã ghi lần uống $time theo lịch';
  }

  @override
  String get feedbackLoggedExtra => 'Đã ghi lần uống thêm';

  @override
  String feedbackLoggedGroup(int count) {
    return 'Đã ghi $count lần uống';
  }

  @override
  String feedbackMealRepeated(int count, String meal) {
    return 'Đã ghi $count món vào bữa $meal';
  }

  @override
  String feedbackOutOfStock(String summary) {
    return '$summary · Kho đã hết';
  }

  @override
  String feedbackNoBoxes(String summary) {
    return '$summary · Chưa có hộp';
  }

  @override
  String feedbackSaved(String name, String portion) {
    return 'Đã lưu $name, $portion';
  }

  @override
  String get feedbackStorageFull => 'Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ.';

  @override
  String get discardChangesTitle => 'Bỏ thay đổi?';

  @override
  String get discardChangesBody => 'Những gì vừa nhập sẽ không được lưu.';

  @override
  String get discardChangesStay => 'Ở lại';

  @override
  String get discardChangesConfirm => 'Bỏ thay đổi';

  @override
  String get deleteFailedSnack => 'Chưa xóa được. Thử lại';

  @override
  String get swipeDeleteLabel => 'Xóa';

  @override
  String get deletedBoxName => 'hộp';

  @override
  String deletedWaterName(String ml) {
    return '$ml ml nước';
  }

  @override
  String get backupRemindNever => 'Chưa sao lưu. Dữ liệu chỉ nằm trên máy này.';

  @override
  String backupRemindDays(int days) {
    return 'Đã $days ngày chưa sao lưu. Phần ghi mới chỉ nằm trên máy này.';
  }

  @override
  String get backupRemindLater => 'Để sau';

  @override
  String get backupRemindAction => 'Sao lưu';

  @override
  String get todayLateReminderTitle => 'Nhắc giờ có thể trễ';

  @override
  String get todayLateReminderBody =>
      'Máy chưa cho WholeWell nhắc đúng giờ. Khi app đã đóng, thông báo có thể trễ cả giờ.';

  @override
  String get todayLateReminderLater => 'Để sau';

  @override
  String get todayLateReminderHidden => 'Đã ẩn. Cần thì vào Tôi, mục Nhắc giờ.';

  @override
  String get meBackupNone => 'Chưa sao lưu';

  @override
  String meBackupLastAt(String time, String place) {
    return 'Lần gần nhất: $time · $place';
  }

  @override
  String get meBackupPlaceDrive => 'Google Drive';

  @override
  String get meBackupPlaceFile => 'Tệp';

  @override
  String get readFailedSnack => 'Chưa đọc được dữ liệu.';

  @override
  String get retryAction => 'Thử lại';

  @override
  String get addFoodSearchFailed => 'Chưa đọc được một phần kết quả. Thử lại để tìm đủ.';

  @override
  String get dsldSearchFailed => 'Chưa đọc được thư viện nhãn. Thử lại để tìm.';

  @override
  String get loadFailed => 'Không tải được dữ liệu.';

  @override
  String get meGroupProfile => 'Hồ sơ và lịch sinh hoạt';

  @override
  String get meGroupReminders => 'Nhắc giờ và hiển thị';

  @override
  String get meGroupBackup => 'Sao lưu';

  @override
  String get meGroupPrivacy => 'Thông tin';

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
  String get meRemindersNoPermission => 'Đang bật · chưa có quyền thông báo';

  @override
  String get meRemindersMayBeLate => 'Đang bật · có thể trễ';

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
  String get displayShowCalories => 'Hiện số calo';

  @override
  String get displayShowCaloriesHint => 'Tắt thì app vẫn tính, chỉ không hiện con số calo ở mọi màn.';

  @override
  String get displayTodayCardsHeader => 'Thẻ ở màn Hôm nay';

  @override
  String get displayShowTipCard => 'Bạn có biết';

  @override
  String get displayShowTipCardHint => 'Mỗi ngày một câu từ quy tắc lịch dùng sản phẩm trong kho.';

  @override
  String get displayShowWaterCard => 'Nước uống';

  @override
  String get displayShowWaterCardHint => 'Lượng nước đã uống và nút thêm nhanh. Tắt thì vẫn ghi nước bằng nút Ghi.';

  @override
  String get displayShowEnergyCard => 'Năng lượng';

  @override
  String get displayShowEnergyCardHint =>
      'Calo, đạm, béo, carb và chất xơ của ngày. Tắt thì app vẫn tính; cảnh báo vẫn hiện.';

  @override
  String get displayShowUpcomingDose => 'Lần uống sắp tới';

  @override
  String get displayShowUpcomingDoseHint => 'Hiện thẻ từ 1 giờ trước giờ uống. Tắt thì thẻ chỉ hiện từ đúng giờ.';

  @override
  String get cancelAction => 'Hủy';

  @override
  String get showAction => 'Hiện';

  @override
  String get hideAction => 'Ẩn';

  @override
  String get backupDisconnectTitle => 'Ngắt kết nối Google Drive?';

  @override
  String get backupDisconnectBody => 'Tài khoản Google sẽ được ngắt khỏi WholeWell trên máy này.';

  @override
  String get backupDisconnectDeleteRemote => 'Xóa cả bản sao lưu trên Google Drive';

  @override
  String get backupDisconnectAction => 'Ngắt kết nối';

  @override
  String get backupDisconnected => 'Đã ngắt kết nối Google Drive.';

  @override
  String get backupDrivePendingDelete => 'Chưa xóa được bản trên Google Drive. App sẽ thử lại khi có mạng.';

  @override
  String backupDriveAccount(String email) {
    return 'Tài khoản: $email';
  }

  @override
  String get backupDriveNever => 'Chưa sao lưu lên Drive';

  @override
  String get backupDriveIntro =>
      'Bản sao được mã hóa rồi lưu trong thư mục riêng của ứng dụng trên Google Drive. Thư mục này không hiện trong Drive của bạn.';

  @override
  String get backupFileHeader => 'Tệp mã hóa trên máy';

  @override
  String get backupFileIntro => 'Xuất ra tệp .wwbackup để tự giữ hoặc chép sang máy khác.';

  @override
  String get backupCreateFile => 'Tạo tệp sao lưu';

  @override
  String get backupRestoreFile => 'Khôi phục từ tệp';

  @override
  String get backupDriveHeader => 'Google Drive (tùy chọn)';

  @override
  String get backupConnectDrive => 'Kết nối Drive';

  @override
  String get backupToDrive => 'Sao lưu lên Drive';

  @override
  String get backupRestoreDrive => 'Khôi phục từ Drive';

  @override
  String get backupSecretNotice =>
      'Khóa bản sao lưu chỉ bạn giữ. Quên mã hoặc mật khẩu sẽ không mở lại được tệp. Mã hiện ở đây chỉ dùng cho bản sao lưu lần này. Màn này không chụp được ảnh màn hình để giữ kín mã.';

  @override
  String get backupPasswordBlank => 'Mật khẩu cần có chữ hoặc số, không chỉ có dấu cách.';

  @override
  String get backupPasswordTooShort => 'Mật khẩu tối thiểu 8 ký tự.';

  @override
  String get backupPasswordMismatch => 'Mật khẩu nhập lại chưa khớp.';

  @override
  String get backupKeyCopied => 'Đã sao chép mã khôi phục.';

  @override
  String get backupProtectionHeader => 'Cách bảo vệ';

  @override
  String get backupModeRecoveryKey => 'Mã khôi phục 24 ký tự';

  @override
  String get backupModePassword => 'Tự đặt mật khẩu';

  @override
  String get backupCopy => 'Sao chép';

  @override
  String get backupKeySavedConfirm => 'Tôi đã lưu mã này ở nơi an toàn.';

  @override
  String get backupKeyConfirmRequired => 'Hãy lưu mã rồi đánh dấu ô này.';

  @override
  String get backupPasswordLabel => 'Mật khẩu (tối thiểu 8 ký tự)';

  @override
  String get backupPasswordConfirmLabel => 'Nhập lại mật khẩu';

  @override
  String get backupCreateConfirm => 'Tạo tệp';

  @override
  String get backupEncrypting => 'Đang mã hóa bản sao lưu...';

  @override
  String get backupTooLarge => 'Nhật ký quá lớn để sao lưu vào một tệp. Dữ liệu trên máy vẫn nguyên.';

  @override
  String get backupFileFailed => 'Chưa tạo được tệp sao lưu. Thử lại, hoặc chọn chỗ lưu khác.';

  @override
  String get backupFileNotSaved => 'Chưa lưu được tệp sao lưu.';

  @override
  String get backupFileSaved => 'Đã lưu bản sao lưu mã hóa.';

  @override
  String get restoreSucceeded => 'Đã khôi phục dữ liệu.';

  @override
  String get restoreWrongSecret => 'Mã khôi phục hoặc mật khẩu không đúng, hoặc tệp đã bị hỏng.';

  @override
  String get restoreNeedsUpdate =>
      'Tệp sao lưu được tạo bởi phiên bản WholeWell mới hơn. Hãy cập nhật app trước khi khôi phục.';

  @override
  String get restoreFailed => 'Chưa khôi phục được dữ liệu. Thử lại.';

  @override
  String get restoreFailedTitle => 'Chưa khôi phục được';

  @override
  String get restoreFileReadFailed => 'Chưa đọc được tệp sao lưu.';

  @override
  String get restoreReplaceTitle => 'Thay dữ liệu hiện tại?';

  @override
  String get restoreReplaceBody => 'Dữ liệu hiện tại trên máy này sẽ được thay bằng bản sao lưu. Tiếp tục?';

  @override
  String get restoreAction => 'Khôi phục';

  @override
  String get restoreTitle => 'Khôi phục từ bản sao lưu';

  @override
  String get restoreFileIntro => 'Chọn tệp .wwbackup và nhập mã khôi phục hoặc mật khẩu.';

  @override
  String restoreFileName(String name) {
    return 'Tệp: $name';
  }

  @override
  String get restorePickFileRequired => 'Chưa chọn tệp sao lưu.';

  @override
  String get restorePickFile => 'Chọn tệp sao lưu';

  @override
  String get restoreSecretLabel => 'Mã khôi phục / mật khẩu';

  @override
  String get restoreSecretRequired => 'Nhập mã khôi phục hoặc mật khẩu.';

  @override
  String get restoreReplaceNotice => 'Khôi phục sẽ thay dữ liệu hiện tại trên máy này.';

  @override
  String get restoreDecrypting => 'Đang giải mã và kiểm tra...';

  @override
  String get restorePickerFile => 'Từ tệp trên máy (.wwbackup)';

  @override
  String get restorePickerDrive => 'Từ Google Drive';

  @override
  String get pendingDeleteReauth => 'Chưa xóa được bản trên Google Drive do hết phiên đăng nhập.';

  @override
  String get pendingDeleteHint => 'Bạn có thể đăng nhập lại để xóa hoặc vào Google Drive → Cài đặt → Quản lý ứng dụng.';

  @override
  String get pendingDeleteRetryFailed => 'Chưa xóa được bản trên Google Drive. Kiểm tra mạng hoặc thử lại.';

  @override
  String get pendingDeleteSignIn => 'Đăng nhập để xóa';

  @override
  String get pendingDeleteDismiss => 'Đã tự xóa / Bỏ qua';

  @override
  String get driveConsentSaveFailed => 'Chưa lưu được đồng ý. Thử lại.';

  @override
  String get driveConnectFailed => 'Chưa kết nối được Google Drive. Kiểm tra mạng và thử lại.';

  @override
  String get driveSignInFailed => 'Không đăng nhập được Google Drive. Kiểm tra tài khoản Google hoặc thử lại.';

  @override
  String get driveConsentTitle => 'Sao lưu Google Drive';

  @override
  String get driveConsentIntro =>
      'Dữ liệu trên máy được mã hóa bằng mã do chỉ bạn giữ trước khi tải lên thư mục ẩn của app trên Google Drive.';

  @override
  String get driveConsentPoint1 => '• App chỉ truy cập thư mục ẩn riêng, không đọc tệp khác trên Drive của bạn.';

  @override
  String get driveConsentPoint2 =>
      '• Google và WholeWell không đọc được nội dung nếu không có mã khôi phục hoặc mật khẩu của bạn.';

  @override
  String get driveConsentPoint3 => '• Bạn có thể tắt và xóa bản sao lưu bất cứ lúc nào trong Sao lưu và khôi phục.';

  @override
  String get driveConsentAgree => 'Tôi hiểu và đồng ý bật sao lưu qua Google Drive.';

  @override
  String get driveConnecting => 'Đang kết nối Google...';

  @override
  String get driveContinue => 'Tiếp tục với Google';

  @override
  String get driveBackupNotice =>
      'Giữ tối đa 3 bản gần nhất trên Drive. Khóa bản sao lưu chỉ bạn giữ; quên mã sẽ không mở lại được.';

  @override
  String get driveUpload => 'Tải lên';

  @override
  String get driveUploading => 'Đang mã hóa và tải lên Drive...';

  @override
  String get driveUploadFailed => 'Chưa tải được bản sao lưu lên Google Drive. Kiểm tra mạng và thử lại.';

  @override
  String get driveUploaded => 'Đã sao lưu lên Google Drive.';

  @override
  String get driveRestoreSignInHint => 'Đăng nhập tài khoản Google đã dùng để sao lưu dữ liệu.';

  @override
  String get driveSignIn => 'Đăng nhập Google';

  @override
  String get driveSignInRequired => 'Đăng nhập Google để chọn bản sao lưu.';

  @override
  String get driveSwitchAccount => 'Đổi tài khoản';

  @override
  String get driveNoBackups => 'Chưa có bản sao lưu nào trên tài khoản Google này.';

  @override
  String get driveChooseBackup => 'Chọn bản sao lưu';

  @override
  String driveBackupItem(String time, int sizeKb) {
    return '$time ($sizeKb KB)';
  }

  @override
  String get driveDownloading => 'Đang tải và giải mã...';

  @override
  String get backAction => 'Quay lại';

  @override
  String get yesAction => 'Có';

  @override
  String get noAction => 'Không';

  @override
  String onbStep(int step, int total) {
    return '$step/$total';
  }

  @override
  String get onbAgeInvalid => 'Nhập tuổi từ 1 đến 120.';

  @override
  String get onbDeclineBody => 'App cần đồng ý này để tính toán. Bạn có thể quay lại bất cứ lúc nào.';

  @override
  String get onbGoWelcome => 'Về đầu';

  @override
  String get onbWithdrawAndWipe => 'Xóa dữ liệu';

  @override
  String get onbEligibilityTitle => 'Xác nhận điều kiện';

  @override
  String get onbConsentTitle => 'Xác nhận đồng ý';

  @override
  String get onbDone => 'Xong';

  @override
  String get onbCaloriesHint => 'Mặc định hiện số calo; bạn có thể tắt trong Tôi → Hiển thị.';

  @override
  String get onbAppName => 'WholeWell';

  @override
  String get onbTagline => 'So lượng vi chất bạn nạp từ bữa ăn và thực phẩm bổ sung với mức khuyến nghị.';

  @override
  String get onbCommitReference => 'Chỉ để tham khảo, không thay lời khuyên của bác sĩ';

  @override
  String get onbCommitOnDevice => 'Dữ liệu chỉ nằm trên máy này, không gửi đi đâu';

  @override
  String get onbCommitOffline => 'Không cần mạng';

  @override
  String get onbStart => 'Bắt đầu';

  @override
  String get onbContinue => 'Tiếp tục';

  @override
  String get onbEligibilityIntro => 'Vài câu để chọn mức tham chiếu phù hợp.';

  @override
  String get onbAge => 'Tuổi';

  @override
  String get onbPregnantQuestion => 'Đang mang thai hoặc cho con bú?';

  @override
  String get onbCautionQuestion =>
      'Đang dùng thuốc theo chỉ định của bác sĩ, hoặc có bệnh mạn tính (vd. thận, gan, tim, tiểu đường)?';

  @override
  String get onbCautionYesNote => 'Bạn vẫn dùng được ứng dụng. App chỉ thêm dòng nhắc chung và không đổi các con số.';

  @override
  String get onbWipeAll => 'Xóa toàn bộ dữ liệu';

  @override
  String get onbNotEligible =>
      'WholeWell hiện dành cho người từ 18 tuổi, không mang thai, không cho con bú. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung.';

  @override
  String get onbNotEligibleMale =>
      'WholeWell hiện dành cho người từ 18 tuổi. Hãy hỏi bác sĩ hoặc dược sĩ về dinh dưỡng và thực phẩm bổ sung.';

  @override
  String get onbOldDataRemains => 'Trên máy vẫn còn dữ liệu cũ.';

  @override
  String get onbConsentDetailsTitle => 'Thông tin xử lý dữ liệu sức khỏe';

  @override
  String get onbConsentDetailsBody =>
      '• Dữ liệu bạn nhập (tuổi, giới tính sinh học, chiều cao, cân nặng, mức vận động, bữa ăn, nước uống, buổi tập, thực phẩm bổ sung) chỉ dùng để so sánh với mức tham chiếu trên máy.\n• Toàn bộ được lưu trong CSDL mã hóa trên máy này; không gửi tới máy chủ hay bên thứ ba.\n• Bạn có thể sửa hồ sơ ở Tôi → Hồ sơ hoặc rút đồng ý và xóa toàn bộ dữ liệu bất cứ lúc nào ở Tôi → Quyền riêng tư.';

  @override
  String get onbAcceptContinue => 'Đồng ý và tiếp tục';

  @override
  String get onbDecline => 'Không đồng ý';

  @override
  String get onbConsentHeader => 'Dữ liệu sức khỏe của bạn';

  @override
  String get onbConsentIntro => 'App lưu tuổi, chiều cao, cân nặng, món ăn, bổ sung bạn ghi để so với mức tham chiếu.';

  @override
  String get onbConsentPointEncrypted => '• Lưu mã hóa trên máy này';

  @override
  String get onbConsentPointNoShare => '• Không gửi cho ai, kể cả nhóm phát triển';

  @override
  String get onbConsentPointControl => '• Xem, sửa ở Tôi → Hồ sơ; xóa ở Tôi → Quyền riêng tư';

  @override
  String get onbConsentAgree => 'Tôi đồng ý cho app xử lý dữ liệu sức khỏe của tôi cho mục đích trên.';

  @override
  String get onbReadFull => 'Đọc đầy đủ';

  @override
  String get onbPrivacyPolicy => 'Chính sách quyền riêng tư';

  @override
  String get policyAppBarTitle => 'Chính sách riêng tư';

  @override
  String get deleteAction => 'Xóa';

  @override
  String get mealBreakfast => 'Bữa sáng';

  @override
  String get mealLunch => 'Bữa trưa';

  @override
  String get mealDinner => 'Bữa tối';

  @override
  String get mealSnack => 'Bữa phụ';

  @override
  String diaryFoodSubtitle(String portion, String meal) {
    return '$portion · bữa $meal';
  }

  @override
  String get diaryFilterAll => 'Tất cả';

  @override
  String get diaryFood => 'Món ăn';

  @override
  String get diarySupplement => 'Bổ sung';

  @override
  String get diaryWater => 'Nước';

  @override
  String get diaryWorkout => 'Buổi tập';

  @override
  String get diaryNoFood => 'Chưa có món nào.';

  @override
  String get diaryNone => 'Chưa có.';

  @override
  String diaryDoseSubtitle(int count) {
    return '$count chất';
  }

  @override
  String diaryWaterHeader(String ml, int count) {
    return 'Nước  $ml ml ($count lần)';
  }

  @override
  String get diaryNoWaterDay => 'Chưa ghi nước trong ngày này.';

  @override
  String get diaryNoWater => 'Chưa ghi nước.';

  @override
  String diaryWaterMl(String ml) {
    return '$ml ml';
  }

  @override
  String get diaryWaterSubtitle => 'Nước uống';

  @override
  String diaryWorkoutMinutes(String minutes) {
    return '$minutes phút';
  }

  @override
  String get diaryHint => 'Chạm vào mục để sửa; vuốt sang trái để xóa.';

  @override
  String get addFoodTitle => 'Ghi món';

  @override
  String addFoodTitleDay(int day, int month) {
    return 'Ghi món · $day/$month';
  }

  @override
  String get addFoodReadFailed => 'Chưa đọc được món này. Thử lại';

  @override
  String addFoodUnsavedSnack(String name) {
    return 'Đã bỏ lưu “$name”.';
  }

  @override
  String get addFoodLibraryBroken => 'Không đọc được thư viện món ăn. Hãy cài lại WholeWell từ cửa hàng ứng dụng.';

  @override
  String get addFoodByLabel => 'Nhập theo nhãn';

  @override
  String get addFoodSearchHint => 'Tìm món';

  @override
  String get searchClearTooltip => 'Xóa tìm kiếm';

  @override
  String get addFoodEmptyHint => 'Gõ tên món để tìm trong thư viện hoặc tự nhập từ nhãn.';

  @override
  String get voiceSearchTooltip => 'Nói tên món';

  @override
  String get voiceListeningTitle => 'Đang nghe';

  @override
  String get voiceListeningHint => 'Nói tên món, ví dụ “phở bò”.';

  @override
  String get voiceDone => 'Xong';

  @override
  String get voiceNoMatch => 'Không nghe rõ. Thử lại hoặc gõ tên món.';

  @override
  String get voiceFailed => 'Chưa nghe được. Thử lại hoặc gõ tên món.';

  @override
  String get voicePermissionDenied => 'Chưa có quyền micro. Bạn vẫn gõ tên món được.';

  @override
  String get addFoodRecent => 'Gần đây';

  @override
  String get addFoodSavedFoods => 'Món bạn đã lưu';

  @override
  String addFoodNotFound(String query) {
    return 'Không thấy “$query”. Thử tên khác hoặc nhập theo nhãn.';
  }

  @override
  String get addFoodNoMatch => 'Không thấy món?';

  @override
  String get addFoodDone => 'Xong';

  @override
  String addFoodSessionHeader(int count) {
    return 'Vừa ghi ($count)';
  }

  @override
  String addFoodRepeatYesterday(int count, String meal) {
    return 'Ghi lại $count món bữa $meal hôm qua';
  }

  @override
  String addFoodRepeatDay(int count, String meal, int day, int month) {
    return 'Ghi lại $count món bữa $meal $day/$month';
  }

  @override
  String addFoodRepeatSemantics(String title, String names) {
    return '$title: $names';
  }

  @override
  String get addFoodSelfEntered => 'tự nhập';

  @override
  String get addFoodOptions => 'Tùy chọn';

  @override
  String get addFoodUnsave => 'Bỏ lưu món này';

  @override
  String addFoodRecentTitle(String name, String portion) {
    return '$name · $portion';
  }

  @override
  String addFoodCustomTitle(String name, String qty, String unit) {
    return '$name ($qty $unit)';
  }

  @override
  String addFoodPortion(String label, String grams) {
    return '$label ($grams g)';
  }

  @override
  String get addFoodPer100g => '100 g';

  @override
  String addFoodLibrarySubtitle(String nameEn, String portion) {
    return '$nameEn · $portion';
  }

  @override
  String get saveAction => 'Lưu';

  @override
  String get portionReadFailed => 'Không đọc được số liệu của món đã lưu này. Hãy nhập lại món theo nhãn.';

  @override
  String get portionHeader => 'Khẩu phần';

  @override
  String get portionQuantity => 'Số lượng';

  @override
  String get portionGram => 'Gram';

  @override
  String portionGramsEstimate(String grams) {
    return '= $grams g (khối lượng ước tính)';
  }

  @override
  String portionGrams(String grams) {
    return '= $grams g';
  }

  @override
  String get portionSugarUnknown => 'Chưa rõ đường bổ sung (nguồn dữ liệu không tách riêng).';

  @override
  String get portionFolateNote => 'Folate tổng, chưa tách riêng phần tăng cường.';

  @override
  String get portionNiacinNote => 'Niacin tăng cường chưa tách riêng khỏi thực phẩm.';

  @override
  String get kcalApproxPrefix => 'Khoảng ';

  @override
  String get kcalAtLeastPrefix => 'Ít nhất ';

  @override
  String valueAtLeastStacked(String value) {
    return 'ít nhất\n$value';
  }

  @override
  String valueAtLeast(String value) {
    return 'ít nhất $value';
  }

  @override
  String get kcalSuffix => ' kcal';

  @override
  String previewGrams(String grams) {
    return '$grams g';
  }

  @override
  String get valueUnknown => 'chưa rõ';

  @override
  String get previewEnergyUnknown => 'Năng lượng: chưa rõ';

  @override
  String previewMacros(String protein, String fat, String carb) {
    return 'Đạm $protein · Béo $fat · Carb $carb';
  }

  @override
  String previewFiber(String grams) {
    return 'Chất xơ: $grams g';
  }

  @override
  String previewAddedSugar(String grams) {
    return 'Đường bổ sung: $grams g';
  }

  @override
  String previewTotalSugar(String grams) {
    return 'Đường tổng: $grams g';
  }

  @override
  String get entryTimeNotYet => 'Giờ này chưa tới.';

  @override
  String editDeleted(String name) {
    return 'Đã xóa $name';
  }

  @override
  String get editMissingFromLibrary => 'Món không còn trong thư viện hiện tại; chỉnh số lượng sẽ nhân theo tỷ lệ cũ.';

  @override
  String get editFoodTitle => 'Sửa món';

  @override
  String get editMeal => 'Bữa';

  @override
  String get editDate => 'Ngày';

  @override
  String get editTime => 'Giờ';

  @override
  String get editDeleteFromDiary => 'Xóa khỏi nhật ký';

  @override
  String get labelTitle => 'Nhập theo nhãn';

  @override
  String get labelInvalidNonNeg => 'Nhập số ≥ 0';

  @override
  String get labelInvalidPos => 'Nhập số > 0';

  @override
  String get labelSearchNutrient => 'Tìm vitamin, khoáng chất...';

  @override
  String get labelNoNutrientMatch => 'Không có chất khớp.';

  @override
  String get labelMineralHint => 'Nhập theo lượng nguyên tố ghi trên nhãn';

  @override
  String get labelCheckUnits => 'Kiểm tra lại đơn vị';

  @override
  String labelWarningLine(String name, String amount, String unit) {
    return '$name: $amount $unit';
  }

  @override
  String get labelWarningBody => 'Số liệu cao bất thường, kiểm tra lại mg và µg.';

  @override
  String get labelCheckLabel => 'Kiểm tra lại nhãn';

  @override
  String labelConflictAddedOverTotal(String added, String total) {
    return 'Đường bổ sung $added g lớn hơn đường tổng $total g.';
  }

  @override
  String labelConflictTotalOverCarb(String sugar, String carb) {
    return 'Đường tổng $sugar g lớn hơn carb $carb g.';
  }

  @override
  String labelConflictAddedOverCarb(String sugar, String carb) {
    return 'Đường bổ sung $sugar g lớn hơn carb $carb g.';
  }

  @override
  String labelConflictFolicOverFolate(String folic, String folate) {
    return 'Axit folic $folic µg nhiều hơn tổng folate $folate µg DFE.';
  }

  @override
  String get labelOverTotalSugar => 'Lớn hơn đường tổng. Kiểm tra lại nhãn.';

  @override
  String get labelOverCarb => 'Lớn hơn carb. Kiểm tra lại nhãn.';

  @override
  String get labelOverFolate => 'Nhiều hơn tổng folate. Kiểm tra lại nhãn.';

  @override
  String get labelFortifiedAllCounted => 'Tính cả lượng này vào giới hạn an toàn, vì nhãn không tách phần thêm vào.';

  @override
  String get labelRecheck => 'Kiểm tra lại';

  @override
  String get labelSaveAnyway => 'Vẫn lưu';

  @override
  String get labelName => 'Tên món';

  @override
  String get labelNameRequired => 'Nhập tên món';

  @override
  String get labelBasis => 'Số trên nhãn tính cho';

  @override
  String get labelBasisAmount => 'Lượng';

  @override
  String get labelUsed => 'Bạn đã dùng';

  @override
  String get labelEnergy => 'Năng lượng';

  @override
  String get labelProtein => 'Đạm';

  @override
  String get labelFat => 'Béo';

  @override
  String get labelCarb => 'Carb';

  @override
  String get labelFiber => 'Chất xơ';

  @override
  String get labelTotalSugar => 'Đường tổng';

  @override
  String get labelAddedSugar => 'Đường bổ sung';

  @override
  String get labelAddedSugarHelp => 'Chỉ nhập nếu nhãn ghi riêng; bỏ trống nếu chỉ ghi đường tổng (nhập 0 nếu là 0 g).';

  @override
  String get labelSodium => 'Natri';

  @override
  String get labelOtherMicros => 'Vi chất khác trên nhãn';

  @override
  String get labelAddMicro => 'Thêm vi chất';

  @override
  String get labelSaveForReuse => 'Lưu để dùng lại';

  @override
  String labelMineralName(String name) {
    return '$name (nguyên tố)';
  }

  @override
  String get labelRemoveRow => 'Xóa dòng chất';

  @override
  String get labelFolateMode => 'Cách ghi trên nhãn';

  @override
  String get labelFolicAcid => 'Axit folic';

  @override
  String get labelFolateWithFolic => 'Folate tổng (có tách axit folic)';

  @override
  String get labelFolate => 'Folate';

  @override
  String get labelAmount => 'Lượng trên nhãn';

  @override
  String get labelCheckMgUg => 'Kiểm tra lại mg và µg';

  @override
  String get labelFolicPart => 'Trong đó axit folic (µg)';

  @override
  String get labelUgConverted => 'µg (đã quy đổi trên nhãn)';

  @override
  String get labelUgActual => 'µg (lượng thực tế)';

  @override
  String get labelForm => 'Dạng';

  @override
  String get labelFormUnknown => 'Nhãn không ghi rõ';

  @override
  String get labelRetinol => 'Retinol / từ động vật';

  @override
  String get labelBetaCarotene => 'Beta-caroten / từ thực vật';

  @override
  String get labelNatural => 'Tự nhiên (d-alpha)';

  @override
  String get labelSynthetic => 'Tổng hợp (dl-alpha)';

  @override
  String get labelSyntheticPotency => 'Tổng hợp (dl-alpha, theo hoạt lực)';

  @override
  String get labelSyntheticMass => 'Tổng hợp (dl-alpha, theo khối lượng)';

  @override
  String get labelSourceUnknown => 'Không rõ nguồn';

  @override
  String get labelSaysFolicAcid => 'Nhãn ghi là axit folic';

  @override
  String get scheduleUlTitle => 'Lịch này vượt giới hạn an toàn';

  @override
  String get scheduleAddTitle => 'Đặt lịch';

  @override
  String get scheduleEditTitle => 'Sửa lịch';

  @override
  String get scheduleUlFoodNote => 'Chưa tính thức ăn; thức ăn sẽ cộng thêm khi bạn ghi nhật ký.';

  @override
  String get scheduleAskDoctor => 'Hỏi bác sĩ hoặc dược sĩ nếu cần.';

  @override
  String get scheduleEdit => 'Sửa lịch';

  @override
  String scheduleEndTitle(String time) {
    return 'Kết thúc lịch uống lúc $time?';
  }

  @override
  String get scheduleEndBody => 'Lịch sử đã uống trước đó vẫn được giữ.';

  @override
  String get scheduleEndAction => 'Xóa lịch';

  @override
  String get scheduleTime => 'Giờ uống';

  @override
  String scheduleSuggestion(String message) {
    return 'Gợi ý: $message';
  }

  @override
  String get scheduleDelete => 'Xóa lịch này';

  @override
  String get scheduleSavedFromTomorrow => 'Lịch mới áp dụng từ ngày mai.';

  @override
  String get scheduleEndsFromTomorrow => 'Lịch kết thúc từ ngày mai.';

  @override
  String get todayDosesTitle => 'Lần uống hôm nay';

  @override
  String get todayDosesEmpty => 'Chưa có lịch uống. Mở một sản phẩm để đặt lịch.';

  @override
  String doseProductFallback(String id) {
    return 'Sản phẩm #$id';
  }

  @override
  String doseServings(String servings) {
    return '$servings khẩu phần';
  }

  @override
  String get doseTaken => 'Đã uống';

  @override
  String doseTakenAt(String time) {
    return 'Đã uống $time';
  }

  @override
  String get doseSkipped => 'Đã bỏ qua';

  @override
  String get doseUnskip => 'Hủy bỏ qua';

  @override
  String get doseNotMarked => 'Chưa đánh dấu';

  @override
  String rowActionSemantics(String action, String row, String time) {
    return '$action, $row, $time';
  }

  @override
  String rowActionSemanticsNoTime(String action, String row) {
    return '$action, $row';
  }

  @override
  String get doseSkip => 'Bỏ qua';

  @override
  String get doseEarly => 'Uống sớm?';

  @override
  String get doseEarlyTitle => 'Uống sớm';

  @override
  String doseEarlyQuestion(String time) {
    return 'Ghi cho lần $time theo lịch hay lần uống thêm?';
  }

  @override
  String get doseEarlyExtra => 'Lần uống thêm';

  @override
  String doseEarlyScheduled(String time) {
    return 'Lần $time theo lịch';
  }

  @override
  String get doseExpiredTitle => 'Trừ vào hộp đã hết hạn?';

  @override
  String get doseExpiredBody =>
      'Sản phẩm này không còn hộp còn hạn. Bạn muốn trừ vào hộp đã hết hạn hay chỉ ghi lần uống?';

  @override
  String get doseExpiredSkip => 'Không trừ';

  @override
  String get doseExpiredDeduct => 'Trừ';

  @override
  String reminderSheetTitle(String time) {
    return 'Đến giờ uống · $time';
  }

  @override
  String reminderSheetEarlyTitle(String time) {
    return 'Uống sớm · $time';
  }

  @override
  String reminderSheetOverdueTitle(String time) {
    return 'Chưa đánh dấu · $time';
  }

  @override
  String get reminderUnitFallback => 'đơn vị';

  @override
  String get reminderNothingToLog => 'Không còn lần uống nào cần ghi.';

  @override
  String get reminderTimeLabel => 'Giờ uống';

  @override
  String reminderLogSelected(int count) {
    return 'Ghi đã chọn ($count)';
  }

  @override
  String get reminderLater => 'Để sau';

  @override
  String get productInfoTitle => 'Sản phẩm mới';

  @override
  String get productInfoEditTitle => 'Sửa sản phẩm';

  @override
  String get productNameLabel => 'Tên sản phẩm';

  @override
  String get brandSuggestSource => 'Tên hãng từ thư viện DSLD';

  @override
  String brandSuggestItemSemantics(String brand) {
    return 'Chọn hãng $brand';
  }

  @override
  String get productBarcodeLabel => 'Mã vạch (tùy chọn)';

  @override
  String get productCountUnitLabel => 'Đơn vị đếm';

  @override
  String productLabelUnitsLine(String units, String countUnit) {
    return 'Nhãn ghi lượng cho $units $countUnit';
  }

  @override
  String get productLabelUnitsPillLabel => 'Lượng trên nhãn tính cho mấy viên?';

  @override
  String productLabelUnitsLabel(String countUnit) {
    return 'Lượng trên nhãn tính cho bao nhiêu $countUnit?';
  }

  @override
  String get productLabelUnitsPillHelper => 'Xem dòng \"Serving Size\" trên nhãn. Không phải số viên bạn uống.';

  @override
  String get productLabelUnitsHelper => 'Xem dòng \"Serving Size\" trên nhãn. Không phải lượng bạn uống.';

  @override
  String get productUsualUnitsLabel => 'Mỗi lần uống';

  @override
  String productDoseResult(String units, String countUnit, String result) {
    return '$units $countUnit = $result';
  }

  @override
  String doseResultHelper(String result) {
    return '= $result';
  }

  @override
  String doseResultMore(String amounts, int count) {
    return '$amounts và $count chất khác';
  }

  @override
  String doseUsualEach(String units, String countUnit) {
    return 'Mỗi lần $units $countUnit';
  }

  @override
  String get productServingDiffPillTitle => 'Số viên đang lưu khác nhãn';

  @override
  String productServingDiffTitle(String countUnit) {
    return 'Số $countUnit đang lưu khác nhãn';
  }

  @override
  String productServingDiffLess(String amount, String labelUnits, String savedUnits, String countUnit) {
    return 'Thư viện nhãn: $amount cho $labelUnits $countUnit. Đang lưu: cho $savedUnits $countUnit, nên app tính thấp hơn nhãn. Xem lại nhãn trên hộp.';
  }

  @override
  String productServingDiffMore(String amount, String labelUnits, String savedUnits, String countUnit) {
    return 'Thư viện nhãn: $amount cho $labelUnits $countUnit. Đang lưu: cho $savedUnits $countUnit, nên app tính cao hơn nhãn. Xem lại nhãn trên hộp.';
  }

  @override
  String productServingFix(String units) {
    return 'Sửa thành $units';
  }

  @override
  String productServingKeep(String units) {
    return 'Giữ $units';
  }

  @override
  String get productServingFixed => 'Đã sửa theo nhãn';

  @override
  String get productServingCheckPill => 'Kiểm lại';

  @override
  String productServingChangeNote(String countUnit) {
    return 'Lịch và các lần đã uống giữ nguyên số $countUnit. Lần uống tới tính lượng chất theo số mới.';
  }

  @override
  String get productCountUnitChangeNote => 'Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị.';

  @override
  String get productCountUnitKindChangeNote =>
      'Số còn lại trong hộp và số mỗi lần giữ nguyên, chỉ đổi tên đơn vị. Kiểm lại số còn lại trong hộp.';

  @override
  String get productOpenBoxTitle => 'Hộp đang mở (tùy chọn)';

  @override
  String get boxRemainingLabel => 'Số còn lại';

  @override
  String get boxExpiryLabel => 'Hạn dùng';

  @override
  String get expiryHint => 'MM/YYYY';

  @override
  String get productNameRequired => 'Nhập tên sản phẩm.';

  @override
  String get productServingsInvalid => 'Nhập số lớn hơn 0.';

  @override
  String get boxRemainingMissing => 'Nhập số còn lại để lưu hạn dùng.';

  @override
  String get boxRemainingNegative => 'Số còn lại không được âm.';

  @override
  String get expiryInvalid => 'Nhập hạn dùng theo tháng/năm (MM/YYYY), tháng từ 01 đến 12.';

  @override
  String get productDetailTitle => 'Sản phẩm';

  @override
  String get productArchive => 'Lưu trữ sản phẩm';

  @override
  String get productArchiveTitle => 'Lưu trữ sản phẩm?';

  @override
  String omega3PurityLine(String name, int percent, String epaDha, String oil) {
    return '$name: $percent% ($epaDha/$oil mg)';
  }

  @override
  String omega3PurityLineSemantics(String name, int percent, String epaDha, String oil) {
    return '$name chiếm $percent% lượng dầu trên nhãn, $epaDha trên $oil mg';
  }

  @override
  String omega3PurityLineNoData(String name) {
    return '$name: chưa đủ số liệu trên nhãn';
  }

  @override
  String omega3PurityLineMismatch(String name) {
    return '$name: số trên nhãn chưa khớp';
  }

  @override
  String get productManage => 'Quản lý';

  @override
  String get productArchiveBody =>
      'Ẩn sản phẩm khỏi danh sách và dừng mọi lịch uống của nó từ hôm nay. Lịch sử đã uống vẫn được giữ. Xem lại hay dùng lại ở mục Đã lưu trữ, cuối tab Bổ sung.';

  @override
  String get productArchiveAction => 'Lưu trữ';

  @override
  String get productDelete => 'Xóa hẳn sản phẩm';

  @override
  String get productDeleteTitle => 'Xóa hẳn sản phẩm?';

  @override
  String productDeleteBody(String name) {
    return 'Xóa $name cùng thành phần, các hộp trong kho và lịch uống. Không hoàn tác được.';
  }

  @override
  String productDeleteSchedules(int count) {
    return '$count lịch uống đang chạy sẽ dừng.';
  }

  @override
  String productDeleteSchedulesShared(int count) {
    return '$count lịch uống đang chạy sẽ dừng, kể cả của người nhà.';
  }

  @override
  String get productDeleteArchiveHint => 'Nếu còn muốn dùng lại, hãy chọn Lưu trữ sản phẩm.';

  @override
  String productDeleteKeepsDoses(int count, String name) {
    return '$count lần uống đã ghi vẫn được giữ với tên $name, lượng chất không đổi.';
  }

  @override
  String get productDeleteAction => 'Xóa hẳn';

  @override
  String productDeleted(String name) {
    return 'Đã xóa hẳn $name';
  }

  @override
  String get productArchivedTag => 'Đã lưu trữ';

  @override
  String productDoseCount(int count) {
    return 'Đã uống $count lần';
  }

  @override
  String productDoseRange(String from, String to) {
    return 'Từ $from đến $to';
  }

  @override
  String productDoseOneDay(String date) {
    return 'Ngày $date';
  }

  @override
  String get productUnarchive => 'Dùng lại';

  @override
  String productUnarchived(String name) {
    return 'Đã đưa $name về danh sách';
  }

  @override
  String stockRemaining(String amount, String unit) {
    return 'Còn $amount $unit';
  }

  @override
  String get stockEmpty => 'Kho đã hết';

  @override
  String stockWithExpiry(String stock, String month) {
    return '$stock · HSD $month';
  }

  @override
  String stockExpired(String amount, String unit) {
    return 'Đã hết hạn: $amount $unit';
  }

  @override
  String stockBoxesHint(int count) {
    return '$count hộp · Chạm để xem / thêm hộp';
  }

  @override
  String get productLabelSection => 'Theo nhãn';

  @override
  String get productUsageSection => 'Bạn uống';

  @override
  String get productServingRow => 'Khẩu phần';

  @override
  String productAppCounts(String amount) {
    return 'App tính: $amount';
  }

  @override
  String productAppCountsOf(String amount, String nutrient) {
    return 'App tính: $amount $nutrient';
  }

  @override
  String get productLabelOthers => 'Nhãn còn ghi';

  @override
  String get productPerDay => 'Mỗi ngày theo lịch';

  @override
  String get productMaxDay => 'Ngày uống nhiều nhất';

  @override
  String productMoreNutrients(int count) {
    return 'Xem thêm $count chất';
  }

  @override
  String get productNoIngredients => 'Chưa có thành phần';

  @override
  String productLinesNeedReview(int count) {
    return 'Còn $count dòng cần kiểm. Chạm từng dòng để sửa.';
  }

  @override
  String get ingredientOther => 'Chất khác';

  @override
  String get ingredientUnknownForm => 'Chưa rõ dạng';

  @override
  String get ingredientVitEUnknownForm => 'dạng chưa rõ, tính như dạng tổng hợp';

  @override
  String get productSuggestedUse => 'Cách dùng trên nhãn';

  @override
  String get productOtherIngredients => 'Thành phần khác (theo nhãn)';

  @override
  String get productNoSchedule => 'Chưa có lịch uống';

  @override
  String productScheduleLine(String amount, String unit, String time) {
    return 'Mỗi ngày $amount $unit lúc $time';
  }

  @override
  String get productSetSchedule => 'Đặt lịch';

  @override
  String get productAddSchedule => 'Thêm lịch';

  @override
  String get productScheduleUntilToday => 'Còn đến hết hôm nay';

  @override
  String get productScheduleFromTomorrow => 'Từ ngày mai';

  @override
  String get productLogDose => 'Ghi lần uống';

  @override
  String get boxesTitle => 'Hộp';

  @override
  String get boxAdd => 'Thêm hộp';

  @override
  String get boxEdit => 'Sửa hộp';

  @override
  String boxRemainingUnit(String unit) {
    return 'Số còn lại ($unit)';
  }

  @override
  String get boxExpiryOptional => 'Hạn dùng (tùy chọn)';

  @override
  String get boxDeleteFailed => 'Không xóa được hộp. Thử lại.';

  @override
  String get boxesValid => 'Còn hạn';

  @override
  String get boxesExpired => 'Đã hết hạn';

  @override
  String get boxNoExpiry => 'Không ghi hạn dùng';

  @override
  String boxExpiry(String month) {
    return 'HSD $month';
  }

  @override
  String get boxesEmpty => 'Chưa có hộp nào.';

  @override
  String get boxesLoadFailed => 'Không tải được danh sách hộp.';

  @override
  String get supplementsLoadFailed => 'Không tải được danh sách sản phẩm.';

  @override
  String get supplementsEmpty => 'Chưa có sản phẩm bổ sung nào.';

  @override
  String get supplementsAddProduct => 'Thêm sản phẩm';

  @override
  String get supplementsStock => 'Kho';

  @override
  String supplementsArchivedRow(int count) {
    return 'Đã lưu trữ ($count)';
  }

  @override
  String get supplementsAllArchived => 'Không có sản phẩm nào đang dùng.';

  @override
  String supplementsViewArchived(int count) {
    return 'Xem $count sản phẩm đã lưu trữ';
  }

  @override
  String get archivedProductsTitle => 'Sản phẩm đã lưu trữ';

  @override
  String get archivedProductsEmpty => 'Không còn sản phẩm nào đã lưu trữ.';

  @override
  String archivedLastTaken(String date) {
    return 'Uống lần cuối $date';
  }

  @override
  String get archivedNeverTaken => 'Chưa uống lần nào';

  @override
  String archivedWithStock(String taken, String amount, String unit) {
    return '$taken · còn $amount $unit';
  }

  @override
  String get stockLowPill => 'Sắp hết';

  @override
  String get scheduleNoticePill => 'Lưu ý lịch';

  @override
  String supplementsOverLimitLine(String nutrients) {
    return 'Lịch vượt giới hạn: $nutrients';
  }

  @override
  String get dsldSearchHint => 'Tên sản phẩm, mã vạch';

  @override
  String get dsldUnavailable => 'Thư viện nhãn tạm thời không khả dụng, vẫn dùng được chụp nhãn.';

  @override
  String get dsldSearchPrompt => 'Nhập tên sản phẩm hoặc tên hãng (tiếng Anh trên nhãn).';

  @override
  String get dsldNoResults => 'Không thấy kết quả phù hợp.';

  @override
  String get dsldScanLabel => 'Chụp ảnh nhãn';

  @override
  String get dsldNotFoundScan => 'Không thấy sản phẩm? Chụp ảnh bảng thành phần';

  @override
  String get openSettingsAction => 'Mở cài đặt';

  @override
  String get closeAction => 'Đóng';

  @override
  String get editAction => 'Sửa';

  @override
  String get scanTorchOn => 'Bật đèn pin';

  @override
  String get scanTorchOff => 'Tắt đèn pin';

  @override
  String get scanHint => 'Đưa mã vạch vào khung để tìm sản phẩm đã lưu hoặc trong thư viện nhãn.';

  @override
  String get scanFoundSaved => 'Đã tìm thấy sản phẩm đã lưu.';

  @override
  String get scanFoundArchived => 'Sản phẩm này đã lưu trữ.';

  @override
  String get scanNotInLibrary => 'Chưa thấy trong thư viện nhãn. Hãy chụp bảng thành phần hoặc nhập tay.';

  @override
  String get scanLookupFailed => 'Chưa tra được mã vạch. Thử lại.';

  @override
  String get scanPickVersionTitle => 'Chọn phiên bản nhãn';

  @override
  String scanPickVersionBody(String barcode, int count) {
    return 'Mã $barcode có $count bản ghi:';
  }

  @override
  String get scanCameraDenied => 'Chưa có quyền máy ảnh. Bạn có thể mở cài đặt, chọn ảnh từ thư viện hoặc nhập tay.';

  @override
  String get scanPhotosDenied => 'Chưa có quyền xem ảnh. Bạn có thể mở cài đặt, chụp ảnh nhãn hoặc nhập tay.';

  @override
  String get datePickerConfirm => 'Chọn';

  @override
  String get homeRecipeSearchIntro => 'Gõ tên nguyên liệu, có dấu hay không dấu đều được.';

  @override
  String get homeRecipeRemoveMissing => 'Có nguyên liệu không còn trong thư viện. Xóa nguyên liệu đó rồi lưu.';

  @override
  String get workoutQuickLog => 'Ghi';

  @override
  String workoutQuickLogSemantics(String name, String minutes) {
    return 'Ghi $name $minutes phút';
  }

  @override
  String workoutQuickMinutes(String minutes) {
    return '$minutes phút';
  }

  @override
  String workoutQuickMinutesKcal(String minutes, int kcal) {
    return '$minutes phút · $kcal kcal';
  }

  @override
  String workoutQuickLoggedSnack(String name, String minutes) {
    return 'Đã ghi $name · $minutes phút';
  }

  @override
  String workoutQuickLoggedPlanSnack(String name, String minutes, String time) {
    return 'Đã ghi $name · $minutes phút, tính cho buổi $time theo lịch';
  }

  @override
  String workoutLoggedSnack(String name) {
    return 'Đã ghi $name';
  }

  @override
  String workoutUpdatedSnack(String name) {
    return 'Đã lưu $name';
  }

  @override
  String workoutPlannedSnack(String time) {
    return 'Đã đặt lịch tập $time hôm nay';
  }

  @override
  String workoutPlanReplaceMany(int count) {
    return 'Cả buổi $count hoạt động được đánh dấu đã tập';
  }

  @override
  String get privacyExportSubtitle => 'Tệp JSON để xem hoặc chuyển đi. Không dùng để khôi phục.';

  @override
  String savedNameSnack(String name) {
    return 'Đã lưu $name';
  }

  @override
  String get changesSavedSnack => 'Đã lưu thay đổi.';

  @override
  String get boxAddedSnack => 'Đã thêm hộp.';

  @override
  String get productArchivedSnack => 'Đã lưu trữ sản phẩm.';

  @override
  String get finishedBoxesEmpty => 'Chưa có hộp nào dùng hết.';

  @override
  String get nutrientPreviousDay => 'Ngày trước';

  @override
  String get nutrientNextDay => 'Ngày sau';

  @override
  String get nutrientHistoryTapHint => 'Chạm một cột để xem ngày đó.';

  @override
  String waterDrunkToday(String ml) {
    return 'Đã uống hôm nay: $ml ml';
  }

  @override
  String get waterUnscheduledHeader => 'Ngoài thời gian biểu';

  @override
  String get diaryFilterEmpty => 'Chưa có mục nào thuộc loại này trong ngày.';

  @override
  String get dayTimesConfirmIntro =>
      'Hỏi một lần trước khi đặt lịch, để app điền sẵn giờ. Để nguyên rồi bấm Tiếp tục cũng được, sửa lại ở Tôi → Giờ trong ngày.';

  @override
  String get scheduleSavedRemindersOff => 'Đã lưu lịch. Nhắc giờ đang tắt nên sẽ không có thông báo.';

  @override
  String get scheduleSaved => 'Đã lưu lịch.';

  @override
  String slotEndDatedNote(String names) {
    return 'Lịch có ngày kết thúc ở giờ này sửa ở Chi tiết sản phẩm: $names.';
  }

  @override
  String get slotPickProductHint => 'Chọn ít nhất một sản phẩm để lưu.';

  @override
  String get endDateClear => 'Bỏ ngày kết thúc';

  @override
  String scanImagesAdded(int added, int total) {
    return 'Đã thêm $added ảnh (tổng $total). Có thể chụp thêm mặt khác rồi bấm Đọc $total ảnh.';
  }

  @override
  String get scanPickFailed => 'Chưa chọn hoặc chụp được ảnh. Thử lại.';

  @override
  String get scanReadingOne => 'Đang đọc chữ trên ảnh...';

  @override
  String scanReadingImage(int index, int total) {
    return 'Đang đọc ảnh $index/$total...';
  }

  @override
  String get scanReadFailed => 'Không đọc được chữ từ ảnh. Thử lại hoặc nhập tay.';

  @override
  String get scanBarcodeButton => 'Quét mã vạch';

  @override
  String get dsldPreparing => 'Đang chuẩn bị thư viện nhãn (lần đầu)...';

  @override
  String scanImagesTitle(int count) {
    return 'Ảnh đã chọn ($count)';
  }

  @override
  String scanImageItem(int index) {
    return 'Ảnh $index';
  }

  @override
  String get scanRemoveImage => 'Xóa ảnh';

  @override
  String scanAnalyze(int count) {
    return 'Đọc $count ảnh';
  }

  @override
  String get scanCapture => 'Chụp ảnh nhãn (tên, thành phần)';

  @override
  String get scanCaptureMore => 'Chụp thêm ảnh khác';

  @override
  String get scanPickGallery => 'Chọn ảnh từ thư viện';

  @override
  String get scanPickGalleryMore => 'Chọn thêm ảnh từ thư viện';

  @override
  String get scanManual => 'Nhập tay từng dòng';

  @override
  String get confirmTitle => 'Xác nhận thành phần';

  @override
  String get confirmEditIntro => 'Thay đổi thành phần chỉ áp dụng cho lần uống mới.';

  @override
  String get confirmDsldIntro => 'Điền sẵn từ thư viện nhãn Mỹ (NIH DSLD). Kiểm tra lại trước khi lưu.';

  @override
  String get confirmIntro => 'Kiểm tra và đánh dấu xác nhận từng dòng trước khi lưu.';

  @override
  String confirmReviewCount(int count) {
    return 'Còn $count dòng cần kiểm. Bấm Sửa ở từng dòng.';
  }

  @override
  String confirmAll(int count) {
    return 'Xác nhận tất cả ($count)';
  }

  @override
  String confirmSelectAll(int count) {
    return 'Chọn tất cả ($count)';
  }

  @override
  String get confirmDeselectAll => 'Bỏ chọn tất cả';

  @override
  String get confirmNoLines => 'Chưa có dòng thành phần nào.';

  @override
  String get confirmAddLine => 'Thêm dòng thành phần';

  @override
  String confirmOcrText(int count) {
    return 'Chữ đã đọc từ ảnh ($count dòng)';
  }

  @override
  String confirmUnrecognizedTitle(int count) {
    return 'Chưa nhận ra ($count)';
  }

  @override
  String get confirmUnrecognizedHint => 'Hàng có số trên nhãn nhưng app chưa biết là chất gì. Thêm nếu cần.';

  @override
  String confirmUnrecognizedLeft(int count) {
    return 'Còn $count dòng chưa nhận ra';
  }

  @override
  String get confirmUnrecognizedAdd => 'Thêm';

  @override
  String confirmUnrecognizedAddSemantics(String text) {
    return 'Thêm $text';
  }

  @override
  String confirmUncountedTitle(int count) {
    return 'Nhãn không ghi lượng ($count)';
  }

  @override
  String get confirmUncountedHint => 'App không tính các chất này vào tổng và cảnh báo. Thêm nếu bạn biết lượng.';

  @override
  String confirmUncountedLeft(int count) {
    return '$count chất không ghi lượng';
  }

  @override
  String uncountedPrinted(String printed) {
    return 'Nhãn chỉ ghi $printed';
  }

  @override
  String uncountedPercent(String value) {
    return '$value%';
  }

  @override
  String uncountedAmount(String value, String unit) {
    return '$value $unit';
  }

  @override
  String uncountedLessThanSpoken(String amount) {
    return 'dưới $amount';
  }

  @override
  String uncountedNotePercent(String printed) {
    return '$printed, không ghi lượng.';
  }

  @override
  String uncountedNoteLessThan(String printed) {
    return '$printed, không ghi lượng chính xác.';
  }

  @override
  String labelRowImageSemantics(String text) {
    return 'Ảnh hàng trên nhãn: $text. Chạm để phóng to.';
  }

  @override
  String get labelImageTitle => 'Ảnh nhãn';

  @override
  String get confirmContinue => 'Tiếp tục';

  @override
  String confirmCount(Object done, Object total) {
    return 'Đã xác nhận $done/$total dòng';
  }

  @override
  String get ingredientNotChosen => 'Chưa chọn chất';

  @override
  String ingredientUnitUnknown(String amount) {
    return '$amount · Chưa rõ đơn vị';
  }

  @override
  String ingredientCompoundLine(String form, String amount, String elemental, String unit) {
    return '$form · nhãn $amount → nguyên tố $elemental $unit';
  }

  @override
  String ingredientFolicAcidPart(String detail, String amount) {
    return '$detail · trong đó axit folic $amount µg';
  }

  @override
  String ingredientAmountWithLabelForm(String detail, String form) {
    return '$detail · $form';
  }

  @override
  String ingredientCountedAs(String detail, String amount, String unit) {
    return '$detail · tính là $amount $unit';
  }

  @override
  String ingredientCautious(String detail) {
    return '$detail · tính thận trọng';
  }

  @override
  String get labelFormFieldLabel => 'Dạng trên nhãn (không bắt buộc)';

  @override
  String get labelFormFieldHelper => 'Chữ trên nhãn sau \"as\" hoặc trong ngoặc. Chỉ để xem, không đổi cách tính.';

  @override
  String get labelFormClear => 'Xóa dạng trên nhãn';

  @override
  String ingredientWithForm(String form, String detail) {
    return '$form · $detail';
  }

  @override
  String get reviewNoAmount => 'Chưa có lượng. Bấm Sửa và nhập theo nhãn.';

  @override
  String get reviewNoUnit => 'Chưa đọc được đơn vị. Bấm Sửa và chọn đơn vị theo nhãn.';

  @override
  String reviewUnitIncompatible(String unit) {
    return 'Đơn vị \"$unit\" chưa phù hợp với chất này. Bấm Sửa để chọn lại.';
  }

  @override
  String get largeAmountWarning => 'Số này khá lớn so với mức thông thường, hãy kiểm lại đơn vị mg/µg trên nhãn.';

  @override
  String get reviewSemantics => 'Cần kiểm, bấm Sửa';

  @override
  String get removeLineTooltip => 'Xóa dòng';

  @override
  String get editLineTitle => 'Sửa dòng';

  @override
  String get editLineNewTitle => 'Thêm dòng';

  @override
  String get nutrientLabel => 'Chất dinh dưỡng';

  @override
  String get otherNutrientOption => 'Chất khác (không tính giới hạn)';

  @override
  String get freeNameLabel => 'Tên chất (vd. Coenzyme Q10)';

  @override
  String get amountPerServingLabel => 'Lượng mỗi khẩu phần';

  @override
  String get unitFieldLabel => 'Đơn vị';

  @override
  String get folateMethylByMassNote => 'Nhãn không ghi µg DFE, nên tính như axit folic.';

  @override
  String get formOnLabel => 'Số trên nhãn tính theo';

  @override
  String get elementalOption => 'Nguyên tố (elemental)';

  @override
  String get unknownFormCautious => 'Chưa rõ dạng (tính thận trọng)';

  @override
  String get vitEFormLabel => 'Vitamin E tính theo';

  @override
  String get vitENatural => 'Tự nhiên (d-alpha)';

  @override
  String get vitESynthetic => 'Tổng hợp (dl-alpha)';

  @override
  String get folateFormLabel => 'Folate tính theo';

  @override
  String get folateFolicAcid => 'Axit folic (tính giới hạn)';

  @override
  String get folateNatural => 'Folate tự nhiên, methylfolate (không tính giới hạn)';

  @override
  String get vitAFormLabel => 'Vitamin A tính theo';

  @override
  String get vitARetinol => 'Retinol / Retinyl (tính giới hạn)';

  @override
  String get vitABetaCarotene => 'Beta-caroten (không tính giới hạn)';

  @override
  String get vitABetaCaroteneMass => 'Khối lượng beta-caroten (2 µg = 1 µg vitamin A)';

  @override
  String get formNameRetinol => 'Retinol';

  @override
  String get formNameBetaCarotene => 'Beta-caroten';

  @override
  String get formNameFolicAcid => 'Axit folic';

  @override
  String get formNameNaturalFolate => 'Folate tự nhiên, methylfolate';

  @override
  String get confirmLineAction => 'Xác nhận';

  @override
  String get amountPositiveError => 'Nhập lượng lớn hơn 0.';

  @override
  String get unitRequiredError => 'Chọn đơn vị theo nhãn.';

  @override
  String get nutrientRequiredError => 'Chọn chất dinh dưỡng.';

  @override
  String get freeNameRequiredError => 'Nhập tên chất.';

  @override
  String get unitIncompatibleError => 'Đơn vị này không phù hợp với chất đã chọn.';

  @override
  String get doseLogTitle => 'Ghi bổ sung';

  @override
  String get doseNewTitle => 'Ghi lần uống';

  @override
  String get doseChooseProduct => 'Chọn sản phẩm';

  @override
  String get doseNoProducts => 'Chưa có sản phẩm nào trong Kho.';

  @override
  String get doseQuickLog => 'Ghi';

  @override
  String doseQuickLogSemantics(String units, String countUnit, String name) {
    return 'Ghi $units $countUnit $name';
  }

  @override
  String get doseOneOffOption => 'Ghi một lần (không lưu vào Kho)';

  @override
  String get doseEditTitle => 'Sửa lần uống';

  @override
  String get doseNameField => 'Tên sản phẩm (tùy chọn)';

  @override
  String get doseOneOffHint => 'Nhập đúng lượng trong một lần dùng, theo nhãn. Để trống ô lượng thì bỏ chất đó.';

  @override
  String get doseAmountField => 'Lượng';

  @override
  String get doseVitENatural => 'Dạng tự nhiên (d-alpha)';

  @override
  String get doseVitESynthetic => 'Dạng tổng hợp (dl-alpha)';

  @override
  String get doseVitAPreformed => 'Dạng có sẵn (retinol, retinyl)';

  @override
  String get doseVitABetaHint => 'Tắt nếu nhãn ghi beta-caroten';

  @override
  String get doseAddNutrient => 'Thêm chất';

  @override
  String get doseNoLines => 'Nhập ít nhất một chất.';

  @override
  String get waterLogTitle => 'Ghi nước';

  @override
  String get waterEditTitle => 'Sửa lần uống nước';

  @override
  String loggingForDay(int day, int month) {
    return 'Đang ghi cho $day/$month';
  }

  @override
  String get waterQuickPick => 'Chọn nhanh (ml)';

  @override
  String waterPresetMl(int ml) {
    return '$ml ml';
  }

  @override
  String get waterOtherAmount => 'Số khác';

  @override
  String get waterTime => 'Giờ';

  @override
  String get waterInvalid => 'Nhập lượng nước từ 1 đến 5.000 ml.';

  @override
  String waterQuickAdd(int ml) {
    return '+$ml ml';
  }

  @override
  String waterQuickAddSemantics(int ml) {
    return 'Thêm $ml mililit nước';
  }

  @override
  String get waterQuickOther => 'Khác…';

  @override
  String waterQuickAddedSnack(String ml, String total) {
    return 'Đã thêm $ml ml · tổng $total ml';
  }

  @override
  String get waterAddSheetTitle => 'Thêm nước';

  @override
  String get waterAddSheetAction => 'Thêm';

  @override
  String get removeFromDiary => 'Xóa khỏi nhật ký';

  @override
  String get workoutAddTitle => 'Thêm buổi tập';

  @override
  String get workoutEditTitle => 'Sửa buổi tập';

  @override
  String get workoutSearch => 'Tìm hoạt động';

  @override
  String get workoutPickRequired => 'Chọn một hoạt động.';

  @override
  String get workoutNoMatch => 'Không có hoạt động khớp.';

  @override
  String get workoutDuration => 'Thời lượng';

  @override
  String get workoutMinutesSuffix => 'phút';

  @override
  String workoutSummary(String name, int kcal) {
    return '$name: khoảng $kcal kcal';
  }

  @override
  String workoutSummaryMet(String name, String met) {
    return '$name: gắng sức gấp $met lần lúc ngồi yên';
  }

  @override
  String get workoutAdultAgeNote => 'Calo ước tính theo số liệu của người 19–59 tuổi.';

  @override
  String workoutEnergy(int kcal) {
    return 'Khoảng $kcal kcal';
  }

  @override
  String workoutMet(String met) {
    return 'Gắng sức gấp $met lần lúc ngồi yên';
  }

  @override
  String get workoutActivity => 'Hoạt động';

  @override
  String get workoutRecent => 'Gần đây';

  @override
  String get workoutOthers => 'Hoạt động khác';

  @override
  String get workoutMine => 'Hoạt động của bạn';

  @override
  String get workoutAddActivity => 'Thêm hoạt động';

  @override
  String get workoutAddActivityHint => 'Hoạt động chưa có trong danh sách';

  @override
  String workoutAddNamed(String name) {
    return 'Thêm “$name”';
  }

  @override
  String workoutActivityMenu(String name) {
    return 'Việc khác với $name';
  }

  @override
  String get workoutNoKcal => 'Chưa có số calo';

  @override
  String workoutSummaryCustom(String name, int kcal) {
    return '$name: $kcal kcal (số bạn nhập)';
  }

  @override
  String workoutSummaryCustomNoKcal(String name) {
    return '$name: chưa có số calo';
  }

  @override
  String workoutEnergyCustom(int kcal) {
    return '$kcal kcal (số bạn nhập)';
  }

  @override
  String get customActivityAddTitle => 'Thêm hoạt động';

  @override
  String get customActivityEditTitle => 'Sửa hoạt động';

  @override
  String get customActivityName => 'Tên hoạt động';

  @override
  String get customActivityNameRequired => 'Nhập tên hoạt động';

  @override
  String get customActivityNameTaken => 'Đã có hoạt động tên này';

  @override
  String get customActivityIntensity => 'Mức gắng sức';

  @override
  String get customActivityLight => 'Nhẹ';

  @override
  String get customActivityLightHint => 'Không tính vào phút vận động';

  @override
  String get customActivityModerate => 'Vừa';

  @override
  String get customActivityModerateHint => 'Tính vào phút vận động vừa';

  @override
  String get customActivityVigorous => 'Mạnh';

  @override
  String get customActivityVigorousHint => 'Mỗi phút tính bằng 2 phút vận động vừa';

  @override
  String get customActivityKcal => 'Calo của 1 giờ';

  @override
  String get customActivityKcalSuffix => 'kcal';

  @override
  String get customActivityKcalHelper =>
      'Không bắt buộc. Số bạn tự nhập, app không kiểm; để trống thì buổi tập không có số calo.';

  @override
  String get customActivityKcalInvalid => 'Nhập số lớn hơn 0, tối đa 2.000';

  @override
  String get customActivityStrength => 'Tập tăng cơ';

  @override
  String get customActivityStrengthHint => 'Ngày có buổi tập này được đếm vào số ngày tập tăng cơ';

  @override
  String get customActivityAerobic => 'Có cả vận động liên tục';

  @override
  String get customActivityAerobicHint => 'Như đi nhanh, đạp xe. Tắt thì không cộng vào phút vận động';

  @override
  String get customActivityStrengthOnlyHint => 'Chỉ tính ngày tập tăng cơ';

  @override
  String get customActivityDelete => 'Xóa hoạt động';

  @override
  String get workoutTime => 'Giờ';

  @override
  String profileAgeInvalid(int minAge) {
    return 'Nhập tuổi từ $minAge đến 120.';
  }

  @override
  String profileAgeTooYoung(int minAge) {
    return 'WholeWell hiện chỉ hỗ trợ từ $minAge tuổi.';
  }

  @override
  String get profileSaved => 'Đã lưu hồ sơ.';

  @override
  String get profilePregnancyNote =>
      'Nếu bạn mang thai hoặc cho con bú, bản này của WholeWell chưa hỗ trợ. Bạn có thể xuất dữ liệu ở Tôi → Quyền riêng tư.';

  @override
  String get wipeAllAction => 'Xóa toàn bộ dữ liệu';

  @override
  String get wipeTitle => 'Xóa toàn bộ dữ liệu?';

  @override
  String get wipeBody => 'Mọi dữ liệu trên máy này sẽ bị xóa và không lấy lại được, trừ khi bạn có bản sao lưu.';

  @override
  String get wipeExportedFilesNote => 'Tệp sao lưu bạn đã xuất ra ngoài thì app không xóa được.';

  @override
  String wipeTypeToConfirm(String word) {
    return 'Gõ $word để xác nhận.';
  }

  @override
  String get wipeConfirmWord => 'XÓA';

  @override
  String get wipeConfirmAction => 'Xóa toàn bộ';

  @override
  String get wipeFailedSnack => 'Chưa xóa được dữ liệu. Thử lại';

  @override
  String get dayTimesIntro => 'Dùng để tự chọn bữa ăn và gợi ý xếp lịch.';

  @override
  String get dayTimesWake => 'Thức dậy';

  @override
  String get dayTimesBreakfast => 'Bữa sáng';

  @override
  String get dayTimesLunch => 'Bữa trưa';

  @override
  String get dayTimesDinner => 'Bữa tối';

  @override
  String get dayTimesSleep => 'Đi ngủ';

  @override
  String get dayTimesAllMealsOff => 'Đã tắt hết bữa chính — món mới mặc định vào Phụ.';

  @override
  String get dayTimesConfirmContinue => 'Tiếp tục';

  @override
  String get dayTimesSaved => 'Đã lưu giờ trong ngày.';

  @override
  String get remindersIntro => 'Nhận thông báo khi tới giờ uống bổ sung, uống nước, tập.';

  @override
  String get remindersPrivacyNotes =>
      '• Thông báo nhắc uống bổ sung hiện tên sản phẩm và lượng đã đặt (ví dụ \"2 viên\"), cả trên màn hình khóa; không hiện tên chất hay hàm lượng.\n• Thông báo sắp hết hiện tên sản phẩm và số còn lại; thông báo tới tháng hết hạn hiện tên sản phẩm và tháng hết hạn.\n• Nhắc uống nước hiện giờ và lượng nước, cả trên màn hình khóa.\n• Nhắc tập hiện giờ, số hoạt động và tổng số phút, không hiện tên hoạt động.\n• Bấm \"Đã uống\" cần mở khóa máy trước khi ghi.';

  @override
  String get remindersConsent => 'Tôi đồng ý bật thông báo nhắc giờ trên máy này';

  @override
  String get remindersEnable => 'Bật nhắc giờ';

  @override
  String get remindersSwitch => 'Thông báo nhắc giờ';

  @override
  String get remindersSwitchHint =>
      'Thông báo hiện tên sản phẩm và lượng đã đặt, cả trên màn hình khóa. Bấm \"Đã uống\" cần mở khóa máy trước khi ghi.';

  @override
  String get remindersGroupReminder => 'Nhắc giờ';

  @override
  String get remindersGroupOther => 'Khác';

  @override
  String get remindersNoPermission => 'Chưa có quyền gửi thông báo trên máy này.';

  @override
  String get remindersInexact =>
      'Máy chưa cho WholeWell nhắc đúng giờ. Khi app đã đóng, thông báo có thể trễ cả giờ, có khi tới lúc mở app mới hiện.';

  @override
  String get remindersAllowExact => 'Cho phép nhắc đúng giờ';

  @override
  String get privacyConsentsHeader => 'Đồng ý đã cho';

  @override
  String get privacyHealthConsent => 'Xử lý dữ liệu sức khỏe';

  @override
  String get privacyNoInfo => 'Chưa có thông tin';

  @override
  String get privacyWithdraw => 'Rút đồng ý';

  @override
  String get privacyWithdrawTitle => 'Rút đồng ý?';

  @override
  String get privacyWithdrawBody =>
      'Rút đồng ý sẽ xóa mọi dữ liệu trên máy này. Nếu có bản sao lưu, bạn có thể khôi phục sau.';

  @override
  String get privacyCloudHeader => 'Sao lưu đám mây';

  @override
  String privacyDriveOn(String account) {
    return 'Google Drive: Đang bật ($account)';
  }

  @override
  String get privacyDriveConnected => 'đã kết nối';

  @override
  String get privacyDriveOff => 'Google Drive: chưa bật';

  @override
  String get privacyDocsHeader => 'Tài liệu';

  @override
  String get privacyDataHeader => 'Dữ liệu của bạn';

  @override
  String get privacyExport => 'Xuất dữ liệu';

  @override
  String get privacyExportBody => 'Tệp này không được mã hóa. Ai có tệp đều đọc được.';

  @override
  String get privacyExportContinue => 'Xuất';

  @override
  String get privacyExportFailed => 'Chưa xuất được dữ liệu. Thử lại, hoặc chọn chỗ lưu khác.';

  @override
  String get privacyExported => 'Đã xuất dữ liệu JSON.';

  @override
  String get privacyErrorLogExport => 'Xuất nhật ký lỗi';

  @override
  String get privacyErrorLogExportSubtitle => 'Tệp chữ để gửi khi app chạy sai. Không có dữ liệu sức khỏe.';

  @override
  String get privacyErrorLogEmpty => 'Chưa có lỗi nào được ghi.';

  @override
  String get privacyErrorLogSaved => 'Đã lưu nhật ký lỗi.';

  @override
  String get privacyErrorLogFailed => 'Chưa lưu được nhật ký lỗi. Thử lại, hoặc chọn chỗ lưu khác.';

  @override
  String sourcesPackVersion(String version) {
    return 'Phiên bản gói dữ liệu: $version';
  }

  @override
  String get sourcesRulesHeader => 'Quy tắc lịch uống (NIH ODS)';

  @override
  String sourcesRuleSource(String title, String date) {
    return 'Nguồn: $title · Tra ngày $date';
  }

  @override
  String sourcesQuote(String quote) {
    return 'Trích: \"$quote\"';
  }

  @override
  String get sourcesAllHeader => 'Tất cả nguồn chuẩn';

  @override
  String sourcesRetrievedDate(String date) {
    return 'Tra ngày $date';
  }

  @override
  String get sourcesLinkFailed => 'Không mở được trang này.';

  @override
  String get sourcesLinkCopied => 'Đã chép đường dẫn.';

  @override
  String get nutrientDetailTitle => 'Chi tiết chất';

  @override
  String get nutrientNoData => 'Chưa có dữ liệu cho chất này.';

  @override
  String get nutrientModeToday => 'Hôm nay';

  @override
  String get nutrientMode7Days => '7 ngày';

  @override
  String nutrientTotal(String amount, String unit) {
    return 'Tổng mọi nguồn: $amount $unit';
  }

  @override
  String nutrientAverage(int days, String amount, String unit) {
    return 'Trung bình $days ngày có ghi: $amount $unit/ngày';
  }

  @override
  String nutrientPercentTarget(int pct, String target) {
    return '$pct% mức khuyến nghị $target';
  }

  @override
  String nutrientPercentTargetCaution(int pct, String target) {
    return '$pct% mức tham chiếu $target';
  }

  @override
  String nutrientPercentEstimate(int pct, String target) {
    return '$pct% mức ước tính $target';
  }

  @override
  String nutrientPercentEstimateCaution(int pct, String target) {
    return '$pct% mức tham chiếu $target (ước tính)';
  }

  @override
  String nutrientProgressSemantics(String name, String amount, String target, String unit) {
    return '$name, $amount trên $target $unit';
  }

  @override
  String get nutrientEstimateNote => 'Chưa đủ dữ liệu để đặt mức khuyến nghị chính thức; đây là mức ước tính.';

  @override
  String get nutrientCompoundNameNote =>
      'Có thành phần chỉ ghi tên hợp chất: app tính cả con số trên nhãn, lượng nguyên tố thật có thể thấp hơn.';

  @override
  String nutrientFromFood(String amount, String unit) {
    return 'Thực phẩm $amount $unit';
  }

  @override
  String nutrientFromSupplement(String amount, String unit) {
    return 'Bổ sung $amount $unit';
  }

  @override
  String get nutrientUlHeader => 'Tính vào giới hạn an toàn';

  @override
  String nutrientUlAmount(String amount, String ul, String unit) {
    return '$amount / $ul $unit';
  }

  @override
  String get nutrientUlExceeded => 'Vượt giới hạn an toàn';

  @override
  String get nutrientUlScopeVitA =>
      'Chỉ tính retinol (bổ sung, thực phẩm tăng cường, nguồn động vật), không tính beta-caroten.';

  @override
  String get nutrientUlScopeFolate =>
      'Chỉ tính axit folic (bổ sung, thực phẩm tăng cường), không tính folate tự nhiên.';

  @override
  String get nutrientUlScopeTotal => 'Tính mọi nguồn (thực phẩm, tăng cường, bổ sung).';

  @override
  String get nutrientUlScopeSupplement => 'Chỉ tính bổ sung bạn ghi, không tính thức ăn.';

  @override
  String get nutrientUlScopeSynthetic => 'Chỉ tính từ bổ sung và thực phẩm tăng cường.';

  @override
  String get nutrientNoMedicines => 'Thuốc chỉ được tính nếu bạn ghi thành phần của nó như một sản phẩm bổ sung.';

  @override
  String get nutrientNoUl => 'Chưa có giới hạn an toàn được đặt cho chất này.';

  @override
  String get nutrientIronNote => 'Vitamin C hỗ trợ hấp thu sắt không heme (sắt từ nguồn thực vật).';

  @override
  String get nutrientContribHeader => 'Đóng góp hôm nay';

  @override
  String nutrientContribHeaderDay(String day) {
    return 'Đóng góp $day';
  }

  @override
  String nutrientContribEmpty(String name) {
    return 'Chưa có mục nào đóng góp $name trong ngày này.';
  }

  @override
  String get nutrientCountsUl => 'tính giới hạn';

  @override
  String get nutrientNotCountsUl => 'không tính giới hạn';

  @override
  String get nutrientDoseDefaultName => 'Bổ sung';

  @override
  String get nutrientSourceSupplement => 'bổ sung';

  @override
  String nutrientForm(String form) {
    return 'dạng $form';
  }

  @override
  String get nutrientFormUnknown => 'chưa rõ dạng';

  @override
  String nutrientLabelAmount(String amount, String unit) {
    return 'nhãn $amount $unit';
  }

  @override
  String nutrientGroupDoseCount(int count) {
    return '$count lần uống';
  }

  @override
  String nutrientGroupFoodCount(int count) {
    return '$count lần ghi';
  }

  @override
  String get nutrientManyForms => 'nhiều dạng';

  @override
  String get nutrientGroupExpandHint => 'xem từng lần';

  @override
  String nutrientFoodDays(int days) {
    return 'Có món ăn: $days ngày.';
  }

  @override
  String get nutrientNiacinFoodNote => 'Chưa gồm phần cơ thể tự tạo từ chất đạm, nên lượng thật có thể cao hơn.';

  @override
  String get nutrientFattyAcidFoodNote =>
      'Một số món chỉ có số gộp của nhóm axit béo này, nên lượng thật có thể thấp hơn.';

  @override
  String get nutrientNiacinUlFoodNote =>
      'Món trong thư viện không tách phần niacin thêm vào, nên không được tính vào giới hạn.';

  @override
  String get nutrientMethylfolateUlNote => 'Nhãn không ghi µg DFE, nên 5-MTHF được tính như axit folic.';

  @override
  String nutrientNoFoodDataNote(String name) {
    return 'Thư viện món ăn hầu như chưa có số liệu $name, nên lượng từ món ăn có thể chưa được tính.';
  }

  @override
  String nutrientFoodTitle(String name, String portion) {
    return '$name · $portion';
  }

  @override
  String get nutrientSourceFood => 'thực phẩm';

  @override
  String get nutrientSourceFortified => 'thực phẩm tăng cường';

  @override
  String get nutrient7DaysHeader => '7 ngày qua';

  @override
  String nutrient7DaysHeaderDay(String day) {
    return '7 ngày đến $day';
  }

  @override
  String get nutrient7DaysEmpty => 'Chưa có dữ liệu trong 7 ngày qua.';

  @override
  String nutrientTargetLegend(String value, String unit) {
    return 'Mức khuyến nghị ($value $unit)';
  }

  @override
  String nutrientTargetLegendCaution(String value, String unit) {
    return 'Mức tham chiếu ($value $unit)';
  }

  @override
  String nutrientUlLegend(String value, String unit) {
    return 'Giới hạn an toàn ($value $unit)';
  }

  @override
  String nutrientDayLabel(int day, int month) {
    return '$day/$month';
  }

  @override
  String nutrientDayUlSemantics(int day, int month, String amount, String unit, String limitAmount, String limitUnit) {
    return '$day/$month: $amount $unit, tính vào giới hạn $limitAmount $limitUnit';
  }

  @override
  String get nutrientUlPartLegend => 'Phần tính vào giới hạn';

  @override
  String nutrientDaySemantics(int day, int month, String amount, String unit) {
    return '$day/$month: $amount $unit';
  }

  @override
  String nutrientGroupFemale(String age) {
    return 'Mức tham chiếu cho nữ $age.';
  }

  @override
  String nutrientGroupMale(String age) {
    return 'Mức tham chiếu cho nam $age.';
  }

  @override
  String nutrientGroupAdult(String age) {
    return 'Mức tham chiếu cho người lớn $age.';
  }

  @override
  String nutrientAgeFrom(int min) {
    return 'từ $min tuổi';
  }

  @override
  String nutrientAgeRange(int min, int max) {
    return '$min–$max tuổi';
  }

  @override
  String get nutrientSourcesLink => 'Nguồn số liệu';

  @override
  String get homeTabToday => 'Hôm nay';

  @override
  String get homeTabSupplements => 'Bổ sung';

  @override
  String get homeTabMe => 'Tôi';

  @override
  String get homeLogAction => 'Ghi';

  @override
  String get homePrevDay => 'Ngày trước';

  @override
  String get homeNextDay => 'Ngày sau';

  @override
  String get homeBackToToday => 'Về hôm nay';

  @override
  String get homeBackfillAction => 'Ghi bù';

  @override
  String homeDayToday(int day, int month) {
    return 'Hôm nay, $day/$month';
  }

  @override
  String homeDayYesterday(int day, int month) {
    return 'Hôm qua, $day/$month';
  }

  @override
  String get homeDayTodayShort => 'Hôm nay';

  @override
  String get homeDayYesterdayShort => 'Hôm qua';

  @override
  String homeDayOtherShort(int day, int month) {
    return '$day/$month';
  }

  @override
  String homeDayOther(int day, int month, String year) {
    return '$day/$month/$year';
  }

  @override
  String get todayNutrientsHeader => 'Vi chất';

  @override
  String todayNutrients7DaysInfoFood(int count, String from, String to, int foodDays) {
    return 'Trung bình $count ngày có ghi, $from–$to. Có món ăn: $foodDays ngày.';
  }

  @override
  String todayNutrients7DaysInfo(int count, String from, String to) {
    return 'Trung bình $count ngày có ghi, $from–$to';
  }

  @override
  String get todayFilterAll => 'Tất cả';

  @override
  String get todayFilterWithSupplement => 'Có bổ sung';

  @override
  String get todayFilterEmpty => 'Không có vi chất nào thuộc mục lọc này.';

  @override
  String get todayDisclaimerSources => 'Nguồn số liệu';

  @override
  String get todayDisclaimer => 'Chỉ để tham khảo, không thay chẩn đoán hay tư vấn của bác sĩ.';

  @override
  String get todayDosesDoneTitle => 'Lần uống hôm nay';

  @override
  String get todayDosesDoneBody => 'Đã hoàn tất các lần uống theo lịch hôm nay.';

  @override
  String todayNextDoseAt(String time) {
    return 'Lần uống $time';
  }

  @override
  String todayProductFallback(int id) {
    return 'Sản phẩm #$id';
  }

  @override
  String todayTakeAll(int count) {
    return 'Đã uống cả $count';
  }

  @override
  String get todayTakeOne => 'Đã uống';

  @override
  String get todayTakeEarly => 'Uống sớm?';

  @override
  String get todayHideDoseTooltip => 'Ẩn tới giờ uống';

  @override
  String todayDoseHidden(String time) {
    return 'Đã ẩn thẻ tới $time';
  }

  @override
  String todayAgeBumped(int age) {
    return 'Tuổi trong hồ sơ đã được cập nhật thành $age.';
  }

  @override
  String get todayAgeBumpedEdit => 'Sửa';

  @override
  String get todayAgeBumpedClose => 'Đóng';

  @override
  String get todayWaterNearReferenceSemantics => 'Đã uống từ 90% mức tham chiếu';

  @override
  String todayWaterReference(String liters) {
    return 'Tham chiếu $liters L/ngày (cả thức ăn)';
  }

  @override
  String get todayAlertsTitle => 'Cảnh báo hôm nay';

  @override
  String get foodPortionDecrease => 'Giảm số lượng';

  @override
  String get foodPortionIncrease => 'Tăng số lượng';

  @override
  String get todayAlertsMarkAllRead => 'Đánh dấu đã đọc';

  @override
  String get todayAlertsMarkAllReadSemantics => 'Đánh dấu đã đọc mọi cảnh báo và lưu ý hôm nay';

  @override
  String todayAlertsUlSection(int count) {
    return 'Vượt giới hạn an toàn ($count)';
  }

  @override
  String get todayAlertsUlEmpty => 'Không có chất nào vượt giới hạn an toàn.';

  @override
  String todayAlertsNoticeSection(int count) {
    return 'Lưu ý lịch hôm nay ($count)';
  }

  @override
  String todayAlertsBellSemantics(int ul, int notices, int unread) {
    String _temp0 = intl.Intl.pluralLogic(
      unread,
      locale: localeName,
      other: '$unread mục chưa đọc',
      zero: 'đã đọc hết',
    );
    return 'Cảnh báo hôm nay: $ul chất vượt giới hạn, $notices lưu ý lịch, $_temp0';
  }

  @override
  String get todayWaterTitle => 'Nước uống';

  @override
  String todayWaterTotal(String ml) {
    return '$ml ml';
  }

  @override
  String get todayWaterNone => 'Chưa ghi';

  @override
  String get todayEnergyHeader => 'Năng lượng';

  @override
  String todayKcal(int kcal) {
    return '$kcal kcal';
  }

  @override
  String get todayNoValue => '—';

  @override
  String get todayWorkoutBurn => 'Tiêu hao khi tập';

  @override
  String todayWorkoutMissingKcal(int count) {
    return 'Chưa gồm $count buổi tập chưa có số calo.';
  }

  @override
  String todayMissingEnergy(int count) {
    return 'Có $count món chưa rõ hết năng lượng, số thật có thể cao hơn.';
  }

  @override
  String todayMacroNotRated(int count) {
    return 'Chưa đánh giá tỷ lệ: $count món chưa rõ hết đạm, béo, carb.';
  }

  @override
  String get todayMacroHeader => 'Năng lượng đến từ';

  @override
  String get todayNoFood => 'Chưa ghi bữa ăn nào hôm nay.';

  @override
  String todayPercent(int pct) {
    return '$pct%';
  }

  @override
  String get todayMacroWithin => 'Trong khoảng';

  @override
  String get todayMacroBelow => 'Thấp hơn';

  @override
  String get todayMacroAbove => 'Cao hơn';

  @override
  String todayMacroRangeShort(int min, int max) {
    return '$min–$max%';
  }

  @override
  String todayMacroRangeLong(int min, int max) {
    return 'Khuyến nghị $min–$max%';
  }

  @override
  String get todayMacroRangeHeader => 'Khuyến nghị';

  @override
  String todayMacroSemantics(String name, String pct, int min, int max, String note) {
    return '$name $pct, khoảng khuyến nghị $min đến $max%, $note';
  }

  @override
  String get todaySugarHeader => 'Đường bổ sung';

  @override
  String todaySugarTotal(String grams) {
    return '$grams g hôm nay';
  }

  @override
  String todaySugarUnknown(int count) {
    return 'Có $count món chưa rõ hết đường bổ sung, số thật có thể cao hơn.';
  }

  @override
  String get todayLegendFood => 'Thực phẩm';

  @override
  String get todayLegendSupplement => 'Bổ sung';

  @override
  String todayNutrientEstimate(String name) {
    return '$name · ước tính';
  }

  @override
  String todayNutrientValueTarget(String amount, String target, String unit, int pct) {
    return '$amount/$target $unit · $pct%';
  }

  @override
  String todayNutrientValue(String amount, String unit) {
    return '$amount $unit';
  }

  @override
  String get todayNutrientOverTag => 'Vượt';

  @override
  String get todayNutrientNoFoodData => 'Chưa có số liệu từ món ăn';

  @override
  String todayNutrientSemantics(String name, String value) {
    return '$name, $value';
  }

  @override
  String get todayUlScopeSupplement => 'chỉ tính từ thuốc, thực phẩm bổ sung';

  @override
  String get todayAlertsUlEmptyPartial => 'Chưa thấy chất nào vượt giới hạn an toàn.';

  @override
  String todayAlertsFolicAcidUnseparated(int count) {
    return 'Chưa tính được axit folic thêm vào $count món.';
  }

  @override
  String get todayUlScopeSynthetic => 'chỉ tính bổ sung và thực phẩm tăng cường';

  @override
  String get todayUlFooter => 'Xem lại liều bổ sung; hỏi bác sĩ hoặc dược sĩ nếu đang dùng theo đơn.';

  @override
  String get dataStatusWaitingForUnlock => 'Mở khóa máy để xem dữ liệu.';

  @override
  String get dataStatusKeyStuck => 'Chưa đọc được khóa dữ liệu trên máy này.';

  @override
  String get dataStatusCannotOpen => 'Không mở được dữ liệu đã lưu trên máy.';

  @override
  String get dataStatusInstallBroken =>
      'Không mở được dữ liệu đã lưu trên máy. Hãy cài lại WholeWell từ cửa hàng ứng dụng.';

  @override
  String get dataStatusNeedsUpdate =>
      'Cần cập nhật WholeWell. Dữ liệu của bạn vẫn còn nguyên trên máy. Hãy cập nhật app từ cửa hàng ứng dụng.';

  @override
  String get dataStatusLowStorage => 'Máy không còn đủ dung lượng. Hãy giải phóng bộ nhớ rồi mở lại.';

  @override
  String get dataStatusUnsupported => 'Bản này chưa chạy được trên thiết bị của bạn.';

  @override
  String get dataStatusStartOver => 'Bắt đầu lại';

  @override
  String get dataStatusStartOverTitle => 'Bắt đầu lại?';

  @override
  String get dataStatusStartOverBody => 'Dữ liệu cũ trên máy sẽ bị xóa. Gõ XÓA để xác nhận.';

  @override
  String get undoAction => 'Hoàn tác';

  @override
  String get gotItAction => 'Đã hiểu';

  @override
  String get mealBreakfastShort => 'Sáng';

  @override
  String get mealLunchShort => 'Trưa';

  @override
  String get mealDinnerShort => 'Tối';

  @override
  String get mealSnackShort => 'Phụ';

  @override
  String get mealInSentenceBreakfast => 'sáng';

  @override
  String get mealInSentenceLunch => 'trưa';

  @override
  String get mealInSentenceDinner => 'tối';

  @override
  String get mealInSentenceSnack => 'phụ';

  @override
  String get estimateChip => 'ước tính';

  @override
  String get tipCardTitle => 'Bạn có biết';

  @override
  String get tipCardViewSource => 'Xem nguồn ›';

  @override
  String stepProgress(int current, int total) {
    return 'Bước $current trên $total';
  }

  @override
  String waterLoggedSnack(String ml) {
    return 'Đã ghi $ml ml nước';
  }

  @override
  String shortDayToday(int day, int month) {
    return 'hôm nay, $day/$month';
  }

  @override
  String shortDayYesterday(int day, int month) {
    return 'hôm qua, $day/$month';
  }

  @override
  String shortDayOther(int day, int month) {
    return '$day/$month';
  }

  @override
  String shortDayOtherYear(int day, int month, String year) {
    return '$day/$month/$year';
  }

  @override
  String logSheetBackfillTitle(String day) {
    return 'Ghi bù cho $day';
  }

  @override
  String logSheetTitle(String day) {
    return 'Ghi cho $day';
  }

  @override
  String energyGaugeLabel(int consumed, int target) {
    return 'Năng lượng $consumed trên $target kilocalo';
  }

  @override
  String energyGaugeLabelNoTarget(int consumed) {
    return 'Năng lượng $consumed kilocalo';
  }

  @override
  String feedbackSugarOverMeal(String meal, String grams, String limit) {
    return 'Bữa $meal có $grams g đường bổ sung, quá giới hạn $limit g mỗi bữa.';
  }

  @override
  String get feedbackStockOut => 'Kho đã hết';

  @override
  String get feedbackUndoLog => 'Hoàn tác lần ghi';

  @override
  String get feedbackUlSheetTitle => 'Vừa vượt giới hạn an toàn';

  @override
  String feedbackUlAverageOnly(int days) {
    return 'Tính theo trung bình $days ngày qua';
  }

  @override
  String feedbackUlAverageAlso(int days, String amount) {
    return 'Trung bình $days ngày qua cũng vượt: $amount';
  }

  @override
  String get bodySexTitle => 'Giới tính sinh học';

  @override
  String get sexMale => 'Nam';

  @override
  String get sexFemale => 'Nữ';

  @override
  String get bodyHeight => 'Chiều cao';

  @override
  String get bodyWeight => 'Cân nặng';

  @override
  String get bodyActivityLevel => 'Mức vận động';

  @override
  String bodyActivityBelow(int minutes) {
    return 'Dưới $minutes phút vận động vừa mỗi ngày';
  }

  @override
  String bodyActivityRange(int from, int to) {
    return '$from–$to phút vận động vừa mỗi ngày';
  }

  @override
  String bodyActivityFrom(int minutes) {
    return 'Từ $minutes phút vận động vừa mỗi ngày';
  }

  @override
  String get bodyActivityNote => 'Phút vận động mạnh tính gấp đôi. Đây là cách ước lượng của WholeWell.';

  @override
  String get bodyHeightInvalid => 'Nhập chiều cao hợp lệ (1–300 cm).';

  @override
  String get bodyHeightCheck => 'Kiểm tra lại chiều cao.';

  @override
  String get bodyWeightInvalid => 'Nhập cân nặng hợp lệ (1–300 kg).';

  @override
  String get bodyWeightCheck => 'Kiểm tra lại cân nặng.';

  @override
  String bodySuggestedLevel(int count, int minutes, String level) {
    return 'Gợi ý từ 7 ngày qua ($count buổi, trung bình $minutes phút vận động vừa mỗi ngày): $level.';
  }

  @override
  String get activityInactive => 'Ít vận động';

  @override
  String get activityLowActive => 'Vận động nhẹ';

  @override
  String get activityActive => 'Vận động vừa';

  @override
  String get activityVeryActive => 'Vận động nhiều';

  @override
  String get macroProtein => 'Đạm';

  @override
  String get macroFat => 'Béo';

  @override
  String get macroAlcohol => 'Cồn';

  @override
  String get macroCarbohydrate => 'Carb';

  @override
  String get cautionBanner =>
      'Các mức trong app dành cho người khỏe mạnh. Với tình trạng của bạn, mức phù hợp có thể khác; hãy hỏi bác sĩ.';

  @override
  String get energyConsumedUnit => 'kcal đã nạp';

  @override
  String get calorieGoalLabel => 'Mục tiêu calo';

  @override
  String get calorieGoalLabelCaution => 'Mức calo tham chiếu';

  @override
  String get calorieGoalExplainer => 'Mục tiêu là mức giữ cân, đã tính mức vận động trong hồ sơ.';

  @override
  String get calorieGoalExplainerCaution => 'Mức calo tham chiếu là mức giữ cân, đã tính mức vận động trong hồ sơ.';

  @override
  String get underTargetFilter => 'Dưới mức khuyến nghị';

  @override
  String get underTargetFilterCaution => 'Dưới mức tham chiếu';

  @override
  String get under19NoCalorieGoal => 'Chưa có mục tiêu calo cho người 18 tuổi.';

  @override
  String get under19NoCalorieGoalCaution => 'Chưa có mức calo tham chiếu cho người 18 tuổi.';

  @override
  String get reasonMissingGestationWeek => 'Nhập tuần thai để tính mục tiêu calo.';

  @override
  String get reasonMissingGestationWeekCaution => 'Nhập tuần thai để tính mức calo tham chiếu.';

  @override
  String get reasonMissingPrePregnancyBmi =>
      'Chọn cân nặng trước khi mang thai (thiếu cân, bình thường…) để tính mục tiêu calo.';

  @override
  String get reasonMissingPrePregnancyBmiCaution =>
      'Chọn cân nặng trước khi mang thai (thiếu cân, bình thường…) để tính mức calo tham chiếu.';

  @override
  String get reasonAgeUnsupported => 'App dành cho người từ 18 tuổi.';

  @override
  String get reasonUnknownActivity => 'Hoạt động không có trong danh sách.';

  @override
  String get reasonMissingFoodBetaCaroteneFactor => 'Chưa có hệ số beta-caroten trong thức ăn.';

  @override
  String get reasonMissingEsterRatio => 'Chưa có tỷ lệ tocopherol của este vitamin E.';

  @override
  String get reasonMissingCompoundRatio => 'Chưa có tỷ lệ nguyên tố của hợp chất.';

  @override
  String get reasonMissingNutrientInPack => 'Chất này chưa có trong gói dữ liệu tham chiếu.';

  @override
  String get reasonIncompleteMacroData => 'Có món chưa rõ hết đạm, béo, carb.';

  @override
  String get reasonNoMacroEnergy => 'Món đã ghi không có đạm, béo, carb.';

  @override
  String get reasonCustomActivityNoKcal => 'Hoạt động tự thêm chưa có số calo.';

  @override
  String get countUnitTablet => 'viên';

  @override
  String get countUnitCapsule => 'viên nang';

  @override
  String get countUnitSoftgel => 'viên nang mềm';

  @override
  String get countUnitSachet => 'gói';

  @override
  String get countUnitDrop => 'giọt';

  @override
  String get logSheetFood => 'Món ăn';

  @override
  String get logSheetSupplement => 'Bổ sung';

  @override
  String get logSheetWater => 'Nước';

  @override
  String get logSheetWorkout => 'Buổi tập';

  @override
  String get scanLiveCameraDenied => 'Chưa có quyền máy ảnh.';

  @override
  String get scanLiveCameraUnavailable =>
      'Không mở được máy ảnh để quét mã vạch. Bạn vẫn có thể chọn ảnh từ thư viện hoặc nhập tay.';

  @override
  String energyOverTarget(int kcal) {
    return 'Hơn mục tiêu $kcal kcal';
  }

  @override
  String energyGaugeLabelOver(int consumed, int target, int over) {
    return 'Năng lượng $consumed trên $target kilocalo, hơn mục tiêu $over kilocalo';
  }

  @override
  String get todayMacroAllWithin => 'Trong khoảng khuyến nghị';

  @override
  String get todayMacroAllWithinAlcohol => 'Đạm, béo, carb trong khoảng khuyến nghị';

  @override
  String todayMacroAllWithinSemantics(int protein, int fat, int carb) {
    return 'Đạm $protein%, béo $fat%, carb $carb%, cả ba trong khoảng khuyến nghị';
  }

  @override
  String todayMacroLegendItem(String name, int pct) {
    return '$name $pct%';
  }

  @override
  String todayMacroBarSemantics(int protein, int fat, int carb, int alcohol) {
    String _temp0 = intl.Intl.pluralLogic(alcohol, locale: localeName, other: ', cồn $alcohol%', zero: '');
    return 'Năng lượng đến từ: đạm $protein%, béo $fat%, carb $carb%$_temp0';
  }

  @override
  String todaySugarMealsOver(String max, String meals) {
    return 'Vượt $max g mỗi bữa: $meals';
  }

  @override
  String todaySugarMealItem(String meal, String grams) {
    return 'bữa $meal $grams g';
  }

  @override
  String get addedSugarName => 'Đường bổ sung';

  @override
  String todayUlAmount(String amount, String unit) {
    return '$amount $unit';
  }

  @override
  String todayUlScopeAppend(String scope) {
    return ' · $scope';
  }

  @override
  String get todayUlSeeDetail => 'Xem chi tiết';

  @override
  String ulLimitPart(String ul, String unit) {
    return 'Giới hạn $ul $unit/ngày · ';
  }

  @override
  String ulExcessPart(String excess, String unit, int pct) {
    return 'vượt $excess $unit ($pct%)';
  }

  @override
  String ulRowSemantics(String name, String amount, String limit, String excess, int pct) {
    return '$name, $amount, giới hạn $limit mỗi ngày, vượt $excess, $pct%';
  }

  @override
  String get ulOpenScheduleWarning => 'Xem cảnh báo lịch';

  @override
  String get todayNoFoodDay => 'Chưa ghi bữa ăn nào.';

  @override
  String todaySugarTotalDay(String grams) {
    return '$grams g';
  }

  @override
  String get todayFilterOverLimit => 'Vượt giới hạn an toàn';

  @override
  String todayUlSplit(String supplement, String other, String unit) {
    return 'Từ bổ sung $supplement $unit · từ món ăn $other $unit';
  }

  @override
  String todayUlSplitFortified(String supplement, String other, String unit) {
    return 'Từ bổ sung $supplement $unit · từ thực phẩm tăng cường $other $unit';
  }

  @override
  String get todayUlAllFood => 'Tất cả từ món ăn';

  @override
  String get todayUlAllFortified => 'Tất cả từ thực phẩm tăng cường';

  @override
  String get todayUlAllSupplement => 'Tất cả từ bổ sung';

  @override
  String get todayUlFoodAdvice =>
      'Lượng này đến từ món ăn trong ngày. Giới hạn an toàn là mức nạp trung bình mỗi ngày, không phải mức cho một bữa.';

  @override
  String get dosePreviewTitle => 'Sau lần này sẽ vượt giới hạn an toàn:';

  @override
  String scheduleNoticeOccurrence(String products, String time) {
    return '$products lúc $time';
  }

  @override
  String get scheduleNoticeDeletedProduct => 'Sản phẩm đã xóa';

  @override
  String scheduleNoteShowMore(int count) {
    return 'Xem thêm $count lưu ý';
  }

  @override
  String get scheduleNoteShowLess => 'Thu gọn';

  @override
  String todayNextDoseSemantics(String time, String products) {
    return 'Lần uống $time, $products. Xem tất cả lần uống hôm nay';
  }

  @override
  String get diaryTimelineEmpty => 'Chưa ghi gì trong ngày này.';

  @override
  String get diarySortTimeOff => 'Đang xếp theo bữa. Chạm để xếp theo giờ';

  @override
  String get diarySortTimeOn => 'Đang xếp theo giờ. Chạm để xếp theo bữa';

  @override
  String get scanRescan => 'Quét mã khác';

  @override
  String get meVitaminDUnit => 'Đơn vị vitamin D';

  @override
  String get meVitaminDUnitUg => 'µg';

  @override
  String get meVitaminDUnitIu => 'IU';

  @override
  String get displayFabSide => 'Nút ghi';

  @override
  String get displayFabLeft => 'Bên trái';

  @override
  String get displayFabRight => 'Bên phải';

  @override
  String scanNotInLibraryCode(String barcode) {
    return 'Mã $barcode chưa có trong thư viện nhãn.';
  }

  @override
  String get scanNotInLibraryHint => 'Hãy chụp bảng thành phần hoặc nhập tay.';

  @override
  String get scanOtherWays => 'Cách khác';

  @override
  String get reviewAmbiguousNumber =>
      'Dấu chấm hoặc phẩy trong số này có thể là hàng nghìn hoặc phần thập phân. Bấm Sửa để so với nhãn.';

  @override
  String get reviewLostDecimal => 'Số này có thể thiếu dấu thập phân (vd. 05 là 0,5). Bấm Sửa để so với nhãn.';

  @override
  String get reviewRowUnclear =>
      'Hàng này trên nhãn có nhiều chất, app chưa chắc số nào của chất nào. Bấm Sửa và nhập theo nhãn.';

  @override
  String reviewPercentMismatch(String percent, String amount, String unit) {
    return 'Số này chưa khớp với % in trên nhãn ($percent%): theo đó khoảng $amount $unit. Bấm Sửa để so với nhãn.';
  }

  @override
  String reviewReadByPercent(String percent, String amount, String unit) {
    return 'Số này đọc theo % in trên nhãn ($percent%): $amount $unit. Bấm Sửa nếu khác nhãn.';
  }

  @override
  String editLineReadByPercent(String percent, String amount, String unit) {
    return 'Số này đọc theo % in trên nhãn ($percent%): $amount $unit. So với nhãn rồi bấm Xác nhận.';
  }

  @override
  String editLinePercentMismatch(String percent, String amount, String unit) {
    return 'Số này chưa khớp với % in trên nhãn ($percent%): theo đó khoảng $amount $unit. So với nhãn rồi bấm Xác nhận.';
  }

  @override
  String get editLineRowUnclear =>
      'Hàng này trên nhãn có nhiều chất, app chưa chắc số nào của chất nào. So với nhãn rồi bấm Xác nhận.';

  @override
  String get editLineAmbiguousNumber =>
      'Dấu chấm hoặc phẩy trong số này có thể là hàng nghìn hoặc phần thập phân. So số với nhãn rồi bấm Xác nhận.';

  @override
  String get editLineLostDecimal =>
      'Số này có thể thiếu dấu thập phân (vd. 05 là 0,5). So số với nhãn rồi bấm Xác nhận.';

  @override
  String get reviewDuplicateNutrient =>
      'Nhãn có hai dòng cùng chất này. So với nhãn: xóa dòng thừa, hoặc bấm Sửa để xác nhận từng dòng.';

  @override
  String get editLineDuplicateNutrient =>
      'Danh sách có dòng khác cùng chất này. Chỉ xác nhận khi nhãn thật sự ghi cả hai lượng cho một khẩu phần.';

  @override
  String reviewCompoundName(String nutrient) {
    return 'Nhãn ghi tên hợp chất, số này có thể nhiều hơn lượng $nutrient thật. Bấm Sửa để so với nhãn.';
  }

  @override
  String editLineCompoundName(String nutrient) {
    return 'Số này có thể là của cả hợp chất, nhiều hơn lượng $nutrient thật. Nhãn có ghi riêng lượng $nutrient thì nhập số đó. Nếu không, bấm Xác nhận: app tính cả số này là $nutrient.';
  }

  @override
  String get reviewGroupsDiffer =>
      'Nhãn ghi lượng khác nhau cho từng nhóm đối tượng. Bấm Sửa để nhập lượng cho người lớn.';

  @override
  String get editLineGroupsDiffer =>
      'Nhãn ghi lượng khác nhau cho từng nhóm đối tượng. Nhập lượng cho người lớn theo nhãn rồi bấm Xác nhận.';

  @override
  String get doseVitEUnknown => 'Nhãn không ghi';

  @override
  String feedbackStillOverAmount(String name, String amount, String unit) {
    return '$name vẫn vượt giới hạn: $amount $unit';
  }

  @override
  String feedbackStillOverMany(String names) {
    return 'Vẫn vượt giới hạn $names';
  }

  @override
  String feedbackStillOver(String name) {
    return 'Đã vượt giới hạn $name';
  }

  @override
  String get pendingDeleteWrongAccount => 'Đây không phải tài khoản đã yêu cầu xóa. Chưa xóa gì trên tài khoản này.';

  @override
  String get pendingDeleteSignInAgain => 'Đăng nhập lại';

  @override
  String get pendingDeleteConfirmTitle => 'Xóa bản sao lưu trên Google Drive?';

  @override
  String pendingDeleteConfirmBody(String email) {
    return 'Tài khoản: $email. Chỉ xóa các bản sao lưu của WholeWell trong tài khoản này.';
  }

  @override
  String get saveFailedDialogTitle => 'Chưa lưu được';

  @override
  String get datePickerTitle => 'Chọn ngày';

  @override
  String get datePickerInputMode => 'Gõ ngày';

  @override
  String get datePickerCalendarMode => 'Xem lịch';

  @override
  String get onbDeclineStay => 'Xem lại';

  @override
  String get restoreDataAction => 'Khôi phục dữ liệu';

  @override
  String get undoFailedSnack => 'Chưa hoàn tác được.';

  @override
  String feedbackLoggedLinked(String name, String time) {
    return 'Đã ghi $name, tính cho lần $time';
  }

  @override
  String feedbackLoggedNearExtra(String name) {
    return 'Đã ghi $name, uống thêm';
  }

  @override
  String get doseAmountLabel => 'Lượng uống';

  @override
  String get doseAmountInvalid => 'Nhập lượng lớn hơn 0.';

  @override
  String get scheduleAmountLabel => 'Lượng mỗi lần';

  @override
  String get scheduleAmountError => 'Lượng phải lớn hơn 0.';

  @override
  String get doseLinkTitle => 'Tính lần này là';

  @override
  String get doseLinkAnytime => 'trong ngày';

  @override
  String doseLineCounted(String amount) {
    return 'Tính vào ngày: $amount';
  }

  @override
  String doseLinkYesterday(String time) {
    return 'Lần $time hôm qua theo lịch';
  }

  @override
  String doseLinkScheduledSub(String amount, String unit) {
    return 'Lịch $amount $unit';
  }

  @override
  String doseLinkExtraWaiting(String time) {
    return 'Lịch $time vẫn chờ và vẫn nhắc';
  }

  @override
  String doseLinkExtraUnmarked(String time) {
    return 'Lịch $time vẫn chưa đánh dấu';
  }

  @override
  String doseLoggingDay(String day) {
    return 'Ghi cho $day';
  }

  @override
  String weekdayName(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      'd1': 'thứ hai',
      'd2': 'thứ ba',
      'd3': 'thứ tư',
      'd4': 'thứ năm',
      'd5': 'thứ sáu',
      'd6': 'thứ bảy',
      'other': 'chủ nhật',
    });
    return '$_temp0';
  }

  @override
  String dayYesterdayWithWeekday(String weekday, String date) {
    return 'Hôm qua, $weekday $date';
  }

  @override
  String dayWithWeekday(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String unmarkedCount(int count) {
    return '$count lần chưa đánh dấu';
  }

  @override
  String get unmarkedWindow => 'Trong 7 ngày trước hôm nay';

  @override
  String get unmarkedTitle => 'Chưa đánh dấu';

  @override
  String get unmarkedIntro => 'Lần theo lịch trong 7 ngày trước hôm nay. Chưa đánh dấu thì không trừ kho.';

  @override
  String get unmarkedEmpty => 'Không còn lần nào chưa đánh dấu.';

  @override
  String unmarkedTakeDaySemantics(int count, String day) {
    return 'Đánh dấu đã uống cả $count lần của $day';
  }

  @override
  String unmarkedSkipped(String time) {
    return 'Đã bỏ qua lần $time';
  }

  @override
  String forecastUntil(String date) {
    return 'đến $date';
  }

  @override
  String forecastUntilDetail(String date) {
    return 'Đủ uống đến hết $date';
  }

  @override
  String get forecastToday => 'đến hết hôm nay';

  @override
  String get forecastTodayDetail => 'Đủ uống đến hết hôm nay';

  @override
  String get forecastShortToday => 'không đủ cho hôm nay';

  @override
  String get forecastShortTodayDetail => 'Không đủ cho lịch hôm nay';

  @override
  String get forecastWholeSchedule => 'đủ tới khi hết lịch';

  @override
  String get forecastWholeScheduleDetail => 'Đủ uống tới khi lịch kết thúc';

  @override
  String get forecastBeyond => 'đủ hơn 2 năm';

  @override
  String get forecastBeyondDetail => 'Đủ uống hơn 2 năm theo lịch';

  @override
  String forecastExpiring(String amount, String unit) {
    return '$amount $unit sẽ quá hạn trước khi dùng tới';
  }

  @override
  String doseLinkDayBefore(String time) {
    return 'Lần $time hôm trước theo lịch';
  }

  @override
  String unmarkedRow(String name, String amount, String unit) {
    return '$name · $amount $unit';
  }

  @override
  String get timetableTitle => 'Thời gian biểu uống';

  @override
  String get timetableEmpty => 'Chưa có lịch uống.';

  @override
  String get timetableSetUp => 'Lập thời gian biểu';

  @override
  String timetableAllPaused(String date) {
    return 'Lịch uống đang tạm dừng. Uống lại từ $date.';
  }

  @override
  String get timetableOpen => 'Mở thời gian biểu';

  @override
  String get timetableDaily => 'Mỗi ngày';

  @override
  String get timetablePausedSection => 'Đang tạm dừng';

  @override
  String timetableRow(String name, String amount, String unit) {
    return '$name · $amount $unit';
  }

  @override
  String timetablePausedRow(String time, String amount, String unit) {
    return '$time · $amount $unit';
  }

  @override
  String timetableResumeFrom(String date) {
    return 'Uống lại từ $date';
  }

  @override
  String get timetablePauseEntry => 'Tạm dừng…';

  @override
  String get timetableNoProducts => 'Chưa có sản phẩm nào trong kho.';

  @override
  String get timetableLoadFailed => 'Không tải được lịch.';

  @override
  String get slotAddTitle => 'Thêm giờ uống';

  @override
  String slotEditTitle(String time) {
    return 'Sửa giờ $time';
  }

  @override
  String slotEditTitleWeekly(String time, String days) {
    return 'Sửa giờ $time · $days';
  }

  @override
  String get slotProducts => 'Uống vào giờ này';

  @override
  String get slotRemove => 'Bỏ cả giờ này';

  @override
  String slotRemoveTitle(String time) {
    return 'Bỏ cả giờ $time?';
  }

  @override
  String slotRemoveBody(int count) {
    return '$count lịch uống kết thúc. Lần uống đã ghi vẫn giữ.';
  }

  @override
  String get slotRemoveAction => 'Bỏ cả giờ';

  @override
  String slotMerge(String time) {
    return 'Giờ $time đã có lịch; lưu thì gộp chung.';
  }

  @override
  String slotMergeWeekly(String time, String days) {
    return 'Giờ $time ($days) đã có lịch; lưu thì gộp chung.';
  }

  @override
  String slotDuplicate(String amount, String unit, String time) {
    return 'Đã có lịch $amount $unit lúc $time; lưu thì uống hai lần.';
  }

  @override
  String slotPausedProduct(String date) {
    return 'Đang tạm dừng, uống lại từ $date. Lịch thêm ở đây uống từ hôm nay.';
  }

  @override
  String slotSavedRemindersOff(String time) {
    return 'Đã lưu giờ $time. Nhắc giờ đang tắt nên sẽ không có thông báo.';
  }

  @override
  String slotSaved(String time) {
    return 'Đã lưu giờ $time';
  }

  @override
  String slotSavedLater(int count) {
    return 'Đã lưu. $count thay đổi áp dụng từ ngày mai vì hôm nay đã đánh dấu.';
  }

  @override
  String slotRemoved(String time) {
    return 'Đã bỏ giờ $time';
  }

  @override
  String get pauseTitle => 'Tạm dừng lịch uống';

  @override
  String get pauseBody => 'Trong thời gian này không có lần uống, không nhắc, không tính vào ngày đủ uống.';

  @override
  String get pauseAll => 'Cả lịch uống';

  @override
  String get pauseResumeDate => 'Uống lại từ';

  @override
  String get pauseTodayNote => 'Lần hôm nay đã đánh dấu giữ nguyên.';

  @override
  String get pauseAction => 'Tạm dừng';

  @override
  String pauseDone(String date) {
    return 'Đã tạm dừng, uống lại từ $date';
  }

  @override
  String pausedUntil(String date) {
    return 'Tạm dừng, uống lại từ $date';
  }

  @override
  String get resumeToday => 'Uống lại từ hôm nay';

  @override
  String get resumeDone => 'Đã cho uống lại từ hôm nay';

  @override
  String get resumeDoneTomorrow => 'Đã cho uống lại từ ngày mai vì lần hôm nay đã đánh dấu';

  @override
  String get resumeAnyway => 'Vẫn uống lại';

  @override
  String get resumeChangeDate => 'Đổi ngày uống lại';

  @override
  String get resumeSetDate => 'Đặt ngày uống lại';

  @override
  String get pauseResumeUnknown => 'Chưa biết ngày uống lại';

  @override
  String get pauseResumeUnknownValue => 'Chưa rõ';

  @override
  String get pauseDoneUnknown => 'Đã tạm dừng, chưa rõ ngày uống lại';

  @override
  String get pausedUnknown => 'Tạm dừng, chưa rõ ngày uống lại';

  @override
  String get timetableResumeUnknown => 'Chưa rõ ngày uống lại';

  @override
  String get slotPausedUnknown => 'Đang tạm dừng, chưa rõ ngày uống lại. Lịch thêm ở đây uống từ hôm nay.';

  @override
  String get timetableAllPausedUnknown => 'Lịch uống đang tạm dừng, chưa rõ ngày uống lại.';

  @override
  String pausedDeleteTitle(String name) {
    return 'Xóa lịch của $name?';
  }

  @override
  String get pausedDeleteBody => 'Kho và lần uống đã ghi giữ nguyên.';

  @override
  String get productPause => 'Tạm dừng sản phẩm này';

  @override
  String get reminderSetAction => 'Đặt nhắc';

  @override
  String reminderNote(String time) {
    return 'Chưa tới giờ này. Lưu thì app nhắc bạn lúc $time hôm nay; chưa ghi vào nhật ký, kho hay lượng chất đã nạp.';
  }

  @override
  String reminderSetSnack(String time) {
    return 'Đã đặt nhắc lúc $time';
  }

  @override
  String reminderSetSnackOff(String time) {
    return 'Đã đặt lúc $time. Nhắc giờ đang tắt nên sẽ không có thông báo.';
  }

  @override
  String get scheduleOnlyToday => 'Chỉ hôm nay';

  @override
  String productScheduleOnlyToday(String amount, String unit, String time) {
    return 'Chỉ hôm nay: $amount $unit lúc $time';
  }

  @override
  String get remindersLowStock => 'Báo khi sản phẩm sắp hết';

  @override
  String get remindersLowStockHint => 'Một thông báo lúc 9 giờ sáng, nêu tên sản phẩm và số còn lại.';

  @override
  String get scheduleRepeat => 'Lặp lại';

  @override
  String get scheduleRepeatDaily => 'Mỗi ngày';

  @override
  String get scheduleRepeatWeekly => 'Theo thứ';

  @override
  String get weekdayShort1 => 'T2';

  @override
  String get weekdayShort2 => 'T3';

  @override
  String get weekdayShort3 => 'T4';

  @override
  String get weekdayShort4 => 'T5';

  @override
  String get weekdayShort5 => 'T6';

  @override
  String get weekdayShort6 => 'T7';

  @override
  String get weekdayShort7 => 'CN';

  @override
  String weekdaysNumbers(String days) {
    return 'Thứ $days';
  }

  @override
  String weekdaysNumbersSunday(String days) {
    return 'Thứ $days, Chủ nhật';
  }

  @override
  String get weekdaysSundayOnly => 'Chủ nhật';

  @override
  String scheduleNoRunInRange(String weekday) {
    return 'Không có $weekday trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.';
  }

  @override
  String get scheduleNoRunInRangeMany =>
      'Không có thứ nào đã chọn trong khoảng này. Chọn thêm thứ hoặc đổi ngày kết thúc.';

  @override
  String get scheduleWeekdaysNone => 'Chọn ít nhất một thứ.';

  @override
  String get scheduleStart => 'Bắt đầu';

  @override
  String get scheduleEnd => 'Kết thúc';

  @override
  String get scheduleEndNone => 'Không có';

  @override
  String get scheduleStartToday => 'Hôm nay';

  @override
  String scheduleStartsFrom(String date) {
    return 'Bắt đầu từ $date';
  }

  @override
  String scheduleUntil(String date) {
    return 'Đến hết $date';
  }

  @override
  String get scheduleEndBeforeStart => 'Ngày kết thúc phải sau ngày bắt đầu.';

  @override
  String get scheduleAnytime => 'Không có giờ cố định';

  @override
  String get scheduleRemind => 'Nhắc nếu chưa uống';

  @override
  String get scheduleRemindTime => 'Giờ nhắc';

  @override
  String scheduleUlOnDays(String days) {
    return 'Vào: $days';
  }

  @override
  String get timetableWeekly => 'Theo thứ';

  @override
  String get timetableAnytime => 'Không giờ cố định';

  @override
  String get timetableAnytimeCard => 'Trong ngày';

  @override
  String timetableRemindAt(String time) {
    return 'Nhắc lúc $time nếu chưa uống';
  }

  @override
  String timetableWeeklyCard(String time, String days) {
    return '$time · $days';
  }

  @override
  String timetableAnytimeDays(String days) {
    return 'Trong ngày · $days';
  }

  @override
  String get todayDosesNoneToday => 'Hôm nay không có lần uống theo lịch.';

  @override
  String get todayAnytimeTitle => 'Lần uống trong ngày';

  @override
  String todayAnytimeBody(int count) {
    return '$count sản phẩm chưa uống';
  }

  @override
  String productScheduleKindLine(String days, String amount, String unit, String time) {
    return '$days: $amount $unit lúc $time';
  }

  @override
  String productScheduleAnytimeLine(String days, String amount, String unit) {
    return '$days: $amount $unit, không giờ cố định';
  }

  @override
  String get textSizeTitle => 'Cỡ chữ';

  @override
  String textSizePercent(int percent) {
    return '$percent%';
  }

  @override
  String textSizePercentSpoken(int percent) {
    return '$percent phần trăm';
  }

  @override
  String get textSizeLetter => 'A';

  @override
  String get textSizeSampleName => 'Magie';

  @override
  String get textSizeSampleAmount => '220/420 mg';

  @override
  String get textSizeSampleNote => 'Từ bổ sung và món ăn hôm nay';

  @override
  String get textSizeNote => 'Chỉ đổi trong app. Thông báo và widget vẫn theo máy.';

  @override
  String get displayThemeHeader => 'Giao diện';

  @override
  String get displayThemeSystem => 'Theo hệ thống';

  @override
  String get displayThemeLight => 'Sáng';

  @override
  String get displayThemeDark => 'Tối';

  @override
  String get scheduleUlTodayTitle => 'Lịch hôm nay vượt giới hạn an toàn';

  @override
  String supplementsTodayCount(int done, int total) {
    return 'Hôm nay (đã uống $done/$total)';
  }

  @override
  String supplementsPreviewTaken(String line) {
    return 'Đã uống: $line';
  }

  @override
  String supplementsPreviewNext(String line) {
    return 'Chưa uống: $line';
  }

  @override
  String get setAdd => 'Thêm thời gian biểu';

  @override
  String get setNewTitle => 'Thời gian biểu mới';

  @override
  String get setNameLabel => 'Tên';

  @override
  String get setCopyLabel => 'Sao chép từ (tùy chọn)';

  @override
  String get setCopyNone => 'Không sao chép';

  @override
  String get setCopyHint => 'Giờ và lượng được chép từ hôm nay; sửa thoải mái sau đó.';

  @override
  String get setCreate => 'Tạo';

  @override
  String get setRenameTitle => 'Đổi tên thời gian biểu';

  @override
  String get setSave => 'Lưu';

  @override
  String get setNameEmpty => 'Nhập tên.';

  @override
  String get setNameTooLong => 'Tên tối đa 40 ký tự.';

  @override
  String get setNameTaken => 'Tên này đã có.';

  @override
  String setSummary(int hours, int products) {
    return '$hours giờ · $products sản phẩm';
  }

  @override
  String setSummaryOff(int hours, int products) {
    return 'Đang tắt · $hours giờ · $products sản phẩm';
  }

  @override
  String get setEmpty => 'Chưa có giờ nào. Thêm giờ uống cho thời gian biểu này.';

  @override
  String get setAddTime => 'Thêm giờ';

  @override
  String setToggleSemantics(String name) {
    return 'Bật thời gian biểu $name';
  }

  @override
  String get setMenuRename => 'Đổi tên';

  @override
  String get setMenuCopy => 'Sao chép';

  @override
  String get setMenuDelete => 'Xóa';

  @override
  String get setMenuTooltip => 'Tùy chọn thời gian biểu';

  @override
  String setDeleteTitle(String name) {
    return 'Xóa thời gian biểu \"$name\"?';
  }

  @override
  String get setDeleteBody => 'Các giờ của nó kết thúc từ hôm nay. Lần uống đã ghi vẫn giữ.';

  @override
  String get setDeleteAction => 'Xóa';

  @override
  String setDeleted(String name) {
    return 'Đã xóa thời gian biểu \"$name\"';
  }

  @override
  String get setUndo => 'Hoàn tác';

  @override
  String setEnabledOn(String name) {
    return 'Đã bật thời gian biểu \"$name\"';
  }

  @override
  String setEnabledOff(String name) {
    return 'Đã tắt thời gian biểu \"$name\"';
  }

  @override
  String setCreated(String name) {
    return 'Đã tạo thời gian biểu \"$name\"';
  }

  @override
  String get setPickLabel => 'Thời gian biểu';

  @override
  String get setNoneYet => 'Chưa có thời gian biểu. Lập giờ uống cho cả ngày.';

  @override
  String setNewReplaces(String name) {
    return 'Thời gian biểu \"$name\" đang chạy sẽ tắt.';
  }

  @override
  String setEnabledOnReplacing(String name, String other) {
    return 'Đã bật \"$name\", tắt \"$other\"';
  }

  @override
  String get setNoneRunning => 'Chưa có thời gian biểu nào đang chạy';

  @override
  String get todayDosesNoRunning => 'Không có lịch uống hôm nay.';

  @override
  String get setPickNew => 'Thời gian biểu mới';

  @override
  String get setPickNoSetsHint => 'Chưa có thời gian biểu nào. Lịch này vào thời gian biểu mới.';

  @override
  String get setPickNoneRunningHint =>
      'Chưa có thời gian biểu nào đang chạy. Chọn một cái có sẵn để chạy lại, hoặc tạo mới.';

  @override
  String todayGroupSemantics(String name, String value, String state) {
    return '$name, $value, $state';
  }

  @override
  String get todayGroupOpen => 'đang mở';

  @override
  String get todayGroupClosed => 'đang đóng';

  @override
  String get todayGroupNothingYet => 'Chưa có lượng nạp';

  @override
  String todayGroupAdequate(int count, int total) {
    return 'Đủ $count/$total';
  }

  @override
  String todayGroupUnder(int count) {
    return '$count dưới mức';
  }

  @override
  String todayGroupOver(int count) {
    return 'Vượt $count';
  }

  @override
  String todayGroupEpaDha(String amount) {
    return 'EPA + DHA $amount mg';
  }

  @override
  String get todayGroupFromFood => 'Từ thực phẩm';

  @override
  String get todayGroupFormUnknown => 'Dạng chưa rõ';

  @override
  String todayNoTargetTitle(int count) {
    return 'Không có mức khuyến nghị ($count)';
  }

  @override
  String todayNoTargetItem(String name, String value) {
    return '$name $value';
  }

  @override
  String todayNoTargetLimit(String amount, String unit) {
    return 'Giới hạn $amount $unit/ngày';
  }

  @override
  String todayOthersTitle(int count) {
    return 'Các chất khác ($count)';
  }

  @override
  String get todayEpaDhaName => 'EPA + DHA';

  @override
  String todayEpaDhaValue(String amount) {
    return '$amount mg · chưa có mức tham chiếu';
  }

  @override
  String get todayFiberName => 'Chất xơ';

  @override
  String todayFiberGrams(String grams) {
    return '$grams g';
  }

  @override
  String todayFiberTargetShort(String target) {
    return '≥ $target g';
  }

  @override
  String todayFiberTargetLong(String target) {
    return 'Mức ước tính từ $target g';
  }

  @override
  String get todayFiberMet => 'Đủ';

  @override
  String todayFiberSemantics(String grams, String target, String note) {
    return 'Chất xơ $grams g, mức ước tính từ $target g, $note. Xem chi tiết';
  }

  @override
  String get todayFiberNote => 'Chất xơ tính theo gam, so với mức ước tính.';

  @override
  String get todayAlertHideTooltip => 'Ẩn, xem lại ở chuông';

  @override
  String get todayAlertHidden => 'Đã ẩn. Xem lại ở chuông cảnh báo.';

  @override
  String get todayAlertsSugarSection => 'Đường bổ sung quá mức mỗi bữa';

  @override
  String todayWarningsTitle(int count) {
    return 'Cảnh báo hôm nay ($count)';
  }

  @override
  String lowStockNotifLine(String name, String amount, String unit) {
    return '$name: còn $amount $unit';
  }

  @override
  String get diaryRecentToday => 'Đã ghi hôm nay';

  @override
  String diaryRecentDay(int day, int month) {
    return 'Đã ghi ngày $day/$month';
  }

  @override
  String diaryRecentSeeAll(int count) {
    return 'Xem tất cả ($count)';
  }

  @override
  String get diaryRecentOpenDay => 'Mở Nhật ký ngày';

  @override
  String diaryDayTitleToday(int day, int month) {
    return 'Nhật ký, hôm nay $day/$month';
  }

  @override
  String diaryDayTitleYesterday(int day, int month) {
    return 'Nhật ký, hôm qua $day/$month';
  }

  @override
  String diaryDayTitleWeekday(String weekday, int day, int month) {
    return 'Nhật ký, $weekday $day/$month';
  }

  @override
  String diaryDayTitleOtherYear(int day, int month, String year) {
    return 'Nhật ký, $day/$month/$year';
  }

  @override
  String waterNextAt(String time) {
    return 'Lần tới $time';
  }

  @override
  String waterTakenCount(int taken, int total) {
    return 'Đã uống $taken/$total';
  }

  @override
  String waterDueAt(String time) {
    return 'Đến giờ $time';
  }

  @override
  String waterDueSemantics(String time, String ml) {
    return 'Đến giờ uống nước $time, $ml mililit';
  }

  @override
  String get waterScheduleTitle => 'Thời gian biểu uống nước';

  @override
  String get waterScheduleEmpty => 'Đặt các giờ uống nước trong ngày. Tới giờ máy nhắc, bạn chạm một lần là ghi.';

  @override
  String get waterScheduleQuickCreate => 'Tạo nhanh';

  @override
  String get waterScheduleAddEach => 'Thêm từng giờ';

  @override
  String waterScheduleSummary(int count, String total) {
    return '$count giờ · $total ml/ngày';
  }

  @override
  String get waterScheduleOnHint => 'Tới giờ máy nhắc';

  @override
  String get waterScheduleNoNotices => 'Không có thông báo';

  @override
  String get waterScheduleOffHint => 'Đang tắt, không nhắc';

  @override
  String get waterScheduleToggleSemantics => 'Bật thời gian biểu uống nước';

  @override
  String get waterScheduleMenuTooltip => 'Tùy chọn thời gian biểu';

  @override
  String get waterScheduleRecreate => 'Tạo lại nhanh';

  @override
  String get waterScheduleDelete => 'Xóa thời gian biểu';

  @override
  String waterScheduleOnFrom(String time) {
    return 'Đã bật. Hôm nay nhắc từ $time';
  }

  @override
  String get waterScheduleOnTomorrow => 'Đã bật. Nhắc từ ngày mai';

  @override
  String get waterScheduleOffSnack => 'Đã tắt thời gian biểu uống nước';

  @override
  String get waterScheduleTabToday => 'Hôm nay';

  @override
  String get waterScheduleTabSlots => 'Các giờ';

  @override
  String waterScheduleNoneToday(int count) {
    return 'Hôm nay không còn giờ nào. Từ mai nhắc đủ $count giờ.';
  }

  @override
  String get waterScheduleAddSlot => 'Thêm giờ';

  @override
  String get waterScheduleMaxSlots => 'Tối đa 24 giờ một ngày.';

  @override
  String waterScheduleNote(String liters) {
    return 'Tham chiếu $liters L/ngày (cả thức ăn). Lượng mỗi giờ do bạn chọn.';
  }

  @override
  String get waterScheduleOwnAmounts => 'Lượng mỗi giờ do bạn chọn.';

  @override
  String get waterScheduleRemindersOff => 'Nhắc giờ đang tắt nên tới giờ không có thông báo. Vẫn đánh dấu được ở đây.';

  @override
  String get waterScheduleLoadFailed => 'Chưa đọc được thời gian biểu';

  @override
  String get waterCreateTitle => 'Tạo thời gian biểu';

  @override
  String get waterCreateAction => 'Tạo';

  @override
  String get waterRecreateTitle => 'Tạo lại thời gian biểu';

  @override
  String get waterRecreateAction => 'Tạo lại';

  @override
  String get waterCreateFrom => 'Từ';

  @override
  String get waterCreateTo => 'Đến';

  @override
  String get waterCreateInterval => 'Cách nhau';

  @override
  String waterIntervalHours(String hours) {
    return '$hours giờ';
  }

  @override
  String get waterCreateAmount => 'Mỗi lần, chọn nhanh (ml)';

  @override
  String get waterCreatePreview => 'Xem trước';

  @override
  String waterCreatePreviewCount(int count) {
    return '$count giờ';
  }

  @override
  String waterCreatePastNote(String time) {
    return 'Hôm nay nhắc từ $time; các giờ đã qua tính từ ngày mai. Tạo xong vẫn sửa được từng giờ.';
  }

  @override
  String get waterCreateAllPastNote => 'Các giờ này hôm nay đã qua, nhắc từ ngày mai.';

  @override
  String get waterCreateToBeforeFrom => 'Giờ “Đến” sớm hơn giờ “Từ”.';

  @override
  String waterCreatedFrom(String time) {
    return 'Đã tạo thời gian biểu uống nước. Hôm nay nhắc từ $time.';
  }

  @override
  String get waterCreatedTomorrow => 'Đã tạo thời gian biểu uống nước. Nhắc từ ngày mai.';

  @override
  String get waterRecreateConfirmTitle => 'Thay các giờ hiện có?';

  @override
  String waterRecreateConfirmBody(int old, int count) {
    return '$old giờ hiện có được thay bằng $count giờ mới. Nước đã ghi vẫn ở Nhật ký.';
  }

  @override
  String waterRecreatedFrom(String time) {
    return 'Đã tạo lại thời gian biểu. Hôm nay nhắc từ $time.';
  }

  @override
  String get waterRecreatedTomorrow => 'Đã tạo lại thời gian biểu. Nhắc từ ngày mai.';

  @override
  String get waterSlotAddAction => 'Thêm';

  @override
  String waterSlotEditTitle(String time) {
    return 'Sửa giờ $time';
  }

  @override
  String get waterSlotTime => 'Giờ uống';

  @override
  String get waterSlotPickTime => 'Chọn giờ';

  @override
  String waterSlotDuplicate(String time) {
    return 'Đã có giờ $time.';
  }

  @override
  String waterSlotPastNote(String time) {
    return '$time hôm nay đã qua, tính từ ngày mai.';
  }

  @override
  String get waterSlotRemove => 'Bỏ giờ này';

  @override
  String waterSlotRemoveTitle(String time) {
    return 'Bỏ giờ $time?';
  }

  @override
  String get waterSlotRemoveBody => 'Từ hôm nay không còn giờ này. Nước đã ghi vẫn ở Nhật ký.';

  @override
  String get waterSlotRemoveAction => 'Bỏ giờ';

  @override
  String get waterDeleteTitle => 'Xóa thời gian biểu uống nước?';

  @override
  String get waterDeleteBody => 'Các giờ và dấu đã uống bị xóa. Nước đã ghi vẫn ở Nhật ký.';

  @override
  String get waterDeletedSnack => 'Đã xóa thời gian biểu uống nước';

  @override
  String remindersWaterOn(int count) {
    return 'Đang bật · $count giờ mỗi ngày';
  }

  @override
  String get remindersWaterOff => 'Đang tắt';

  @override
  String get remindersWaterNone => 'Chưa có';

  @override
  String get nutrientMode30Days => '30 ngày';

  @override
  String nutrientHistoryAverageRange(int count, String from, String to) {
    return 'Trung bình $count ngày có ghi, $from–$to';
  }

  @override
  String nutrientHistoryNoneRange(String from, String to) {
    return 'Chưa có ngày nào có ghi, $from–$to';
  }

  @override
  String nutrientPerDay(String amount, String unit) {
    return '$amount $unit/ngày';
  }

  @override
  String nutrientHistoryOverDays(int count) {
    return 'Vượt giới hạn an toàn $count ngày';
  }

  @override
  String get nutrientHistoryNoOverDays => 'Không ngày nào vượt giới hạn an toàn';

  @override
  String get nutrient30DaysHeader => '30 ngày qua';

  @override
  String nutrient30DaysHeaderDay(String day) {
    return '30 ngày đến $day';
  }

  @override
  String get nutrientHistoryTotalTitle => 'Tổng mọi nguồn';

  @override
  String get nutrientHistoryUlTitle => 'Phần tính vào giới hạn an toàn';

  @override
  String get nutrientHistoryOverListTitle => 'Ngày vượt giới hạn an toàn';

  @override
  String nutrientHistoryOverRow(String amount, String ul, String unit, int percent) {
    return '$amount / $ul $unit · vượt $percent%';
  }

  @override
  String get nutrientHistoryLoadFailed => 'Chưa đọc được nhật ký 30 ngày.';

  @override
  String nutrientHistoryBarSemantics(String day, String amount, String unit, String food, String supplement) {
    return '$day: $amount $unit, thực phẩm $food, bổ sung $supplement';
  }

  @override
  String get nutrientHistoryBarOver => ', vượt giới hạn an toàn';

  @override
  String nutrientHistoryBarEmpty(String day) {
    return '$day: không ghi';
  }

  @override
  String nutrientHistoryUlBarSemantics(String day, String amount, String unit) {
    return '$day: tính vào giới hạn $amount $unit';
  }

  @override
  String nutrientHistorySummary(String average, String unit, String max, String day) {
    return 'Biểu đồ 30 ngày. Trung bình $average $unit. Cao nhất $max $unit ngày $day.';
  }

  @override
  String nutrientHistorySummaryOver(int count) {
    return ' $count ngày vượt giới hạn an toàn.';
  }

  @override
  String get totalsTitle => 'Tổng các chất theo lịch';

  @override
  String totalsTitleOf(String name) {
    return 'Tổng các chất của $name';
  }

  @override
  String totalsRow(int count) {
    return 'Tổng các chất theo lịch ($count)';
  }

  @override
  String get totalsNote => 'Theo lịch trong 7 ngày tới, không phải lượng đã uống. Chưa tính thức ăn.';

  @override
  String get totalsNoteVaries => 'Ngày nào lịch khác nhau thì lấy ngày nhiều nhất.';

  @override
  String get totalsNoLimits => 'Lịch này không so với giới hạn an toàn.';

  @override
  String totalsSection(int count) {
    return 'Các chất ($count)';
  }

  @override
  String totalsAtLeast(String value) {
    return 'Ít nhất $value';
  }

  @override
  String get totalsUnknown => 'Chưa rõ lượng';

  @override
  String get totalsMaxDay => 'Ngày nhiều nhất';

  @override
  String totalsCounted(String value) {
    return '$value tính vào giới hạn';
  }

  @override
  String totalsUnitFolicAcid(String unit) {
    return '$unit axit folic';
  }

  @override
  String totalsUnitRetinol(String unit) {
    return '$unit retinol';
  }

  @override
  String get totalsNoIngredients => 'Các sản phẩm trong lịch chưa có thành phần.';

  @override
  String get totalsLoadFailed => 'Chưa đọc được lịch uống.';

  @override
  String get productOverlapTitle => 'Cũng có trong sản phẩm khác';

  @override
  String get productOverlapNote => 'Chỉ xét sản phẩm đang có lịch uống.';

  @override
  String productOverlapOther(String name, String amount, String unit) {
    return '$name · $amount $unit/khẩu phần';
  }

  @override
  String get foodPreviewTitle => 'Sau món này sẽ vượt giới hạn an toàn:';

  @override
  String get adherenceTitle => 'Xem lại lịch uống';

  @override
  String get adherence30Days => '30 ngày';

  @override
  String adherenceRange(String from, String to) {
    return '$from–$to · tính tới hôm qua';
  }

  @override
  String adherenceTotal(int taken, int due, int percent) {
    return 'Đã uống $taken / $due lần đến hạn ($percent%)';
  }

  @override
  String adherenceSub(int skipped, int unmarked) {
    return 'Bỏ qua $skipped · Chưa đánh dấu $unmarked';
  }

  @override
  String adherenceExtra(int count) {
    return 'Ngoài lịch: $count lần';
  }

  @override
  String adherenceToday(int marked, int due) {
    return 'Hôm nay: $marked / $due lần đã đánh dấu';
  }

  @override
  String get adherenceBySchedule => 'Theo lịch';

  @override
  String adherenceRowCounts(int taken, int skipped, int unmarked) {
    return 'Đã uống $taken · Bỏ qua $skipped · Chưa $unmarked';
  }

  @override
  String adherenceEnded(String day) {
    return 'Đã kết thúc $day';
  }

  @override
  String adherencePaused(String from, String to) {
    return 'Tạm dừng $from–$to';
  }

  @override
  String get adherencePausedNow => 'Đang tạm dừng';

  @override
  String get adherenceLegendTaken => 'Đã uống';

  @override
  String get adherenceLegendSkipped => 'Bỏ qua';

  @override
  String get adherenceLegendUnmarked => 'Chưa đánh dấu';

  @override
  String get adherenceLegendNotDue => 'Không đến hạn';

  @override
  String adherenceCellTaken(String day) {
    return '$day: đã uống';
  }

  @override
  String adherenceCellSkipped(String day) {
    return '$day: bỏ qua';
  }

  @override
  String adherenceCellUnmarked(String day) {
    return '$day: chưa đánh dấu';
  }

  @override
  String adherenceCellUnmarkedTap(String day) {
    return '$day: chưa đánh dấu, chạm để đánh dấu';
  }

  @override
  String adherenceCellNotDue(String day) {
    return '$day: không đến hạn';
  }

  @override
  String adherenceEmpty(int days) {
    return 'Chưa có lịch uống nào trong $days ngày qua.';
  }

  @override
  String get adherenceLoadFailed => 'Chưa đọc được lịch uống.';

  @override
  String get supplementsProductsHeader => 'Sản phẩm';

  @override
  String get stockFilterAll => 'Tất cả';

  @override
  String stockFilterShared(int count) {
    return 'Dùng chung ($count)';
  }

  @override
  String stockGroupLow(int count) {
    return 'Sắp hết ($count)';
  }

  @override
  String stockGroupExpiring(int count) {
    return 'Sắp hết hạn ($count)';
  }

  @override
  String stockGroupExpired(int count) {
    return 'Đã hết hạn ($count)';
  }

  @override
  String get stockNoBoxes => 'Chưa có hộp';

  @override
  String stockExpiryGroupLine(int count, String amount, String unit, String month) {
    return '$count hộp còn $amount $unit · hạn $month';
  }

  @override
  String finishedBoxesRow(int count) {
    return 'Hộp đã dùng hết ($count)';
  }

  @override
  String get finishedBoxesTitle => 'Hộp đã dùng hết';

  @override
  String finishedBoxAdded(String added, String finished) {
    return 'Thêm $added · dùng hết $finished';
  }

  @override
  String finishedBoxAddedUnknown(String added) {
    return 'Thêm $added · chưa rõ ngày dùng hết';
  }

  @override
  String finishedBoxDays(int days) {
    return '$days ngày';
  }

  @override
  String finishedBoxExpiry(String month) {
    return 'hạn $month';
  }

  @override
  String get finishedBoxesLoadFailed => 'Chưa đọc được danh sách hộp.';

  @override
  String expiryNotifLine(String name, String month) {
    return '$name · hạn $month';
  }

  @override
  String get reportExport => 'Xuất báo cáo';

  @override
  String get reportExportSubtitle => 'Tệp CSV theo khoảng ngày, mở bằng bảng tính.';

  @override
  String get reportRangeHeader => 'Khoảng ngày';

  @override
  String get reportRange7 => '7 ngày';

  @override
  String get reportRange14 => '14 ngày';

  @override
  String get reportRange30 => '30 ngày';

  @override
  String get reportRangeCustom => 'Tự chọn';

  @override
  String reportRangeLine(String from, String to, int count) {
    return '$from – $to ($count ngày)';
  }

  @override
  String get reportFromDate => 'Từ ngày';

  @override
  String get reportToDate => 'Tới ngày';

  @override
  String get reportMaxDaysNote => 'Tối đa 30 ngày.';

  @override
  String get reportNoLoggedDays => 'Không có ngày nào được ghi trong khoảng này.';

  @override
  String get reportContentsHeader => 'Tệp gồm';

  @override
  String get reportContentsNutrients => 'Vi chất theo ngày, so với mức khuyến nghị và giới hạn an toàn';

  @override
  String get reportContentsAverage => 'Trung bình các ngày có ghi';

  @override
  String get reportContentsEnergy => 'Năng lượng, đạm, béo, carb';

  @override
  String get reportContentsMacros => 'Đạm, béo, carb';

  @override
  String get reportContentsDosesFoods => 'Lần uống bổ sung, món đã ghi';

  @override
  String get reportContentsWaterWorkouts => 'Nước uống, buổi tập';

  @override
  String get reportNoName => 'Không có tên bạn trong tệp.';

  @override
  String get reportExcelHint =>
      'Mở bằng Excel tiếng Việt mà số bị lệch cột: dùng Dữ liệu → Từ văn bản, chọn dấu phẩy ngăn cột.';

  @override
  String get reportExportAction => 'Xuất CSV';

  @override
  String get reportExportDialogTitle => 'Xuất báo cáo?';

  @override
  String get reportSaved => 'Đã lưu báo cáo.';

  @override
  String get reportSaveFailed => 'Chưa lưu được báo cáo. Thử lại, hoặc chọn chỗ lưu khác.';

  @override
  String get reportLoadFailed => 'Chưa đọc được nhật ký. Thử lại.';

  @override
  String get reportCsvTitle => 'Báo cáo WholeWell';

  @override
  String get reportCsvExportedOn => 'Ngày xuất';

  @override
  String get reportCsvPackVersion => 'Phiên bản dữ liệu';

  @override
  String get reportCsvReferenceGroup => 'Nhóm tham chiếu';

  @override
  String get reportCsvCautionMode => 'Chế độ thận trọng';

  @override
  String get reportCsvSources => 'Nguồn';

  @override
  String get reportCsvSourcesValue => 'NASEM; Dietary Guidelines 2025–2030; Physical Activity Guidelines, bản 2';

  @override
  String get reportCsvNote => 'Ghi chú';

  @override
  String get reportCsvNoteValue =>
      'Ô trống là app chưa có số liệu, không có nghĩa là bằng 0. Tổng và cột Vượt giới hạn chỉ tính phần đã có số liệu; trung bình chia cho số ngày có ghi.';

  @override
  String get reportCsvYes => 'Có';

  @override
  String get reportCsvNo => 'Không';

  @override
  String get reportCsvUnknown => 'Chưa rõ';

  @override
  String get reportCsvAdult => 'Người lớn';

  @override
  String reportCsvAgeRange(int min, int max) {
    return '$min–$max tuổi';
  }

  @override
  String reportCsvAgeFrom(int min) {
    return 'từ $min tuổi';
  }

  @override
  String get reportCsvDailyTitle => 'Vi chất theo ngày';

  @override
  String get reportCsvDailyHeader =>
      'Ngày,Chất,Đơn vị,Tổng mọi nguồn,Từ thực phẩm,Từ bổ sung,Mức khuyến nghị,% mức khuyến nghị,Ước tính,Phần tính giới hạn,Giới hạn an toàn,Vượt giới hạn,Chất tính giới hạn,Đơn vị giới hạn';

  @override
  String get reportCsvDailyHeaderCaution =>
      'Ngày,Chất,Đơn vị,Tổng mọi nguồn,Từ thực phẩm,Từ bổ sung,Mức tham chiếu,% mức tham chiếu,Ước tính,Phần tính giới hạn,Giới hạn an toàn,Vượt giới hạn,Chất tính giới hạn,Đơn vị giới hạn';

  @override
  String get reportCsvAverageHeader =>
      'Chất,Đơn vị,Trung bình mỗi ngày,Số ngày có ghi,Số ngày vượt giới hạn,Số ngày có số liệu';

  @override
  String get reportCsvEnergyTitle => 'Năng lượng và đa lượng theo ngày';

  @override
  String get reportCsvEnergyHeader =>
      'Ngày,Năng lượng (kcal),Đạm (g),Béo (g),Carb (g),Chất xơ (g),Số món chưa rõ năng lượng,Số món chưa rõ đạm/béo/carb';

  @override
  String get reportCsvDosesTitle => 'Lần uống bổ sung';

  @override
  String get reportCsvDosesHeader => 'Ngày giờ,Sản phẩm,Số khẩu phần,Loại';

  @override
  String get reportCsvDoseScheduled => 'Theo lịch';

  @override
  String get reportCsvDoseExtra => 'Uống thêm';

  @override
  String get reportCsvDoseOneOff => 'Ngoài lịch';

  @override
  String get reportCsvFoodsTitle => 'Món đã ghi';

  @override
  String get reportCsvFoodsHeader => 'Ngày giờ,Bữa,Món,Lượng,Đơn vị,Ước tính';

  @override
  String get reportCsvWaterTitle => 'Nước uống';

  @override
  String get reportCsvWaterHeader => 'Ngày,Tổng (ml)';

  @override
  String get reportCsvWorkoutsTitle => 'Buổi tập';

  @override
  String get reportCsvWorkoutsHeader => 'Ngày giờ,Hoạt động,Phút,Mức gắng sức,Tăng cơ';

  @override
  String get homeRecipeCreate => 'Tạo món nhà nấu';

  @override
  String get homeRecipeEditTitle => 'Sửa món nhà nấu';

  @override
  String get homeRecipeName => 'Tên món';

  @override
  String get homeRecipeNameRequired => 'Nhập tên món.';

  @override
  String homeRecipeIngredients(int count) {
    return 'Nguyên liệu ($count)';
  }

  @override
  String homeRecipeGrams(String grams) {
    return '$grams g';
  }

  @override
  String get homeRecipeAddIngredient => 'Thêm nguyên liệu';

  @override
  String get homeRecipeMoveUp => 'Chuyển lên';

  @override
  String get homeRecipeMoveDown => 'Chuyển xuống';

  @override
  String get homeRecipeNeedIngredient => 'Thêm ít nhất một nguyên liệu.';

  @override
  String homeRecipeTotalGrams(String grams) {
    return 'Tổng $grams g nguyên liệu sống';
  }

  @override
  String get homeRecipeServings => 'Chia mấy phần';

  @override
  String get homeRecipeServingsInvalid => 'Số phần từ 0,5 đến 50.';

  @override
  String get homeRecipeGramsInvalid => 'Lượng từ 1 đến 10.000 g.';

  @override
  String get homeRecipeTooMany => 'Tối đa 40 nguyên liệu.';

  @override
  String homeRecipeAddedLine(int count, String names) {
    return 'Đã thêm $count: $names';
  }

  @override
  String homeRecipePreviewHeader(String grams) {
    return 'Một phần ($grams g)';
  }

  @override
  String get homeRecipeEnergy => 'Năng lượng';

  @override
  String homeRecipeKcal(String kcal) {
    return '$kcal kcal';
  }

  @override
  String get homeRecipePartialNote => 'Có nguyên liệu chưa đủ số, nên số thật có thể cao hơn.';

  @override
  String homeRecipeItemNoData(String amounts) {
    return 'Chưa có số $amounts';
  }

  @override
  String get homeRecipeRawNote => 'Số tính từ nguyên liệu sống trong thư viện, chưa tính thay đổi khi nấu.';

  @override
  String get homeRecipeSearchHint => 'Tìm nguyên liệu';

  @override
  String get homeRecipeNoMatch => 'Không thấy nguyên liệu nào khớp.';

  @override
  String get homeRecipeAmount => 'Lượng';

  @override
  String get homeRecipeByPortion => 'Hoặc theo khẩu phần';

  @override
  String homeRecipePortionGrams(String label, String grams) {
    return '$label ($grams g)';
  }

  @override
  String get homeRecipeAddAction => 'Thêm';

  @override
  String get homeRecipeGroup => 'Món nhà nấu';

  @override
  String get homeRecipeLibraryGroup => 'Thư viện';

  @override
  String homeRecipeRowSubtitle(String servings) {
    return '$servings phần';
  }

  @override
  String homeRecipeMissing(String names) {
    return 'Có nguyên liệu không còn trong thư viện: $names. Sửa món để ghi tiếp.';
  }

  @override
  String get homeRecipeEditAction => 'Sửa món';

  @override
  String get homeRecipeFromTemplate => 'Chỉnh nguyên liệu cho nhà mình';

  @override
  String get homeRecipeFromTemplateHint => 'Chép công thức sang Món nhà nấu để sửa gam.';

  @override
  String homeRecipeFromTemplateName(String name) {
    return '$name nhà mình';
  }

  @override
  String get homeRecipeDuplicate => 'Nhân bản';

  @override
  String homeRecipeDuplicateName(String name) {
    return '$name (bản sao)';
  }

  @override
  String get homeRecipeMissingItem => 'Không còn trong thư viện';

  @override
  String activityCardTitle(String range) {
    return 'Vận động tuần này · $range';
  }

  @override
  String activityCardTitleOther(String range) {
    return 'Vận động · $range';
  }

  @override
  String activityModerateEquivalent(String minutes) {
    return '$minutes phút vận động vừa (tương đương)';
  }

  @override
  String activityStrengthDays(String days, String target) {
    return 'Tập tăng cơ $days / $target ngày';
  }

  @override
  String get activityCardEmpty => 'Chưa ghi buổi tập nào tuần này.';

  @override
  String activityBarSemantics(String minutes, String low, String high) {
    return '$minutes phút vận động vừa tương đương, mức khuyến nghị $low đến $high phút mỗi tuần';
  }

  @override
  String get activityScreenTitle => 'Vận động';

  @override
  String activityThisWeek(String range) {
    return 'Tuần này · $range';
  }

  @override
  String activityMinutesDetail(String moderate, String vigorous) {
    return 'Vừa $moderate phút · Mạnh $vigorous phút';
  }

  @override
  String activityGuideline(
    String moderateLow,
    String moderateHigh,
    String vigorousLow,
    String vigorousHigh,
    String days,
  ) {
    return 'Mức khuyến nghị cho người lớn: $moderateLow–$moderateHigh phút vận động vừa mỗi tuần, hoặc $vigorousLow–$vigorousHigh phút vận động mạnh, hoặc kết hợp hai mức tương đương. 1 phút mạnh tính bằng 2 phút vừa. Tập tăng cơ từ $days ngày mỗi tuần.';
  }

  @override
  String get activityWorkoutsThisWeek => 'Buổi tập tuần này';

  @override
  String activityWorkoutDate(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String activityWorkoutMinutes(String minutes) {
    return '$minutes phút';
  }

  @override
  String get activityIntensityLight => 'nhẹ · không tính vào phút';

  @override
  String get activityIntensityModerate => 'vừa';

  @override
  String get activityIntensityVigorous => 'mạnh';

  @override
  String get activityStrengthOnlyTag => 'tăng cơ · không tính vào phút';

  @override
  String get activityStrengthTag => 'tăng cơ';

  @override
  String activityPastWeeks(int count) {
    return '$count tuần trước';
  }

  @override
  String activityPastWeekSummary(String minutes, String days) {
    return '$minutes phút · tăng cơ $days';
  }

  @override
  String get activityPastWeekNone => 'Không có buổi tập';

  @override
  String get activityScreenEmpty => 'Chưa có buổi tập nào. Ghi buổi tập bằng nút Ghi ở Hôm nay.';

  @override
  String get activityLoadFailed => 'Chưa đọc được buổi tập.';

  @override
  String get displayShowActivityCard => 'Vận động tuần này';

  @override
  String get displayShowActivityCardHint => 'Phút vận động vừa trong tuần và số ngày tập tăng cơ.';

  @override
  String get planListTitle => 'Lịch tập';

  @override
  String get planAddTitle => 'Thêm lịch tập';

  @override
  String get planEditTitle => 'Sửa lịch tập';

  @override
  String get planPickActivityTitle => 'Chọn hoạt động';

  @override
  String get planGroupToday => 'Hôm nay';

  @override
  String get planGroupUnmarked => 'Chưa đánh dấu';

  @override
  String get planGroupPlans => 'Các lịch';

  @override
  String get planGroupWeek => 'Theo lịch tuần này (dự kiến)';

  @override
  String planSessionHeader(String time, String name) {
    return '$time · $name';
  }

  @override
  String planSessionHeaderDay(String day, String time, String name) {
    return '$day · $time · $name';
  }

  @override
  String planItemLine(String activity, int minutes) {
    return '$activity · $minutes phút';
  }

  @override
  String planCountLine(int count, int minutes) {
    return '$count hoạt động · $minutes phút';
  }

  @override
  String get planDoneAction => 'Đã tập';

  @override
  String get planEarlyAction => 'Tập sớm?';

  @override
  String get planLogDifferent => 'Ghi khác dự kiến…';

  @override
  String get planSkipAction => 'Bỏ qua';

  @override
  String get planUnskipAction => 'Đánh dấu lại';

  @override
  String planSessionMenu(String time) {
    return 'Thao tác khác cho buổi $time';
  }

  @override
  String planDoneLine(String time, int count, String minutes) {
    return 'Đã tập lúc $time · $count hoạt động · $minutes phút';
  }

  @override
  String get planSkippedLine => 'Đã bỏ qua';

  @override
  String get planDefaultName => 'Buổi tập';

  @override
  String planRowSchedule(String repeat, String time) {
    return '$repeat · $time';
  }

  @override
  String get planRemindOn => 'Có nhắc giờ';

  @override
  String planWeekTotals(int minutes, int days) {
    return '$minutes phút vận động vừa (tương đương) · Tập tăng cơ $days ngày';
  }

  @override
  String planWeekNote(int low, int high, int days) {
    return 'Khuyến nghị cho người lớn: $low–$high phút mỗi tuần, tập tăng cơ từ $days ngày. Số ở màn Vận động chỉ tính buổi đã ghi.';
  }

  @override
  String planWeekUnknown(int count) {
    return 'Chưa tính $count hoạt động chưa rõ mức gắng sức';
  }

  @override
  String get planEmpty => 'Chưa có lịch tập. Đặt giờ và các hoạt động để được nhắc và đánh dấu một chạm.';

  @override
  String get planTodayNone => 'Hôm nay không có buổi theo lịch.';

  @override
  String get planLoadFailed => 'Chưa đọc được lịch tập.';

  @override
  String get planRemindersOff => 'Nhắc giờ đang tắt nên tới giờ tập không có thông báo.';

  @override
  String get planRemindersTurnOn => 'Bật';

  @override
  String get planNameLabel => 'Tên (tùy chọn)';

  @override
  String get planActivitiesHeader => 'Hoạt động';

  @override
  String get planAddActivity => 'Thêm hoạt động';

  @override
  String get planMinutesLabel => 'Số phút';

  @override
  String planRemoveActivity(String activity) {
    return 'Bỏ $activity';
  }

  @override
  String get planTime => 'Giờ';

  @override
  String get planRemind => 'Nhắc giờ';

  @override
  String get planDelete => 'Xóa lịch này';

  @override
  String get planDeleteTitle => 'Xóa lịch tập này?';

  @override
  String get planDeleteBody => 'Các buổi đã ghi vẫn ở nhật ký.';

  @override
  String get planDeleted => 'Đã xóa lịch';

  @override
  String get planNeedActivity => 'Thêm ít nhất một hoạt động.';

  @override
  String get planMinutesError => 'Số phút từ 1 đến 600.';

  @override
  String planLogSheetTitle(String name, String time) {
    return 'Ghi buổi tập · $name $time';
  }

  @override
  String get planLogPickOne => 'Chọn ít nhất một hoạt động.';

  @override
  String get planCardTitle => 'Buổi tập theo lịch';

  @override
  String planCardMore(int count) {
    return 'Còn $count buổi khác hôm nay';
  }

  @override
  String planLoggedSnack(String time) {
    return 'Đã ghi buổi tập $time';
  }

  @override
  String get displayPlanCardHint => 'Buổi tập theo lịch chưa đánh dấu của hôm nay và nút Đã tập.';

  @override
  String get workoutFutureNote => 'Giờ này chưa tới: app đặt lịch một lần hôm nay, chưa ghi vào nhật ký.';

  @override
  String workoutFutureRemind(String time) {
    return 'Nhắc lúc $time';
  }

  @override
  String get workoutFutureSave => 'Đặt lịch';

  @override
  String workoutPlanMatch(String name, String time) {
    return 'Hôm nay có buổi $name $time theo lịch, gồm hoạt động này.';
  }

  @override
  String get workoutPlanReplace => 'Thay cho buổi theo lịch';

  @override
  String get workoutPlanExtra => 'Ghi thêm';

  @override
  String workoutFromPlan(String name, String time) {
    return 'Thuộc buổi $name $time theo lịch';
  }

  @override
  String get householdTitle => 'Kho dùng chung';

  @override
  String get householdIntro =>
      'Bạn mua và nhập kho cho cả nhà, đặt lịch uống cho từng người. Kho tự trừ theo lịch của mọi người và cho biết khi nào hết.';

  @override
  String get householdBulletConsent => 'Mỗi người nhà cần tên gọi, tuổi, giới. Chỉ nhập khi người nhà đồng ý.';

  @override
  String get householdBulletDefault =>
      'Mặc định ai cũng uống đúng lịch. Hôm nào ai không uống thì bạn sửa lịch sử uống của người đó.';

  @override
  String get householdBulletLimits =>
      'WholeWell báo khi lịch của người nhà vượt giới hạn an toàn theo tuổi và giới của họ, không so mức khuyến nghị.';

  @override
  String get householdBulletSeparate =>
      'Lần uống của người nhà không tính vào số liệu của bạn. Không có nhắc giờ cho người nhà.';

  @override
  String get householdOffNote => 'Đang tắt: kho không trừ cho người nhà, ngày hết chỉ tính lịch của bạn.';

  @override
  String get householdMeHint => 'Cả nhà dùng chung kho';

  @override
  String get householdMeOnEmpty => 'Thêm người nhà ở tab Bổ sung';

  @override
  String householdMeOnMembers(int n) {
    return 'Tôi và $n người nhà';
  }

  @override
  String householdMeMembers(int n) {
    return '$n người nhà';
  }

  @override
  String get householdMeEmpty => 'Đang bật · chưa có người nhà';

  @override
  String householdMemberMale(String name, int age) {
    return '$name · Nam $age';
  }

  @override
  String householdMemberFemale(String name, int age) {
    return '$name · Nữ $age';
  }

  @override
  String householdUlLine(String nutrients) {
    return 'Lịch vượt giới hạn: $nutrients';
  }

  @override
  String get householdAddMember => 'Thêm người nhà';

  @override
  String get householdYou => 'Bạn';

  @override
  String householdPerDay(String name, String amount, String unit) {
    return '$name $amount $unit/ngày';
  }

  @override
  String householdPerWeek(String name, String amount, String unit) {
    return '$name $amount $unit/tuần';
  }

  @override
  String get householdEditTitle => 'Sửa thông tin';

  @override
  String get householdName => 'Tên gọi';

  @override
  String get householdAge => 'Tuổi';

  @override
  String get householdMale => 'Nam';

  @override
  String get householdFemale => 'Nữ';

  @override
  String get householdPregnant => 'Mang thai hoặc cho con bú?';

  @override
  String get householdCaution => 'Dùng thuốc theo chỉ định của bác sĩ, hoặc bệnh mạn tính?';

  @override
  String householdConsent(String name) {
    return '$name đồng ý cho tôi nhập tuổi, giới và lịch uống của $name.';
  }

  @override
  String get householdConsentNoName => 'Người nhà đồng ý cho tôi nhập tuổi, giới và lịch uống của họ.';

  @override
  String get householdFormNote =>
      'Tuổi và giới chỉ dùng để báo khi lịch vượt giới hạn an toàn. Dữ liệu chỉ ở trên máy này.';

  @override
  String householdNotChecked(String name) {
    return 'Không so giới hạn an toàn cho $name: bản này chỉ so cho người lớn từ 18 tuổi, không mang thai, không cho con bú. $name vẫn dùng kho chung được.';
  }

  @override
  String householdColor(int index) {
    return 'Màu $index';
  }

  @override
  String get householdErrName => 'Nhập tên gọi.';

  @override
  String get householdErrDuplicate => 'Tên này đã có.';

  @override
  String get householdErrAge => 'Nhập tuổi từ 1 đến 120.';

  @override
  String get householdErrSex => 'Chọn giới.';

  @override
  String get householdErrChoice => 'Chọn Có hoặc Không.';

  @override
  String get householdErrConsent => 'Cần người nhà đồng ý trước khi lưu.';

  @override
  String householdBlockSummary(int hours, int products) {
    return '$hours giờ · $products sản phẩm';
  }

  @override
  String householdTabUlSemantic(String name) {
    return '$name, lịch vượt giới hạn an toàn';
  }

  @override
  String householdAddTimeFor(String name) {
    return 'Thêm giờ cho $name';
  }

  @override
  String householdEditTimeFor(String name) {
    return 'Sửa giờ cho $name';
  }

  @override
  String get householdNoTimes => 'Chưa có giờ uống nào.';

  @override
  String householdUlTitle(String name) {
    return 'Lịch của $name vượt giới hạn an toàn';
  }

  @override
  String householdAgeYears(int age) {
    return '$age tuổi';
  }

  @override
  String get householdCautionTag => 'Thận trọng';

  @override
  String get householdNoLimitsLong => 'Không so giới hạn an toàn';

  @override
  String householdCautionNote(String name) {
    return 'Các mức trong app dành cho người khỏe mạnh. Với tình trạng của $name, mức phù hợp có thể khác; hãy hỏi bác sĩ.';
  }

  @override
  String get householdHistory => 'Lịch sử uống';

  @override
  String get householdNotYet => 'Chưa tới giờ';

  @override
  String get householdOutOfStock => 'Kho đã hết, không trừ được';

  @override
  String get householdNoBoxes => 'Chưa có hộp, không trừ được';

  @override
  String get householdDaySkip => 'Đánh dấu cả ngày: Không uống';

  @override
  String get householdDayTake => 'Đánh dấu cả ngày: Đã uống';

  @override
  String get householdPastSkip => 'Đánh dấu các lần đã qua: Không uống';

  @override
  String get householdPastTake => 'Đánh dấu các lần đã qua: Đã uống';

  @override
  String get householdNoSchedulesDay => 'Không có lịch uống ngày này.';

  @override
  String get householdTimetableRow => 'Thời gian biểu';

  @override
  String householdTimetableOf(String name) {
    return 'Thời gian biểu của $name';
  }

  @override
  String householdFooter(String name, String date) {
    return 'Kho trừ theo lịch từ $date. Bỏ tích lần nào $name không uống để trả lại kho. Cảnh báo chưa tính thức ăn.';
  }

  @override
  String householdFooterNoLimits(String name, String date) {
    return 'Kho trừ theo lịch từ $date. Bỏ tích lần nào $name không uống để trả lại kho.';
  }

  @override
  String householdSnackSkipped(String amount, String unit, String product) {
    return 'Đã đánh dấu không uống · trả $amount $unit $product vào kho';
  }

  @override
  String householdSnackTaken(String amount, String unit, String product) {
    return 'Đã đánh dấu đã uống · trừ $amount $unit $product';
  }

  @override
  String get householdSnackSkippedNoStock => 'Đã đánh dấu không uống';

  @override
  String get householdSnackTakenNoStock => 'Đã đánh dấu đã uống · kho đã hết, không trừ được';

  @override
  String get householdSnackTakenNoBoxes => 'Đã đánh dấu đã uống · chưa có hộp, không trừ được';

  @override
  String get householdSnackDaySkipped => 'Đã đánh dấu cả ngày không uống';

  @override
  String get householdSnackDayTaken => 'Đã đánh dấu cả ngày đã uống';

  @override
  String householdSnackPastSkipped(int count, String times) {
    return 'Đã bỏ $count lần. Lịch $times vẫn giữ nguyên.';
  }

  @override
  String householdSnackPastTaken(int count, String times) {
    return 'Đã đánh dấu $count lần đã uống. Lịch $times vẫn giữ nguyên.';
  }

  @override
  String get householdMenuTooltip => 'Tùy chọn người nhà';

  @override
  String get householdMenuEdit => 'Sửa thông tin';

  @override
  String householdMenuDelete(String name) {
    return 'Xóa $name';
  }

  @override
  String householdDeleteTitle(String name) {
    return 'Xóa $name?';
  }

  @override
  String householdDeleteBody(String name) {
    return 'Thông tin, thời gian biểu và lịch sử uống của $name bị xóa khỏi máy. Số đã trừ khỏi kho giữ nguyên.';
  }

  @override
  String householdDeleted(String name) {
    return 'Đã xóa $name';
  }

  @override
  String get householdWhoUses => 'Ai đang dùng';

  @override
  String get householdWhoUsesNote => 'Ngày hết tính theo lịch của mọi người.';

  @override
  String get householdPrevDay => 'Ngày trước';

  @override
  String get householdNextDay => 'Ngày sau';

  @override
  String get formActive => 'dạng hoạt động';

  @override
  String get formHighlighted => 'dạng được làm nổi bật';

  @override
  String todayFormMore(int count) {
    return '+$count dạng khác';
  }

  @override
  String todayFormLinesSemantics(String lines) {
    return 'Dạng trên nhãn: $lines';
  }

  @override
  String get nutrientFormConverts => 'Cơ thể chuyển sang dạng hoạt động';

  @override
  String get nutrientHighlightHeader => 'Dạng được làm nổi bật';

  @override
  String get nutrientHighlightActive => 'Dạng hoạt động';

  @override
  String get nutrientFormNotesHeader => 'Dạng trong viên bổ sung';

  @override
  String get nutrientFormSameAmount => 'Lượng app tính không đổi theo dạng.';

  @override
  String get nutrientFormVitEAmount => 'App đã tính theo dạng trên nhãn khi nhãn ghi rõ.';

  @override
  String nutrientFormSource(String page) {
    return 'Nguồn: NIH ODS, $page';
  }

  @override
  String nutrientFormSourceSemantics(String page) {
    return 'Nguồn: NIH ODS, $page, mở trình duyệt';
  }

  @override
  String get remindersSpeech => 'Đọc to khi đến giờ uống';

  @override
  String get remindersSpeechHint =>
      'Đọc giờ, tên sản phẩm và lượng. Người xung quanh có thể nghe thấy. Không đọc khi máy im lặng, rung hoặc Không làm phiền.';

  @override
  String get speechPreview => 'Nghe thử';

  @override
  String get speechStop => 'Dừng đọc';

  @override
  String get speechFailedTitle => 'Máy không đọc được';

  @override
  String get speechFailedBody => 'Thử lại hoặc kiểm tra giọng đọc của máy.';

  @override
  String get speechNoVietnameseTitle => 'Máy chưa có giọng tiếng Việt';

  @override
  String get speechNoVietnameseBody => 'Tải giọng tiếng Việt trong cài đặt của máy rồi bật lại.';

  @override
  String get speechMissingVietnamese => 'Máy chưa có giọng tiếng Việt nên chưa đọc được.';

  @override
  String get speechMissingEnglish => 'Máy chưa có giọng tiếng Anh. Tên tiếng Anh đang đọc bằng giọng Việt.';

  @override
  String get speechGetVoices => 'Tải giọng đọc';

  @override
  String get speechLangTitle => 'Giọng đọc tên';

  @override
  String get speechLangAuto => 'Tự động';

  @override
  String speechLangReading(String languages) {
    return 'Đang đọc bằng $languages';
  }

  @override
  String speechLanguagesJoin(String first, String last) {
    return '$first và $last';
  }

  @override
  String get speechLangMissing => 'Máy chưa có giọng này';

  @override
  String speechLanguage(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'vi': 'Tiếng Việt',
      'en': 'Tiếng Anh',
      'fr': 'Tiếng Pháp',
      'de': 'Tiếng Đức',
      'es': 'Tiếng Tây Ban Nha',
      'ja': 'Tiếng Nhật',
      'ko': 'Tiếng Hàn',
      'zh': 'Tiếng Trung',
      'ru': 'Tiếng Nga',
      'th': 'Tiếng Thái',
      'other': 'Tiếng khác',
    });
    return '$_temp0';
  }
}
