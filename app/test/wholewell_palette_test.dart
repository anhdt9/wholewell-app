// Bảng màu của WholeWell theo thiết kế dai-tu-giao-dien (mục Màu); tương phản tính ngày 10/12/2026.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wholewell/ui/design_system/tokens.dart';

import 'helpers/contrast.dart';

void main() {
  const expected = {
    Brightness.light: (
      canvas: Color(0xFFF4F6F5),
      card: Color(0xFFFFFFFF),
      selected: Color(0xFFE0F1EA),
      textSecondary: Color(0xFF52605B),
      primary: Color(0xFF047857),
      food: Color(0xFF059669),
      supplement: Color(0xFF2563EB),
      energy: Color(0xFFEA580C),
      water: Color(0xFF0284C7),
      exercise: Color(0xFFE11D48),
      warning: Color(0xFFB45309),
      error: Color(0xFFB91C1C),
    ),
    Brightness.dark: (
      canvas: Color(0xFF0B0E0D),
      card: Color(0xFF151B19),
      selected: Color(0xFF1F4236),
      textSecondary: Color(0xFF96A39D),
      primary: Color(0xFF34D399),
      food: Color(0xFF34D399),
      supplement: Color(0xFF60A5FA),
      energy: Color(0xFFFB923C),
      water: Color(0xFF38BDF8),
      exercise: Color(0xFFFB7185),
      warning: Color(0xFFFBBF24),
      error: Color(0xFFF87171),
    ),
  };

  for (final MapEntry(key: brightness, value: c) in expected.entries) {
    testWidgets('màu $brightness theo bảng của thiết kế', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildWholeWellTheme(brightness),
          home: Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox();
            },
          ),
        ),
      );
      final cs = Theme.of(context).colorScheme;
      final ww = context.wwColors;
      final ds = ww.ds;
      expect(cs.surface, c.canvas, reason: 'nền màn');
      expect(cs.surfaceContainerLow, c.card, reason: 'nền thẻ');
      expect(cs.secondaryContainer, c.selected, reason: 'nền chọn');
      expect(cs.onSurfaceVariant, c.textSecondary, reason: 'chữ phụ');
      expect(cs.primary, c.primary, reason: 'thương hiệu (chữ)');
      expect(cs.error, c.error, reason: 'nguy hiểm (chữ)');
      expect(ww.foodSource, c.food, reason: 'thực phẩm');
      expect(ww.macroProtein, c.food, reason: 'đạm');
      expect(ww.supplementSource, c.supplement, reason: 'bổ sung');
      expect(ww.macroCarb, c.supplement, reason: 'carb');
      expect(ww.macroFat, c.energy, reason: 'béo');
      expect(ww.energy.color, c.energy, reason: 'năng lượng');
      expect(ww.water.color, c.water, reason: 'nước');
      expect(ww.exercise.color, c.exercise, reason: 'tập luyện');
      expect(ww.warning, c.warning, reason: 'chú ý (chữ)');

      final tones = {
        'thương hiệu': ds.brand,
        'bổ sung': ds.series2,
        'năng lượng': ds.series3,
        'nước': ds.series4,
        'tập luyện': ds.series5,
        'trong khoảng': ds.positive,
        'chú ý': ds.warning,
        'nguy hiểm': ds.danger,
      };
      // Chữ đạt 4,5:1 trên nền màn, nền thẻ, nền nổi, nền xen kẽ; đồ họa 3:1 trên nền thẻ và rãnh.
      for (final bg in [ds.canvas, ds.card, ds.raised, ds.stripe]) {
        for (final (name, color) in [
          ('chữ chính', cs.onSurface),
          ('chữ phụ', cs.onSurfaceVariant),
          ('tiêu đề nhóm', ds.sectionTitle),
          for (final MapEntry(:key, :value) in tones.entries) ('$key (chữ)', value.text),
        ]) {
          expect(contrastRatio(color, bg), greaterThanOrEqualTo(4.5), reason: '$name trên $bg');
        }
      }
      // Nhãn ngắn, mảnh 13 sp ("µg", "IU" ở nút chọn): khử răng cưa làm nét chữ chỉ còn khoảng 90% màu; vẫn phải đạt 4,5:1.
      // Nút chọn đặt chữ phụ trên rãnh; màu đạt sát ngưỡng thì phần kiểm trợ năng trên Linux đo hỏng (CI, 10/12/2026).
      for (final bg in [ds.canvas, ds.card, ds.raised, ds.track, ds.stripe]) {
        final thin = Color.lerp(bg, ds.textSecondary, 0.9)!;
        expect(contrastRatio(thin, bg), greaterThanOrEqualTo(4.5), reason: 'chữ phụ mảnh trên $bg');
      }
      for (final MapEntry(:key, :value) in tones.entries) {
        if (value == ds.warning) continue;
        expect(contrastRatio(value.color, ds.card), greaterThanOrEqualTo(3), reason: '$key (hình) trên nền thẻ');
        expect(contrastRatio(value.color, ds.track), greaterThanOrEqualTo(3), reason: '$key (hình) trên rãnh');
        expect(contrastRatio(value.onContainer, value.container), greaterThanOrEqualTo(4.5), reason: '$key nền nhạt');
        expect(contrastRatio(value.onColor, value.text), greaterThanOrEqualTo(4.5), reason: '$key nền đặc');
      }
      // Ô rỗng, phần chưa đạt của thanh: viền thấy được trên nền thẻ, nền xen kẽ và nền dòng đang mở (02/01/2027).
      for (final bg in [ds.card, ds.stripe, ds.selected]) {
        final line = Color.alphaBlend(ds.trackOutline, bg);
        expect(contrastRatio(line, bg), greaterThanOrEqualTo(1.8), reason: 'viền phần chưa đạt trên $bg');
      }
      // Chú ý: hình nhỏ (chấm, mũi tên) dùng tông chữ vì tông hình hổ phách chỉ 3:1 trên nền trắng.
      expect(contrastRatio(ds.warning.text, ds.track), greaterThanOrEqualTo(3));
      expect(contrastRatio(ds.warning.onContainer, ds.warning.container), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(ds.warning.onColor, ds.warning.text), greaterThanOrEqualTo(4.5));
      // Số vượt (đỏ) trên nền chú ý: thẻ cảnh báo hiện nay.
      expect(contrastRatio(cs.error, ww.warningContainer), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(cs.onSecondaryContainer, cs.secondaryContainer), greaterThanOrEqualTo(4.5), reason: 'chọn');
      expect(contrastRatio(cs.onSurfaceVariant, cs.surfaceContainerHighest), greaterThanOrEqualTo(4.5), reason: 'rãnh');
      expect(contrastRatio(cs.onInverseSurface, cs.inverseSurface), greaterThanOrEqualTo(4.5), reason: 'thông báo');
      expect(contrastRatio(cs.inversePrimary, cs.inverseSurface), greaterThanOrEqualTo(4.5), reason: 'nút thông báo');
      expect(contrastRatio(cs.onPrimary, cs.primary), greaterThanOrEqualTo(4.5), reason: 'nút chính');
      expect(contrastRatio(cs.outline, ds.card), greaterThanOrEqualTo(3), reason: 'viền ô nhập');
    });
  }

  test('theme dùng phông BeVietnamPro', () {
    expect(buildWholeWellTheme(Brightness.light).textTheme.bodyMedium?.fontFamily, 'BeVietnamPro');
  });
}
