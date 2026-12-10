// Test kiểm toán luật phụ thuộc (docs/refactor-plan.md, mục 3.3 và 3.6).
//
// Mỗi danh sách vi phạm **chỉ được giảm**: thêm vi phạm mới thì test hỏng; sửa xong một tệp mà
// chưa xóa nó khỏi danh sách thì test cũng hỏng, để danh sách luôn đúng với code.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'helpers/a11y_exceptions.dart';

/// Tệp UI còn cần thứ ngoài model của `journal_db` (đã hết từ PR 6.2; giữ để danh sách chỉ giảm).
const _uiFullJournalDbAllowed = <String>{};

/// Tệp UI còn gọi thẳng plugin nền tảng (đã hết từ PR 4b-2; giữ để danh sách chỉ giảm).
const _uiPlatformAllowed = <String>{};

/// Tệp UI còn chuỗi tiếng Việt viết cứng: giá trị ghi vào CSDL, không phải chữ trên giao diện (PR 6.9d).
const _uiHardcodedTextAllowed = <String>{
  'lib/ui/food/view_models/label_food_view_model.dart', // đơn vị khẩu phần trên nhãn, lưu cùng món
  'lib/ui/supplements/view_models/supplement_dose_view_model.dart', // tên mặc định của lần uống, lưu vào nhật ký
};

/// Tính năng ghép các tab của màn chính: được dùng màn và ViewModel của các tab (phạm vi ngoại lệ thống nhất theo rà
/// soát logic 03/12/2026, mục 8).
const _tabHost = 'home';
const _tabFeatures = {'today', 'diary', 'supplements', 'me'};

/// Thư mục dùng chung trong lib/ui, không phải tính năng.
const _uiShared = {'core', 'common', 'design_system'};

/// Cạnh phụ thuộc chéo giữa tính năng còn lại (lập 03/12/2026, rà soát logic mục 8). Chỉ được giảm: chuyển điều hướng
/// về routing hoặc đưa phần dùng chung về ui/common, ui/core.
const _crossFeatureAllowed = <String>{
  'lib/ui/diary/view_models/diary_view_model.dart -> lib/ui/food/view_models/edit_food_view_model.dart',
  'lib/ui/diary/widgets/diary_entry_tile.dart -> lib/ui/food/widgets/edit_food_screen.dart',
  'lib/ui/supplements/view_models/product_detail_view_model.dart -> lib/ui/schedule/view_models/edit_schedule_view_model.dart',
  'lib/ui/supplements/widgets/product_detail_screen.dart -> lib/ui/schedule/widgets/edit_schedule_screen.dart',
  'lib/ui/today/view_models/today_view_model.dart -> lib/ui/schedule/view_models/scheduled_dose_actions.dart',
  'lib/ui/today/widgets/next_dose_card.dart -> lib/ui/schedule/widgets/scheduled_dose_flow.dart',
};

final _importOrExport = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);

/// Đích của một import trong [from] (tương đối hay `package:wholewell/`), dạng `lib/...`; null khi ngoài app.
String? _importTarget(String from, String uri) {
  if (uri.startsWith('package:wholewell/')) return 'lib/${uri.substring('package:wholewell/'.length)}';
  if (uri.contains(':')) return null;
  final parts = from.split('/')..removeLast();
  for (final seg in uri.split('/')) {
    if (seg == '..') {
      parts.removeLast();
    } else if (seg != '.') {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

/// Tính năng của tệp `lib/ui/<tính năng>/...`; null với thư mục dùng chung và tệp nằm thẳng trong lib/ui.
String? _featureOf(String path) {
  final p = path.split('/');
  if (p.length < 4 || p[0] != 'lib' || p[1] != 'ui' || _uiShared.contains(p[2])) return null;
  return p[2];
}

/// Trần của `maxA11yExceptions` lúc lập danh sách (29/11/2026). Chỉ được giảm.
const _a11yCeiling = 4;

final _journalDbFull = RegExp(
  r'''^\s*(import|export)\s+['"]package:journal_db/journal_db\.dart['"]''',
  multiLine: true,
);
final _platformImport = RegExp(
  r'''^\s*import\s+['"]package:(mobile_scanner|google_mlkit_[a-z_]+|image_picker)/''',
  multiLine: true,
);
final _channel = RegExp(r'\b(MethodChannel|EventChannel|BasicMessageChannel)\b');

Iterable<File> _dartFiles(String dir) =>
    Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));

String _rel(File f) => f.path.replaceAll(r'\', '/').replaceFirst(RegExp(r'^\./'), '');

Set<String> _violations(String dir, bool Function(String source) violates) => {
  for (final f in _dartFiles(dir))
    if (violates(f.readAsStringSync())) _rel(f),
};

void _expectOnlyShrinks(Set<String> actual, Set<String> allowed, String rule) {
  final added = actual.difference(allowed);
  final fixed = allowed.difference(actual);
  expect(added, isEmpty, reason: 'Vi phạm mới ($rule): $added');
  expect(fixed, isEmpty, reason: 'Đã hết vi phạm ($rule), xóa khỏi danh sách: $fixed');
}

void main() {
  test('UI chỉ import package:journal_db/models.dart, trừ danh sách vi phạm', () {
    _expectOnlyShrinks(
      _violations('lib/ui', _journalDbFull.hasMatch),
      _uiFullJournalDbAllowed,
      'UI import journal_db.dart',
    );
  });

  test('UI không gọi thẳng plugin nền tảng hay channel, trừ danh sách vi phạm', () {
    _expectOnlyShrinks(
      _violations('lib/ui', (s) => _platformImport.hasMatch(s) || _channel.hasMatch(s)),
      _uiPlatformAllowed,
      'UI gọi plugin nền tảng',
    );
  });

  test('widget không import data/ (service, repository): đi qua state/ViewModel', () {
    final offenders = _violations(
      'lib/ui',
      (s) => RegExp(r'''^\s*import\s+['"]([./]*|package:wholewell/)data/''', multiLine: true).hasMatch(s),
    ).where((f) => !f.contains('/view_models/'));
    expect(offenders, isEmpty);
  });

  test('ViewModel chỉ dùng foundation: không import material_ui, widgets, journal_db.dart, provider', () {
    // refactor-plan 3.3: ViewModel nhận repository trừu tượng và use case qua constructor.
    final banned = RegExp(
      r'''^\s*import\s+['"]package:(material_ui/|flutter/(material|widgets|cupertino)\.dart|journal_db/journal_db\.dart|provider/)''',
      multiLine: true,
    );
    final vms = _dartFiles('lib/ui').where((f) => _rel(f).contains('/view_models/')).toList();
    expect(vms, isNotEmpty);
    expect([
      for (final f in vms)
        if (banned.hasMatch(f.readAsStringSync())) _rel(f),
    ], isEmpty);
  });

  test('chỉ routing/ đọc ViewModel từ provider: thư mục tính năng mới không import provider', () {
    final offenders = [
      for (final f in _dartFiles('lib/ui'))
        if (RegExp(r'^lib/ui/[a-z_]+/(widgets|view_models)/').hasMatch(_rel(f)) &&
            RegExp(r'''^\s*import\s+['"]package:provider/''', multiLine: true).hasMatch(f.readAsStringSync()))
          _rel(f),
    ];
    expect(offenders, isEmpty);
  });

  test('provider chỉ để lắp phụ thuộc: không ChangeNotifierProvider.value, context.watch, Consumer, Selector', () {
    // refactor-plan 3.2, ADR 0003: ViewModel tạo bằng ChangeNotifierProvider(create:) để provider tự hủy; widget nghe
    // ViewModel bằng ListenableBuilder.
    final banned = RegExp(r'\bChangeNotifierProvider(<[^>]*>)?\.value\b|\bcontext\.watch\b|\b(Consumer|Selector)\d?<');
    String code(String s) => s.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');
    expect(_violations('lib', (s) => banned.hasMatch(code(s))), isEmpty);
  });

  test('không re-export journal_db.dart để lách luật', () {
    final reexports = {
      for (final dir in ['lib', '../packages/food_library/lib', '../packages/dsld_library/lib'])
        for (final f in _dartFiles(dir))
          if (RegExp(r'''^\s*export\s+['"]package:journal_db/''', multiLine: true).hasMatch(f.readAsStringSync()))
            _rel(f),
    };
    expect(reexports, isEmpty);
  });

  test('chỉ test/helpers/pump_app.dart dựng AppBootstrap (testApp, testAppWithOpener)', () {
    final offenders = {
      for (final f in _dartFiles('test'))
        if (!_rel(f).endsWith('test/helpers/pump_app.dart') && !_rel(f).endsWith('test/architecture_rules_test.dart'))
          if (RegExp(r'\bAppBootstrap(\.withJournal)?\(').hasMatch(f.readAsStringSync())) _rel(f),
    };
    expect(offenders, isEmpty, reason: 'Dùng testApp / testAppWithOpener / pumpApp trong test/helpers/pump_app.dart');
  });

  test(
    'AppCoordinator không import giao diện (material_ui, lib/ui); mở màn, bảng qua lib/routing (rà soát 08/12, mục 8)',
    () {
      final text = File('lib/config/app_coordinator.dart').readAsStringSync();
      final imports = RegExp(r'''^import\s+'([^']+)';''', multiLine: true).allMatches(text).map((m) => m[1]!).toList();
      // `ui/labels.dart` (chữ dùng chung, không widget) được; tính năng `ui/<tên>/` thì không.
      expect(imports.where((i) => i.contains('material_ui') || RegExp(r'/ui/[a-z_]+/').hasMatch(i)), isEmpty);
    },
  );

  test('chỉ config/bootstrap.dart tạo kết nối CSDL và phiên (gốc lắp ghép duy nhất)', () {
    final created = RegExp(
      r'(=>?|return|\()\s*(DriftJournalDbService|MemoryJournalDbService|JournalSessionRepository)\(',
    );
    final offenders = {
      for (final f in _dartFiles('lib'))
        if (!_rel(f).endsWith('lib/config/bootstrap.dart') && created.hasMatch(f.readAsStringSync())) _rel(f),
    };
    expect(offenders, isEmpty);
    expect(Directory('lib/state').existsSync(), isFalse, reason: 'AppState và controller cũ đã xóa ở PR 6.9c');
  });

  test('chữ trên giao diện lấy từ ARB: lib/ui không có chuỗi tiếng Việt viết cứng, trừ danh sách', () {
    // Chuỗi có chữ tiếng Việt có dấu, trên một dòng không phải chú thích. Văn bản chính sách quyền riêng tư (chuỗi
    // nhiều dòng) không thuộc phạm vi này.
    final literal = RegExp(r"'[^'\n]*[À-ỹ][^'\n]*'");
    final found = <String>{};
    for (final f in _dartFiles('lib/ui')) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i].trimLeft();
        if (l.startsWith('//')) continue;
        if (literal.hasMatch(l)) found.add(_rel(f));
      }
    }
    _expectOnlyShrinks(found, _uiHardcodedTextAllowed, 'chuỗi tiếng Việt viết cứng trong lib/ui');
  });

  test('thời gian chỉ lấy từ clock.now(), không DateTime.now/DateTime.timestamp, không tear-off clock.now', () {
    // refactor-plan 3.1: fake_async và testWidgets làm giả clock.now(); DateTime.now() vẫn là giờ thật nên
    // hai đồng hồ lệch nhau trong test. Tear-off `clock.now` giữ đồng hồ của lúc tạo đối tượng.
    final banned = [RegExp(r'DateTime\.now\b'), RegExp(r'DateTime\.timestamp\b'), RegExp(r'\bclock\.now\b(?!\s*\()')];
    final dirs = [
      'lib',
      'test',
      for (final d in Directory('../packages').listSync().whereType<Directory>())
        if (Directory('${d.path}/lib').existsSync()) '${d.path}/lib',
    ];
    final offenders = <String>[];
    for (final dir in dirs) {
      for (final f in _dartFiles(dir)) {
        if (_rel(f).endsWith('architecture_rules_test.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (banned.any((r) => r.hasMatch(lines[i]))) offenders.add('${_rel(f)}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'Dùng clock.now() (package:clock); giá trị mặc định viết () => clock.now()');
  });

  test('danh sách ngoại lệ trợ năng chỉ được giảm', () {
    final total = a11yExceptions.values.fold<int>(0, (n, s) => n + s.length);
    expect(total, maxA11yExceptions, reason: 'maxA11yExceptions phải bằng số cặp (màn, hướng dẫn) đang miễn');
    expect(maxA11yExceptions, lessThanOrEqualTo(_a11yCeiling));
    for (final entry in a11yExceptions.entries) {
      expect(entry.value, isNotEmpty, reason: 'Xóa dòng rỗng ${entry.key}');
    }
  });

  test('tính năng không import tính năng khác (cả đường tương đối và package:wholewell/), trừ Home ghép tab', () {
    final edges = <String>{};
    for (final f in _dartFiles('lib/ui')) {
      final from = _rel(f);
      final feature = _featureOf(from);
      if (feature == null) continue;
      for (final m in _importOrExport.allMatches(f.readAsStringSync())) {
        final to = _importTarget(from, m.group(1)!);
        final target = to == null ? null : _featureOf(to);
        if (target == null || target == feature) continue;
        if (feature == _tabHost && _tabFeatures.contains(target)) continue;
        edges.add('$from -> $to');
      }
    }
    _expectOnlyShrinks(edges, _crossFeatureAllowed, 'tính năng import tính năng khác');
  });

  test('luật phụ thuộc tính năng nhận cả đường package:wholewell/ và export', () {
    expect(_importTarget('lib/ui/diary/widgets/x.dart', '../../food/widgets/y.dart'), 'lib/ui/food/widgets/y.dart');
    expect(_importTarget('lib/ui/diary/widgets/x.dart', 'package:wholewell/ui/food/y.dart'), 'lib/ui/food/y.dart');
    expect(_importTarget('lib/ui/diary/widgets/x.dart', 'package:material_ui/material_ui.dart'), isNull);
    expect(_featureOf('lib/ui/common/x.dart'), isNull);
    expect(_featureOf('lib/ui/labels.dart'), isNull);
    expect(_importOrExport.firstMatch("export '../../food/y.dart';")?.group(1), '../../food/y.dart');
  });

  group('giao diện theo thiết kế dai-tu-giao-dien (trước đó ui-dong-bo)', () {
    final uiDirs = ['lib', '../packages/design_system/lib'];

    test('không dùng thành phần ngoài Material 3 hoặc đã thay', () {
      // Thay bằng: Card, DropdownMenu (DsDropdown), FilterChip hay SegmentedButton, chọn ngày toàn màn hình (pickDate),
      // vòng quay sau 200 ms (DelayedProgress), biểu tượng Material Symbols.
      final banned = RegExp(
        r'\b(SurfaceCard|DropdownButtonFormField|ChoiceChip|showDatePicker|LoadingSkeletonBox|LucideIcons)\b',
      );
      final offenders = {
        for (final dir in uiDirs)
          for (final f in _dartFiles(dir))
            if (banned.hasMatch(_code(f.readAsStringSync()))) _rel(f),
      };
      expect(offenders, isEmpty);
      for (final pubspec in ['pubspec.yaml', '../packages/design_system/pubspec.yaml']) {
        expect(File(pubspec).readAsStringSync(), isNot(contains('lucide_icons')), reason: pubspec);
      }
    });

    test('hộp thoại chỉ dùng nút chữ: không FilledButton trong AlertDialog', () {
      final offenders = <String>[];
      for (final dir in uiDirs) {
        for (final f in _dartFiles(dir)) {
          final code = _code(f.readAsStringSync());
          for (final m in RegExp(r'\bAlertDialog\(').allMatches(code)) {
            final call = code.substring(m.start, _closingParen(code, m.end - 1) + 1);
            if (call.contains('FilledButton')) offenders.add(_rel(f));
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('màn không đặt cỡ chữ: kiểu chữ lấy từ thang chữ của design_system', () {
      final offenders = _violations('lib/ui', (s) => RegExp(r'\bfontSize\s*:').hasMatch(_code(s)));
      expect(offenders, isEmpty);
    });

    test('khoảng cách dùng AppSpacing: số viết tay trong EdgeInsets, SizedBox chỉ được giảm', () {
      final found = <String, int>{};
      for (final f in _dartFiles('lib/ui')) {
        final n = _numericSpacing(_code(f.readAsStringSync()));
        if (n > 0) found[_rel(f)] = n;
      }
      // Còn lại là kích thước (biểu đồ, hình logo), không phải khoảng cách.
      expect(found, const {
        'lib/ui/nutrient/widgets/nutrient_detail_screen.dart': 1,
        'lib/ui/onboarding/widgets/welcome_view.dart': 1,
      });
    });

    test('màn chỉ ghép thành phần dùng chung: chỗ tự dựng thành phần, màu, độ đậm, bo góc chỉ được giảm', () {
      // Thiết kế dai-tu-giao-dien, quyết định 6: màn trong lib/ui/<tính năng>/ dùng GroupCard, ListRow, AppCard,
      // PillSegmented, PillChip, hộp thoại và bảng đáy dùng chung; màu, độ đậm, bo góc lấy từ theme và token. Mỗi PR màn
      // hình (PR 4a–4d) xóa phần của mình; xong thì danh sách rỗng.
      final found = <String, int>{};
      for (final f in _dartFiles('lib/ui')) {
        final path = _rel(f);
        final parts = path.split('/');
        if (parts.length >= 4 && _uiShared.contains(parts[2])) continue;
        final n = _rawComponents(_code(f.readAsStringSync()));
        if (n > 0) found[path] = n;
      }
      expect(found, _rawComponentAllowance);
    });

    test('đếm chỗ tự dựng thành phần nhận đúng lời gọi', () {
      expect(_rawComponents('ListTile(title: x)'), 1);
      expect(_rawComponents('SegmentedButton<bool>(segments: s)'), 1);
      expect(_rawComponents('Card.outlined(child: x); Card(child: y)'), 2);
      expect(_rawComponents('VerticalDivider(); AppCard(child: x); GroupCard(children: c); PillChip(label: l)'), 0);
      expect(_rawComponents('TextStyle(fontWeight: FontWeight.w500, color: Colors.red)'), 2);
      expect(_rawComponents('BorderRadius.circular(8); const Color(0xFF000000)'), 2);
      expect(_rawComponents('showDialog<void>(context: c); showModalBottomSheet(context: c)'), 2);
    });

    test('đếm khoảng cách viết tay nhận đúng lời gọi', () {
      expect(_numericSpacing('SizedBox(height: 8)'), 1);
      expect(_numericSpacing('EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 12)'), 1);
      expect(_numericSpacing('EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 0)'), 0);
      expect(_numericSpacing('SizedBox(width: double.infinity, child: Text("(2)"))'), 0);
      expect(_numericSpacing('SizedBox.square(dimension: 18, child: x)'), 1);
    });
  });
}

/// Mã nguồn bỏ các dòng chú thích.
String _code(String s) => s.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

/// Vị trí dấu ")" đóng của dấu "(" tại [open]; bỏ qua ngoặc nằm trong chuỗi.
int _closingParen(String s, int open) {
  var depth = 0;
  for (var i = open; i < s.length; i++) {
    final c = s[i];
    if (c == "'" || c == '"') {
      i++;
      while (i < s.length && s[i] != c) {
        if (s[i] == r'\') i++;
        i++;
      }
    } else if (c == '(') {
      depth++;
    } else if (c == ')') {
      if (--depth == 0) return i;
    }
  }
  return s.length - 1;
}

/// Số lời gọi `EdgeInsets…(…)`, `SizedBox…(…)` có khoảng cách là số khác 0 viết tay.
int _numericSpacing(String code) {
  var n = 0;
  final number = RegExp(r'^-?\d+(\.\d+)?$');
  bool literal(String value) => number.hasMatch(value) && double.parse(value) != 0;
  for (final m in RegExp(r'\b(EdgeInsets(?:Directional)?\.\w+|SizedBox(?:\.\w+)?)\(').allMatches(code)) {
    final close = _closingParen(code, m.end - 1);
    final args = _topLevelArgs(code.substring(m.end, close));
    final spacing = m.group(1)!.startsWith('SizedBox')
        ? [
            for (final a in args)
              if (RegExp(r'^(height|width|dimension)\s*:').hasMatch(a)) a.split(':').last.trim(),
          ]
        : [for (final a in args) a.split(':').last.trim()];
    if (spacing.any(literal)) n++;
  }
  return n;
}

/// Tách đối số ở cấp ngoài cùng.
List<String> _topLevelArgs(String s) {
  final args = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if ('([{'.contains(c)) {
      depth++;
    } else if (')]}'.contains(c)) {
      depth--;
    } else if (c == ',' && depth == 0) {
      args.add(s.substring(start, i).trim());
      start = i + 1;
    }
  }
  args.add(s.substring(start).trim());
  return [
    for (final a in args)
      if (a.isNotEmpty) a,
  ];
}

/// Chỗ tự dựng thành phần trong màn (thiết kế dai-tu-giao-dien, quyết định 6): dòng, thẻ, vạch chia, nút chọn, thẻ lọc,
/// hộp thoại, bảng đáy của Flutter; màu, độ đậm, bo góc viết tay.
final _rawComponentPatterns = [
  RegExp(
    r'\b(?:ListTile|SwitchListTile|CheckboxListTile|RadioListTile|Divider|SegmentedButton|FilterChip|ChoiceChip|'
    r'AlertDialog)\s*(?:<[^>()]*>)?\s*\(',
  ),
  RegExp(r'\bCard(?:\.\w+)?\s*\('),
  RegExp(r'\bshowDialog\b'),
  RegExp(r'\bshowModalBottomSheet\b'),
  RegExp(r'\bfontWeight\s*:'),
  RegExp(r'\bColor\(0x'),
  RegExp(r'\bColors\.'),
  RegExp(r'\bBorderRadius\.circular\('),
];

int _rawComponents(String code) => _rawComponentPatterns.fold(0, (n, r) => n + r.allMatches(code).length);

/// Số chỗ tự dựng thành phần còn lại mỗi tệp (đếm ngày 10/12/2026). Chỉ được giảm.
const _rawComponentAllowance = <String, int>{
  'lib/ui/backup/widgets/backup_restore_screen.dart': 2,
  'lib/ui/backup/widgets/backup_secret_dialog.dart': 4,
  'lib/ui/backup/widgets/drive_consent_screen.dart': 1,
  'lib/ui/backup/widgets/restore_drive_backup_screen.dart': 1,
  'lib/ui/body_metrics_fields.dart': 2,
  'lib/ui/diary/widgets/diary_day_screen.dart': 1,
  'lib/ui/diary/widgets/diary_screen.dart': 1,
  'lib/ui/food/widgets/add_food_screen.dart': 6,
  'lib/ui/food/widgets/food_portion_screen.dart': 1,
  'lib/ui/food/widgets/label_food_screen.dart': 3,
  'lib/ui/food/widgets/quantity_stepper.dart': 2,
  'lib/ui/home/widgets/home_screen.dart': 2,
  'lib/ui/log/widgets/water_log_screen.dart': 1,
  'lib/ui/log/widgets/workout_log_screen.dart': 3,
  'lib/ui/me/widgets/day_times_screen.dart': 1,
  'lib/ui/me/widgets/display_settings_screen.dart': 6,
  'lib/ui/me/widgets/me_screen.dart': 4,
  'lib/ui/me/widgets/notification_settings_screen.dart': 4,
  'lib/ui/me/widgets/privacy_screen.dart': 4,
  'lib/ui/me/widgets/sources_screen.dart': 2,
  'lib/ui/me/widgets/wipe_data_dialog.dart': 1,
  'lib/ui/nutrient/widgets/nutrient_detail_screen.dart': 9,
  'lib/ui/onboarding/widgets/consent_view.dart': 3,
  'lib/ui/onboarding/widgets/welcome_view.dart': 2,
  'lib/ui/schedule/widgets/edit_schedule_screen.dart': 3,
  'lib/ui/schedule/widgets/reminder_confirm_sheet.dart': 2,
  'lib/ui/schedule/widgets/repeat_section.dart': 2,
  'lib/ui/schedule/widgets/schedule_set_dialog.dart': 3,
  'lib/ui/schedule/widgets/time_slot_screen.dart': 2,
  'lib/ui/schedule/widgets/timetable_screen.dart': 7,
  'lib/ui/schedule/widgets/today_doses_screen.dart': 3,
  'lib/ui/supplements/widgets/brand_suggest_field.dart': 2,
  'lib/ui/supplements/widgets/dsld_search_results.dart': 2,
  'lib/ui/supplements/widgets/product_boxes_screen.dart': 1,
  'lib/ui/supplements/widgets/product_detail_screen.dart': 11,
  'lib/ui/supplements/widgets/scan_product_screen.dart': 11,
  'lib/ui/supplements/widgets/supplement_dose_screen.dart': 11,
  'lib/ui/supplements/widgets/supplements_screen.dart': 8,
  'lib/ui/today/widgets/energy_macro_card.dart': 2,
  'lib/ui/today/widgets/macro_table.dart': 2,
  'lib/ui/today/widgets/next_dose_card.dart': 4,
  'lib/ui/today/widgets/nutrient_group_list.dart': 2,
  'lib/ui/today/widgets/nutrient_section.dart': 2,
  'lib/ui/today/widgets/reminder_cards.dart': 2,
  'lib/ui/today/widgets/today_alerts_sheet.dart': 3,
  'lib/ui/today/widgets/warnings_box.dart': 3,
  'lib/ui/today/widgets/water_card.dart': 1,
};
