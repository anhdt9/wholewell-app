/// Vùng của một hàng trên ảnh nhãn, để cắt dải ảnh hàng dưới dòng đọc được (đặc tả label-reading-accuracy, mục 3; thiết
/// kế label-reading-accuracy, "Ảnh hàng trên nhãn").
library;

import 'package:wholewell/domain/label_ocr/ocr_page.dart';

/// Hộp [box] nằm trong tọa độ của ảnh thứ [image] sau khi xoay ngược [angle] (radian, như bước dựng bảng xoay thẳng):
/// điểm `p` của ảnh ứng với `(p.x·cos + p.y·sin, −p.x·sin + p.y·cos)`.
class LabelRowRegion {
  final int image;
  final OcrBox box;
  final double angle;
  const LabelRowRegion(this.image, this.box, this.angle);

  /// Vùng của các hàng [rows] (chỉ số trong [regions], cùng thứ tự với các hàng chữ đưa vào bộ đọc). Hàng cuối là hàng
  /// có lượng; hàng khác chỉ gộp vào khi cùng ảnh, cùng góc và nằm sát (tên xuống dòng, phần dạng ở hàng dưới). null
  /// khi không biết vùng của hàng cuối.
  static LabelRowRegion? of(List<int> rows, List<LabelRowRegion?> regions) {
    if (rows.isEmpty) return null;
    LabelRowRegion? at(int i) => i >= 0 && i < regions.length ? regions[i] : null;
    final main = at(rows.last);
    if (main == null || main.box.width <= 0 || main.box.height <= 0) return null;
    var box = main.box;
    for (final i in rows) {
      final r = at(i);
      if (r == null || r == main || r.image != main.image || (r.angle - main.angle).abs() > 1e-9) continue;
      final u = box.union(r.box);
      // Hàng ở xa (bước dựng bảng ghép nhầm) thì bỏ, không để dải ảnh trùm nửa nhãn.
      if (u.height > 4 * main.box.height) continue;
      box = u;
    }
    return LabelRowRegion(main.image, box, main.angle);
  }

  @override
  String toString() => 'LabelRowRegion($image, $box, $angle)';
}
