/// ViewModel của bảng "Giọng đọc tên" (đặc tả doc-to-nhac-uong): chọn tiếng đọc tên một sản phẩm, nghe thử, lưu.
library;

import 'package:app_core/app_core.dart';
import 'package:journal_db/models.dart';

import '../../../data/repositories/supplement_repository.dart';
import '../../../data/services/speech_output_service.dart';
import '../../../domain/reminder_speech.dart';
import '../../common/view_models/speech_preview_view_model.dart';

class SpeechLangViewModel extends SpeechPreviewViewModel {
  SpeechLangViewModel({
    required this.product,
    required SupplementRepository supplements,
    required SpeechOutputService speech,
  }) : _choice = product.speechLang,
       super(speech) {
    save = Command0(() => supplements.setSpeechLang(product.id, _choice));
    refresh().ignore();
  }

  final Product product;
  late final Command0<void> save;
  NameLanguage? _choice;

  /// Tiếng đang chọn; null là tự động.
  NameLanguage? get choice => _choice;

  /// Máy có giọng [lang] (chưa hỏi xong thì coi là có, để dòng không mờ rồi sáng).
  bool isAvailable(NameLanguage lang) => languages?.contains(lang.name) ?? true;

  bool get hasMissing => NameLanguage.values.any((l) => !isAvailable(l));

  /// Tên đang đọc bằng những tiếng nào khi để tự động, tính cả tiếng máy thiếu giọng.
  List<String> get autoLanguages {
    final available = languages;
    final wanted = detectedLanguages(product.name);
    return available == null ? wanted : {for (final l in wanted) spokenLanguage(l, available)}.toList();
  }

  void choose(NameLanguage? lang) {
    if (lang == _choice) return;
    _choice = lang;
    notifyListeners();
  }

  /// Đọc tên bằng tiếng đang chọn.
  Future<bool> playName() => play(nameSpeech(product.name, language: _choice));

  @override
  void dispose() {
    save.dispose();
    super.dispose();
  }
}
