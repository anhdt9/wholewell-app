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
  String get backupDriveIntro => 'Dữ liệu gửi lên thư mục ẩn (appDataFolder) trên Google Drive ở dạng đã mã hóa.';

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
  String get backupConnectDrive => 'Kết nối Google Drive';

  @override
  String get backupToDrive => 'Sao lưu lên Drive';

  @override
  String get backupRestoreDrive => 'Khôi phục từ Drive';

  @override
  String get backupDisconnectDrive => 'Ngắt kết nối Google Drive';

  @override
  String get backupSecretNotice => 'Khóa bản sao lưu chỉ bạn giữ. Quên mã hoặc mật khẩu sẽ không mở lại được tệp.';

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
  String get backupPasswordLabel => 'Mật khẩu (tối thiểu 8 ký tự)';

  @override
  String get backupPasswordConfirmLabel => 'Nhập lại mật khẩu';

  @override
  String get backupCreateFileTitle => 'Tạo tệp sao lưu mã hóa';

  @override
  String get backupChooseLocation => 'Chọn nơi lưu tệp';

  @override
  String get backupEncrypting => 'Đang mã hóa bản sao lưu...';

  @override
  String get backupFileNotSaved => 'Chưa lưu được tệp sao lưu.';

  @override
  String get backupFileSaved => 'Đã lưu bản sao lưu mã hóa.';

  @override
  String get restoreSucceeded => 'Đã khôi phục dữ liệu.';

  @override
  String get restoreWrongSecret => 'Mã khôi phục không đúng hoặc tệp đã bị hỏng.';

  @override
  String get restoreNeedsUpdate =>
      'Tệp sao lưu được tạo bởi phiên bản WholeWell mới hơn. Hãy cập nhật app trước khi khôi phục.';

  @override
  String get restoreFailed => 'Chưa khôi phục được dữ liệu. Thử lại.';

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
  String get restorePickFile => 'Chọn tệp sao lưu';

  @override
  String get restoreSecretLabel => 'Mã khôi phục / mật khẩu';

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
  String get driveConsentPoint2 => '• Google và WholeWell không đọc được nội dung nếu không có mã khôi phục.';

  @override
  String get driveConsentPoint3 => '• Bạn có thể tắt và xóa bản sao lưu bất cứ lúc nào trong Quyền riêng tư.';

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
  String get driveBackupTitle => 'Sao lưu lên Google Drive';

  @override
  String get driveUpload => 'Tải bản sao lưu lên';

  @override
  String get driveUploading => 'Đang mã hóa và tải lên Drive...';

  @override
  String get driveUploadFailed => 'Chưa tải được bản sao lưu lên Google Drive. Kiểm tra mạng và thử lại.';

  @override
  String get driveUploaded => 'Đã sao lưu lên Google Drive.';

  @override
  String get driveRestoreTitle => 'Khôi phục từ Google Drive';

  @override
  String get driveRestoreSignInHint => 'Đăng nhập tài khoản Google đã dùng để sao lưu dữ liệu.';

  @override
  String get driveSignIn => 'Đăng nhập Google';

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
}
