// Tạo khung một tính năng theo kiến trúc của app (refactor-plan PR 8, docs/architecture.md):
// repository trừu tượng + bản giả, ViewModel (`ChangeNotifier`, `Command`, `Result`), màn (`ListenableBuilder`), test,
// chuỗi ARB. Không ghi đè tệp đã có.
//
// Cách dùng (từ gốc repo):
//   dart run tools/new_feature.dart <thư_mục_tính_năng> <TênPascal> [--root <gốc repo>]
// Ví dụ:
//   dart run tools/new_feature.dart water_goal WaterGoal
//
// Sau đó: viết bản thật của repository và lắp vào `AppBootstrap`, thêm route, chạy `flutter gen-l10n` (script in ra
// các bước).
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final rest = [...args];
  var root = '.';
  final i = rest.indexOf('--root');
  if (i >= 0) {
    if (i + 1 >= rest.length) _fail('Thiếu đường dẫn sau --root.');
    root = rest[i + 1];
    rest.removeRange(i, i + 2);
  }
  if (rest.length != 2) {
    _fail('Cách dùng: dart run tools/new_feature.dart <thư_mục_tính_năng> <TênPascal> [--root <gốc repo>]');
  }
  final feature = rest[0];
  final name = rest[1];
  if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(feature)) {
    _fail('Thư mục tính năng phải viết thường, nối bằng gạch dưới (vd. water_goal): "$feature".');
  }
  if (!RegExp(r'^[A-Z][A-Za-z0-9]*$').hasMatch(name)) {
    _fail('Tên phải viết kiểu PascalCase (vd. WaterGoal): "$name".');
  }
  final plan = FeaturePlan(root: root, feature: feature, name: name);
  final written = plan.write();
  stdout.writeln('Đã tạo:');
  for (final p in written) {
    stdout.writeln('  $p');
  }
  stdout.writeln(plan.nextSteps());
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(64);
}

/// Các tệp của một tính năng mới. Tách khỏi `main` để test gọi trực tiếp.
class FeaturePlan {
  FeaturePlan({required this.root, required this.feature, required this.name});

  final String root;

  /// Thư mục trong `app/lib/ui/` (snake_case).
  final String feature;

  /// Tên lớp gốc (PascalCase): `XRepository`, `XViewModel`, `XScreen`.
  final String name;

  String get snake => name.replaceAllMapped(RegExp('(?<=[a-z0-9])([A-Z])'), (m) => '_${m[1]}').toLowerCase();
  String get camel => name[0].toLowerCase() + name.substring(1);

  String get repositoryPath => 'app/lib/data/repositories/${snake}_repository.dart';
  String get fakePath => 'app/testing/fakes/fake_${snake}_repository.dart';
  String get viewModelPath => 'app/lib/ui/$feature/view_models/${snake}_view_model.dart';
  String get screenPath => 'app/lib/ui/$feature/widgets/${snake}_screen.dart';
  String get testPath => 'app/test/ui/$feature/${snake}_test.dart';
  String get arbPath => 'app/lib/l10n/app_vi.arb';

  Map<String, String> get files => {
    repositoryPath: _repository(),
    fakePath: _fake(),
    viewModelPath: _viewModel(),
    screenPath: _screen(),
    testPath: _test(),
  };

  /// Chuỗi ARB mới (khóa → chữ, mô tả).
  Map<String, (String, String)> get strings => {
    '${camel}Title': ('Tiêu đề màn $name', 'Màn $name: tiêu đề (sửa lại chữ theo thiết kế đã duyệt).'),
    '${camel}LoadFailed': ('Chưa đọc được dữ liệu.', 'Màn $name: đọc dữ liệu lỗi.'),
    '${camel}Empty': ('Chưa có dữ liệu.', 'Màn $name: chưa có dữ liệu.'),
  };

  /// Ghi các tệp và thêm chuỗi ARB; dừng trước khi ghi nếu có tệp hoặc khóa ARB đã tồn tại.
  List<String> write() {
    final existing = [
      for (final p in files.keys)
        if (File(_abs(p)).existsSync()) p,
    ];
    if (existing.isNotEmpty) _fail('Đã có tệp, không ghi đè: ${existing.join(', ')}');
    final arbFile = File(_abs(arbPath));
    if (!arbFile.existsSync()) _fail('Không thấy $arbPath (chạy từ gốc repo hoặc dùng --root).');
    final arb = jsonDecode(arbFile.readAsStringSync()) as Map<String, dynamic>;
    final dupKeys = [
      for (final k in strings.keys)
        if (arb.containsKey(k)) k,
    ];
    if (dupKeys.isNotEmpty) _fail('Khóa ARB đã có: ${dupKeys.join(', ')}');

    for (final e in files.entries) {
      final f = File(_abs(e.key));
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(e.value);
    }
    for (final e in strings.entries) {
      arb[e.key] = e.value.$1;
      arb['@${e.key}'] = {'description': e.value.$2};
    }
    arbFile.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(arb)}\n');
    return [...files.keys, arbPath];
  }

  String nextSteps() =>
      '''
Việc còn lại:
  1. Đặc tả và thiết kế UX đã duyệt trước khi code tính năng (AGENTS.md, "Quy trình bắt buộc"); sửa chữ trong ARB theo
     thiết kế.
  2. Viết bản thật của ${name}Repository (cache theo bảng: xem `TableCache`, ADR 0015) và tạo nó trong
     app/lib/config/bootstrap.dart; gắn vào app/lib/config/dependencies.dart.
  3. Thêm route trong app/lib/routing/app_router.dart, tạo ViewModel bằng ChangeNotifierProvider(create:):
       ChangeNotifierProvider(
         create: (context) => ${name}ViewModel(repository: context.read<${name}Repository>()),
         builder: (context, _) => ${name}Screen(viewModel: context.read<${name}ViewModel>()),
       )
  4. Trong app/: flutter gen-l10n && dart format lib test testing
  5. flutter analyze && flutter test test/ui/$feature
''';

  String _abs(String p) => root == '.' ? p : '$root/$p';

  String _repository() =>
      '''
/// Dữ liệu của tính năng $name (viết lại: dữ liệu gì, đọc từ bảng nào, cache theo gì).
library;

import 'package:app_core/app_core.dart';

/// Dữ liệu màn $name đọc (model viết tay, không codegen: ADR 5).
class ${name}Data {
  const ${name}Data();
}

abstract interface class ${name}Repository {
  /// Đọc dữ liệu của màn.
  Future<Result<${name}Data>> load();
}
''';

  String _fake() =>
      '''
/// Bản giả của `${name}Repository` (refactor-plan 3.6): kết quả do test đặt.
library;

import 'package:app_core/app_core.dart';
import 'package:wholewell/data/repositories/${snake}_repository.dart';

class Fake${name}Repository implements ${name}Repository {
  /// Kết quả của lần đọc kế tiếp (mặc định: đọc được).
  Result<${name}Data> nextLoad = const Result.ok(${name}Data());

  /// Số lần đọc.
  int loads = 0;

  @override
  Future<Result<${name}Data>> load() async {
    loads++;
    return nextLoad;
  }
}
''';

  String _viewModel() =>
      '''
/// ViewModel của màn $name. Chỉ nhận repository trừu tượng và use case qua constructor; không import material_ui,
/// widgets, provider hay journal_db.dart (test kiểm toán app/test/architecture_rules_test.dart).
library;

import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';

import '../../../data/repositories/${snake}_repository.dart';

export '../../../data/repositories/${snake}_repository.dart' show ${name}Data;

class ${name}ViewModel extends ChangeNotifier {
  ${name}ViewModel({required ${name}Repository repository}) : _repository = repository {
    load = Command0(_repository.load)..addListener(notifyListeners);
    unawaited(load.execute());
  }

  final ${name}Repository _repository;

  /// Đọc dữ liệu (chạy ngay khi tạo; "Thử lại" gọi lại).
  late final Command0<${name}Data> load;

  /// Dữ liệu đã đọc; null khi đang đọc hoặc lỗi.
  ${name}Data? get data => switch (load.result) {
    Ok(:final value) => value,
    _ => null,
  };

  bool get loading => load.running;
  bool get failed => load.error;

  @override
  void dispose() {
    load
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
''';

  String _screen() =>
      '''
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../design_system/tokens.dart';
import '../view_models/${snake}_view_model.dart';

/// Màn $name. Nhận ViewModel qua constructor (route tạo bằng `ChangeNotifierProvider(create:)`), nghe bằng
/// `ListenableBuilder`; chữ lấy từ ARB.
class ${name}Screen extends StatelessWidget {
  const ${name}Screen({super.key, required this.viewModel});

  final ${name}ViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: DsAppBar(title: Text(l10n.${camel}Title)),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final vm = viewModel;
          if (vm.failed) {
            return ErrorState(
              message: l10n.${camel}LoadFailed,
              actionLabel: l10n.retryAction,
              onAction: vm.load.execute,
            );
          }
          if (vm.loading || vm.data == null) return const DelayedProgress();
          // Dựng nội dung theo thiết kế đã duyệt thay cho trạng thái trống này, ghép từ thành phần của design_system
          // (SectionHeader, GroupCard, ListRow, AppCard…).
          return EmptyState(message: l10n.${camel}Empty);
        },
      ),
    );
  }
}
''';

  String _test() =>
      '''
// Màn $name: ViewModel và màn, dùng bản giả repository.
import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholewell/ui/$feature/view_models/${snake}_view_model.dart';
import 'package:wholewell/ui/$feature/widgets/${snake}_screen.dart';

import '../../../testing/fakes/fake_${snake}_repository.dart';
import '../../helpers/pump_app.dart';

${name}ViewModel _vm(Fake${name}Repository repo) {
  final vm = ${name}ViewModel(repository: repo);
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  test('đọc dữ liệu khi tạo; lỗi thì báo, Thử lại đọc lại', () async {
    final repo = Fake${name}Repository()..nextLoad = const Result.error(StorageException('lỗi'));
    final vm = _vm(repo);
    await pumpEventQueue();
    expect((vm.failed, vm.data), (true, null));

    repo.nextLoad = const Result.ok(${name}Data());
    await vm.load.execute();
    expect((vm.failed, repo.loads), (false, 2));
    expect(vm.data, isNotNull);
  });

  testWidgets('màn: lỗi thì có Thử lại; đọc được thì hiện nội dung', (tester) async {
    final repo = Fake${name}Repository()..nextLoad = const Result.error(StorageException('lỗi'));
    final vm = _vm(repo);
    await pumpScreen(tester, ${name}Screen(viewModel: vm));
    expect(find.text('Chưa đọc được dữ liệu.'), findsOneWidget);

    repo.nextLoad = const Result.ok(${name}Data());
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có dữ liệu.'), findsOneWidget);
  });
}
''';
}
