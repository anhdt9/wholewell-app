/// Icon theo loại hoạt động của buổi tập (đặc tả ui-batch-3, mục B). Chỉ là cách trình bày, nhóm theo mã hoạt động
/// của 2024 Adult Compendium có trong gói; mã không có trong bảng dùng icon chung.
library;

import '../design_system/tokens.dart' show AppDuotone, DuotoneIconData;

const _byCode = <String, DuotoneIconData>{
  // Leo núi, leo cầu thang.
  '17080': AppDuotone.hike,
  '17131': AppDuotone.stairs,
  // Tập tạ, thể lực với sức nặng cơ thể.
  '02050': AppDuotone.workout,
  '02054': AppDuotone.workout,
  '02020': AppDuotone.bodyweight,
  '02022': AppDuotone.bodyweight,
  '02024': AppDuotone.bodyweight,
  // Yoga, Pilates, giãn cơ, thái cực quyền.
  '02150': AppDuotone.yoga,
  '02160': AppDuotone.yoga,
  '02105': AppDuotone.yoga,
  '02101': AppDuotone.yoga,
  '15670': AppDuotone.taiChi,
  // Máy elliptical, circuit, HIIT, chèo thuyền, nhảy dây.
  '02048': AppDuotone.intense,
  '02035': AppDuotone.intense,
  '02040': AppDuotone.intense,
  '02210': AppDuotone.intense,
  '02214': AppDuotone.intense,
  '02071': AppDuotone.rowing,
  '02068': AppDuotone.repeat,
  // Bóng: đá, rổ, chuyền; cầu lông, quần vợt, bóng bàn.
  '15605': AppDuotone.football,
  '15610': AppDuotone.football,
  '15055': AppDuotone.basketball,
  '15720': AppDuotone.volleyball,
  '15020': AppDuotone.racquet,
  '15030': AppDuotone.racquet,
  '15675': AppDuotone.racquet,
  '15660': AppDuotone.racquet,
};

/// Icon của hoạt động [code]: theo mã, rồi theo nhóm hai chữ số đầu (đi bộ, chạy, đạp xe, bơi), còn lại icon chung.
DuotoneIconData activityIcon(String code) {
  final exact = _byCode[code];
  if (exact != null) return exact;
  return switch (code.length >= 2 ? code.substring(0, 2) : code) {
    '17' => AppDuotone.walk,
    '12' => AppDuotone.run,
    '01' => AppDuotone.bike,
    '18' => AppDuotone.swim,
    _ => AppDuotone.otherActivity,
  };
}

/// Tên hoạt động để hiển thị: không cho xuống dòng giữa đơn vị "km/h" (ký tự nối không rộng).
String activityLabel(String name) => name.replaceAll('km/h', 'km⁠/⁠h');
