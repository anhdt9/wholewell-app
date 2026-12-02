/// Đăng nhập Google cho Google Drive `appDataFolder` (phần trong của `DriveService`): interface, kết quả, bản giả.
/// Bản thật `GoogleSignInAuth` ở `google_drive.dart`.
library;

import 'dart:io' show SocketException;

class GoogleAuthAccount {
  final String id;
  final String email;

  const GoogleAuthAccount({required this.id, required this.email});
}

/// Kết quả kiểm tra hoặc đăng nhập Google.
sealed class GoogleAuthOutcome {
  const GoogleAuthOutcome();
}

final class GoogleAuthSignedIn extends GoogleAuthOutcome {
  final GoogleAuthAccount account;
  const GoogleAuthSignedIn(this.account);
}

final class GoogleAuthCancelled extends GoogleAuthOutcome {
  const GoogleAuthCancelled();
}

final class GoogleAuthFailed extends GoogleAuthOutcome {
  final String reason;
  final bool isNetworkError;
  const GoogleAuthFailed(this.reason, {this.isNetworkError = false});
}

/// Interface đăng nhập Google cho Google Drive `appDataFolder`.
abstract interface class GoogleAuth {
  Future<GoogleAuthAccount?> currentUser();
  Future<GoogleAuthOutcome> signIn();

  /// Thử khôi phục phiên im lặng khi mở app (dùng cho `DrivePendingDeleteStore`).
  /// Trả `null` nếu chưa đăng nhập / đã thu hồi quyền; ném lỗi nếu lỗi mạng tạm thời.
  Future<GoogleAuthAccount?> signInSilently();
  Future<void> signOut();

  /// Thu hồi quyền đã cấp cho ứng dụng và đăng xuất.
  Future<void> disconnect();

  /// Lấy header `Authorization` cho scope `drive.appdata`.
  Future<Map<String, String>?> authHeaders({bool interactive = false});
}

class FakeGoogleAuth implements GoogleAuth {
  GoogleAuthAccount? _user;
  bool cancelled = false;
  String? failReason;
  bool failNetworkOnSignIn = false;
  bool failNetworkOnSilent = false;
  bool silentRevoked = false;
  bool failOnDisconnect = false;
  int signInCalls = 0;
  int signInSilentlyCalls = 0;
  int signOutCalls = 0;
  int disconnectCalls = 0;
  Map<String, String>? fakeHeaders = const {'Authorization': 'Bearer fake-token'};

  /// Tài khoản người dùng chọn ở lần đăng nhập kế tiếp (giả lập chọn tài khoản khác); null thì giữ tài khoản cũ.
  GoogleAuthAccount? nextSignInAccount;

  FakeGoogleAuth({GoogleAuthAccount? initialUser}) : _user = initialUser;

  @override
  Future<GoogleAuthAccount?> currentUser() async => _user;

  @override
  Future<GoogleAuthOutcome> signIn() async {
    signInCalls++;
    if (cancelled) return const GoogleAuthCancelled();
    if (failNetworkOnSignIn) {
      return const GoogleAuthFailed('network', isNetworkError: true);
    }
    if (failReason != null) return GoogleAuthFailed(failReason!);
    final next = nextSignInAccount;
    if (next != null) {
      _user = next;
      nextSignInAccount = null;
    }
    _user ??= const GoogleAuthAccount(id: 'fake-user', email: 'test@example.com');
    silentRevoked = false;
    return GoogleAuthSignedIn(_user!);
  }

  @override
  Future<GoogleAuthAccount?> signInSilently() async {
    signInSilentlyCalls++;
    if (failNetworkOnSilent) throw const SocketException('offline');
    if (silentRevoked) {
      _user = null;
      return null;
    }
    return _user;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _user = null;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    if (failOnDisconnect) throw const SocketException('offline');
    _user = null;
  }

  @override
  Future<Map<String, String>?> authHeaders({bool interactive = false}) async {
    if (_user == null) return null;
    return fakeHeaders;
  }
}
