/// Mở màn một lần khi chạm nhanh hai lần (rà soát 03/12, T4).
library;

import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

bool _pushPending = false;

extension PushOnce on BuildContext {
  /// Như `context.push`, nhưng bỏ qua khi:
  /// - đã có một lần mở màn trong khung hình này (GoRouter thêm màn ở khung sau, nên chạm thứ hai trước đó vẫn tới);
  /// - màn chứa nút đã bị màn khác che (còn trong ngăn xếp nhưng không ở trên cùng).
  ///
  /// Bảng hoặc hộp thoại vừa đóng rồi mở màn (vd. bảng Ghi) vẫn mở được: route đang đóng không còn trong ngăn xếp.
  Future<T?> pushOnce<T extends Object?>(String location, {Object? extra}) {
    final route = ModalRoute.of(this);
    if (_pushPending || (route != null && route.isActive && !route.isCurrent)) return Future<T?>.value();
    _markPending();
    return push<T>(location, extra: extra);
  }

  /// Mở màn dựng tại chỗ (không phải route của GoRouter), bỏ qua lần chạm thứ hai trong cùng khung hình. Không xét màn
  /// chứa nút có đang ở trên cùng không: có màn mở từ kết quả của ô tìm đang phủ lên nó.
  Future<T?> pushScreenOnce<T extends Object?>(WidgetBuilder builder) {
    if (_pushPending) return Future<T?>.value();
    _markPending();
    return Navigator.of(this).push<T>(MaterialPageRoute<T>(builder: builder));
  }

  void _markPending() {
    _pushPending = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _pushPending = false)
      ..scheduleFrame();
  }
}
