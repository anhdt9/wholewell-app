/// Tách câu nhắc uống thành từng đoạn, mỗi đoạn một tiếng, để bộ đọc của máy phát âm đúng (đặc tả doc-to-nhac-uong).
/// Chỉ đổi chữ để đọc, không đổi tên đã lưu.
library;

import 'package:journal_db/models.dart' show CountUnit, NameLanguage;

/// Một đoạn đọc bằng một giọng: `lang` là mã ngôn ngữ (`vi`, `en`, `ja`…).
typedef SpeechPart = ({String lang, String text});

const _vi = 'vi';
const _en = 'en';

/// Các đoạn đọc tên [name]. [language]: tiếng người dùng chọn cho cả tên; null thì tự nhận từng từ. Tên không có chữ
/// hay số nào thì rỗng.
List<SpeechPart> nameSpeech(String name, {NameLanguage? language}) {
  final clean = name.replaceAll(_marks, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (!isSpeakable(clean)) return const [];
  if (language != null) return _part(language.name, clean);
  final words = clean.split(' ');
  final langs = _languages(words);
  final out = <SpeechPart>[];
  for (var i = 0; i < words.length;) {
    var j = i + 1;
    while (j < words.length && langs[j] == langs[i]) {
      j++;
    }
    out.addAll(_part(langs[i], words.sublist(i, j).join(' ')));
    i = j;
  }
  return out;
}

/// Có chữ hay số để đọc.
bool isSpeakable(String text) => text.contains(_letterOrDigit);

/// Tên đọc bằng những tiếng nào khi để tự nhận, theo thứ tự xuất hiện.
List<String> detectedLanguages(String name) => {for (final p in nameSpeech(name)) p.lang}.toList();

/// Tiếng thật sự dùng cho đoạn [lang] khi máy chỉ có giọng [available]: thiếu thì tiếng Anh, rồi tiếng Việt (cùng quy
/// tắc với `ReminderSpeech.usableLang` ở Android).
String spokenLanguage(String lang, Set<String> available) => available.contains(lang)
    ? lang
    : lang != _vi && available.contains(_en)
    ? _en
    : _vi;

/// Lượng đọc bằng tiếng Việt: "2 viên nang.", "Nửa viên.", "1 phẩy 5 viên.". [units] theo đơn vị đếm [unit] có tên
/// [unitLabel].
SpeechPart amountSpeech(double units, CountUnit unit, String unitLabel) {
  final name = switch (unit) {
    CountUnit.ml => 'mi li lít',
    CountUnit.g => 'gam',
    _ => unitLabel,
  };
  final number = units == 0.5
      ? 'Nửa'
      : units.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '').replaceAll('.', ' phẩy ');
  return (lang: _vi, text: '$number $name.');
}

List<SpeechPart> _part(String lang, String text) {
  final spoken = switch (lang) {
    _en => _english(text),
    _vi => _vietnamese(text),
    _ => text,
  }.replaceAll(RegExp(r'\s+'), ' ').replaceAll(' ,', ',').trim();
  return spoken.contains(_letterOrDigit) ? [(lang: lang, text: spoken)] : const [];
}

final _marks = RegExp('[®™©†‡*•·|]');
final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

// ---- Nhận ngôn ngữ từng từ ----

final _kana = RegExp(r'[\p{Script=Hiragana}\p{Script=Katakana}]', unicode: true);
final _hangul = RegExp(r'\p{Script=Hangul}', unicode: true);
final _han = RegExp(r'\p{Script=Han}', unicode: true);
final _cyrillic = RegExp(r'\p{Script=Cyrillic}', unicode: true);
final _thai = RegExp(r'\p{Script=Thai}', unicode: true);

/// Chữ chỉ tiếng Việt có: ă đ ơ ư, và các nguyên âm mang dấu hỏi, nặng, hoặc vừa mũ vừa thanh.
final _onlyVietnamese = RegExp('[ăđơưảạẻẹỉịỏọủụỷỵỹẽĩũấầẩẫậắằẳẵặếềểễệốồổỗộớờởỡợứừửữự]');

/// Chữ có dấu mà tiếng Việt dùng chung với tiếng khác (Pháp, Tây Ban Nha…).
final _sharedAccents = RegExp('[àáâãèéêìíòóôõùúý]');

/// Một âm tiết tiếng Việt viết đúng khuôn: phụ âm đầu, vần, phụ âm cuối.
final _syllable = RegExp(
  r'^(ngh|ng|nh|ch|gh|gi|kh|ph|qu|th|tr|[bcdghklmnprstvx])?[aeiouyàáâãèéêìíòóôõùúý]{1,3}(ng|nh|ch|[cmnpt])?$',
);

/// Tên chất viết kiểu Việt, không dấu.
const _vietnameseWords = {'canxi', 'kali', 'natri', 'magie', 'magiê', 'sêlen', 'phot', 'crom', 'mangan'};

/// Từ dùng ở cả hai tiếng: đọc theo tiếng của từ đứng cạnh.
final _neutral = RegExp(
  r'^([^\p{L}]*|[a-z]|[a-z]{1,2}\d{1,3}|vitamin|omega(-?\d)*|collagen|[a-z]{1,3}[-+]?\d*|\d+([.,]\d+)?(mg|mcg|µg|μg|iu|g|ml|cfu))$',
  unicode: true,
);

final _edges = RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true);

List<String> _languages(List<String> words) {
  final hasKana = words.any((w) => w.contains(_kana));
  final langs = <String?>[
    for (final w in words) _languageOf(w.toLowerCase().replaceAll(_edges, ''), japanese: hasKana),
  ];
  // Từ không dấu đúng khuôn âm tiết, đứng ngay sau từ tiếng Việt ("Viên bổ sung sắt"), là tiếng Việt.
  for (var i = 1; i < words.length; i++) {
    if (langs[i] == _en && langs[i - 1] == _vi && _syllable.hasMatch(words[i].toLowerCase().replaceAll(_edges, ''))) {
      langs[i] = _vi;
    }
  }
  // Từ trung tính theo từ trước nó, đầu tên thì theo từ sau; cả tên trung tính thì là tiếng Anh.
  for (var i = 0; i < langs.length; i++) {
    langs[i] ??= i > 0 ? langs[i - 1] : langs.firstWhere((l) => l != null, orElse: () => _en);
  }
  return [for (final l in langs) l!];
}

/// Tiếng của từ [w] (chữ thường); null là từ trung tính.
String? _languageOf(String w, {required bool japanese}) {
  if (w.contains(_kana)) return 'ja';
  if (w.contains(_hangul)) return 'ko';
  if (w.contains(_han)) return japanese ? 'ja' : 'zh';
  if (w.contains(_cyrillic)) return 'ru';
  if (w.contains(_thai)) return 'th';
  if (w.contains(_onlyVietnamese) || _vietnameseWords.contains(w)) return _vi;
  if (w.contains(_sharedAccents)) return _syllable.hasMatch(w) ? _vi : _en;
  if (_neutral.hasMatch(w)) return null;
  return _en;
}

// ---- Viết lại cho dễ đọc ----

final _unit = RegExp(r'(?<=\d)\s*(mcg|µg|μg|mg|iu|cfu|ml|g)(?![\p{L}\p{N}])', caseSensitive: false, unicode: true);

String _english(String s) => _common(s, and: ' and ')
    .replaceAllMapped(
      _unit,
      (m) => switch (m[1]!.toLowerCase()) {
        'mcg' || 'µg' || 'μg' => ' micrograms',
        'mg' => ' milligrams',
        'iu' => ' I U',
        'cfu' => ' C F U',
        'ml' => ' milliliters',
        _ => ' grams',
      },
    )
    .replaceAll(RegExp(r'\bw/\s*', caseSensitive: false), 'with ')
    .replaceAllMapped(RegExp(r'\bCoQ\s*-?\s*10\b', caseSensitive: false), (_) => 'Co Q 10');

String _vietnamese(String s) => _common(s, and: ' và ').replaceAllMapped(
  _unit,
  (m) => switch (m[1]!.toLowerCase()) {
    'mcg' || 'µg' || 'μg' => ' mi crô gam',
    'mg' => ' mi li gam',
    'iu' => ' I U',
    'cfu' => ' C F U',
    'ml' => ' mi li lít',
    _ => ' gam',
  },
);

/// "D3+K2", "A/D" thành hai phần có ngắt; "&" thành chữ.
String _common(String s, {required String and}) => s
    .replaceAll(RegExp(r'\s*\+\s*(?=\S)'), ', ')
    .replaceAll(RegExp(r'(?<=\p{L}\d?)/(?=\p{L}{2})', unicode: true), ', ')
    .replaceAll('&', and);
