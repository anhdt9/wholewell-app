import 'package:flutter/foundation.dart';

import 'result.dart';

typedef CommandAction0<T> = Future<Result<T>> Function();
typedef CommandAction1<T, A> = Future<Result<T>> Function(A arg);

/// Thao tác của ViewModel (ADR 0002), theo mẫu Command của Flutter App Architecture Guide.
///
/// - [running] trong lúc chạy; lời gọi thứ hai khi đang chạy bị bỏ qua (chống bấm hai lần).
/// - [result] giữ kết quả lần chạy gần nhất; [clearResult] xóa sau khi UI đã xử lý.
/// - Sau [dispose] không báo người nghe nữa, kể cả khi thao tác đang chạy dở mới xong.
abstract class Command<T> extends ChangeNotifier {
  bool _running = false;
  Result<T>? _result;
  bool _disposed = false;

  bool get running => _running;
  Result<T>? get result => _result;
  bool get completed => _result is Ok<T>;
  bool get error => _result is Err<T>;

  void clearResult() {
    _result = null;
    _notify();
  }

  Future<void> _execute(CommandAction0<T> action) async {
    if (_running) return;
    _running = true;
    _result = null;
    _notify();
    try {
      _result = await action();
    } on Exception catch (e) {
      _result = Result<T>.error(e);
    } finally {
      _running = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Command không có đối số.
class Command0<T> extends Command<T> {
  Command0(this._action);
  final CommandAction0<T> _action;

  Future<void> execute() => _execute(_action);
}

/// Command có một đối số.
class Command1<T, A> extends Command<T> {
  Command1(this._action);
  final CommandAction1<T, A> _action;

  Future<void> execute(A arg) => _execute(() => _action(arg));
}
