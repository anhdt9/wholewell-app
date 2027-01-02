/// Áp cỡ chữ riêng của app lên một phần cây widget (đặc tả co-chu-rieng).
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/text_scale.dart';

/// Phóng chữ theo bảng của [level], thay cỡ chữ của máy.
@immutable
class AppTextScaler extends TextScaler {
  const AppTextScaler(this.level);

  final TextScaleLevel level;

  @override
  double scale(double fontSize) => level.apply(fontSize);

  @override
  double get textScaleFactor => level.scale;

  // So theo giá trị để đổi cài đặt khác không dựng lại cả app; mỗi mức chỉ có một bảng.
  @override
  bool operator ==(Object other) => other is AppTextScaler && identical(other.level.sizes, level.sizes);

  @override
  int get hashCode => identityHashCode(level.sizes);
}

/// Chữ trong [child] theo [scaler]; null thì giữ cỡ chữ của máy.
class AppTextScale extends StatelessWidget {
  const AppTextScale({super.key, required this.scaler, required this.child});

  final TextScaler? scaler;
  final Widget child;

  @override
  Widget build(BuildContext context) => scaler == null
      ? child
      : MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child,
        );
}
