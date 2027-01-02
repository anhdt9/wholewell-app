/// ViewModel của bảng "Cách đọc tên" (đặc tả doc-to-nhac-uong): tên ngắn và tiếng đọc tên một sản phẩm, nghe thử, lưu.
library;

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../data/services/speech_output_service.dart';
import '../../../domain/reminder_speech.dart';
import '../../common/view_models/speech_preview_view_model.dart';

/// Số ký tự tối đa của tên ngắn khi đọc.
const speechNameMaxLength = 60;

class SpeechLangViewModel extends SpeechPreviewViewModel {
  SpeechLangViewModel({
    required this.product,
    required SupplementRepository supplements,
    required SpeechOutputService speech,
  }) : _choice = product.speechLang,
       _name = product.speechName ?? '',
       super(speech) {
    save = Command0(() => supplements.setSpeech(product.id, lang: _choice, name: _shortName));
    refresh().ignore();
  }

  final Product product;
  late final Command0<void> save;
  NameLanguage? _choice;
  String _name;
  bool _nameError = false;

  /// Tiếng đang chọn; null là tự động.
  NameLanguage? get choice => _choice;

  /// Tên ngắn đang gõ; null khi ô trống.
  String? get _shortName => switch (_name.trim()) {
    '' => null,
    final name => name,
  };

  /// Chữ sẽ được đọc.
  String get _spokenName => _shortName ?? product.name;

  /// Tên ngắn không có chữ hay số nào, đã bấm Lưu hoặc đọc thử.
  bool get nameError => _nameError;

  bool get hasChanges => _choice != product.speechLang || _shortName != product.speechName;

  /// Gõ tiếp thì bỏ câu đang đọc thử (đọc theo chữ cũ).
  void setName(String value) {
    if (value == _name) return;
    _name = value;
    _nameError = false;
    stop().ignore();
    notifyListeners();
  }

  /// Chữ đang gõ đọc được; không thì báo lỗi ở ô.
  bool validateName() {
    final name = _shortName;
    final ok = name == null || isSpeakable(name);
    if (_nameError == ok) {
      _nameError = !ok;
      notifyListeners();
    }
    return ok;
  }

  /// Máy có giọng [lang] (chưa hỏi xong thì coi là có, để dòng không mờ rồi sáng).
  bool isAvailable(NameLanguage lang) => languages?.contains(lang.name) ?? true;

  bool get hasMissing => NameLanguage.values.any((l) => !isAvailable(l));

  /// Tên đang đọc bằng những tiếng nào khi để tự động, tính cả tiếng máy thiếu giọng.
  List<String> get autoLanguages {
    final available = languages;
    final wanted = detectedLanguages(_spokenName);
    return available == null ? wanted : {for (final l in wanted) spokenLanguage(l, available)}.toList();
  }

  void choose(NameLanguage? lang) {
    if (lang == _choice) return;
    _choice = lang;
    notifyListeners();
  }

  /// Đọc tên đang gõ (ô trống: tên sản phẩm) bằng tiếng đang chọn.
  Future<bool> playName() => play(nameSpeech(_spokenName, language: _choice));

  @override
  void dispose() {
    save.dispose();
    super.dispose();
  }
}
