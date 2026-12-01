/// Icon theo loại hoạt động của buổi tập (đặc tả ui-batch-3, mục B). Chỉ là cách trình bày, nhóm theo mã hoạt động
/// của 2024 Adult Compendium có trong gói; mã không có trong bảng dùng icon chung.
library;

import 'package:flutter/widgets.dart' show IconData;

import '../design_system/tokens.dart' show LucideIcons;

const _byCode = <String, IconData>{
  '17080': LucideIcons.mountain,
  '02050': LucideIcons.dumbbell,
  '02054': LucideIcons.dumbbell,
  '02020': LucideIcons.bicepsFlexed,
  '02022': LucideIcons.bicepsFlexed,
  '02024': LucideIcons.bicepsFlexed,
  '02150': LucideIcons.personStanding,
  '02160': LucideIcons.personStanding,
  '02105': LucideIcons.personStanding,
  '02101': LucideIcons.personStanding,
  '15670': LucideIcons.leaf,
  '02048': LucideIcons.zap,
  '02035': LucideIcons.zap,
  '02040': LucideIcons.zap,
  '02210': LucideIcons.zap,
  '02214': LucideIcons.zap,
  '02071': LucideIcons.sailboat,
  '02068': LucideIcons.repeat,
  '15605': LucideIcons.goal,
  '15610': LucideIcons.goal,
  '15720': LucideIcons.volleyball,
  '15020': LucideIcons.circleDot,
  '15030': LucideIcons.circleDot,
  '15675': LucideIcons.circleDot,
  '15660': LucideIcons.circleDot,
  '15055': LucideIcons.circleDot,
};

/// Icon của hoạt động [code]: theo mã, rồi theo nhóm hai chữ số đầu (đi bộ, chạy, đạp xe, bơi), còn lại icon chung.
IconData activityIcon(String code) {
  final exact = _byCode[code];
  if (exact != null) return exact;
  return switch (code.length >= 2 ? code.substring(0, 2) : code) {
    '17' => LucideIcons.footprints,
    '12' => LucideIcons.wind,
    '01' => LucideIcons.bike,
    '18' => LucideIcons.waves,
    _ => LucideIcons.activity,
  };
}
