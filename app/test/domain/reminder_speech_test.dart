// Tách câu nhắc uống thành từng đoạn theo tiếng (đặc tả doc-to-nhac-uong).
import 'package:flutter_test/flutter_test.dart';
import 'package:journal_db/models.dart' show CountUnit, NameLanguage;
import 'package:wholewell/domain/reminder_speech.dart';

/// "vi:Sữa non|en:Life" cho dễ đọc bảng dưới.
String _show(List<SpeechPart> parts) => [for (final p in parts) '${p.lang}:${p.text}'].join('|');

void main() {
  const names = {
    // Nhãn Mỹ: cả tên là tiếng Anh.
    'Life Extension Calcium Citrate with Vitamin D': 'en:Life Extension Calcium Citrate with Vitamin D',
    'NOW Foods Magnesium Glycinate': 'en:NOW Foods Magnesium Glycinate',
    'Vitamin C': 'en:Vitamin C',
    'Vitamin C 500 mg': 'en:Vitamin C 500 milligrams',
    'Vitamin D3 125 mcg (5,000 IU)': 'en:Vitamin D3 125 micrograms (5,000 I U)',
    'Vitamin D3 5000IU': 'en:Vitamin D3 5000 I U',
    'Vitamin D3+K2': 'en:Vitamin D3, K2',
    'Calcium + Magnesium & Zinc': 'en:Calcium, Magnesium and Zinc',
    'Methyl B-12 1000µg': 'en:Methyl B-12 1000 micrograms',
    'CoQ10 100mg': 'en:Co Q 10 100 milligrams',
    'Ultimate Omega® 1280 mg Omega-3': 'en:Ultimate Omega 1280 milligrams Omega-3',
    'Probiotic 50 Billion CFU': 'en:Probiotic 50 Billion CFU',
    'Citracal Maximum Plus': 'en:Citracal Maximum Plus',
    'Two-Per-Day Multivitamin™': 'en:Two-Per-Day Multivitamin',
    "Nature's Bounty Zinc w/ Copper": "en:Nature's Bounty Zinc with Copper",
    'Creatine Monohydrate 5 g': 'en:Creatine Monohydrate 5 grams',
    '5-MTHF Folate': 'en:5-MTHF Folate',
    'EPA/DHA Fish Oil': 'en:EPA, DHA Fish Oil',
    'Magnésium Marin': 'en:Magnésium Marin',
    'Béres Drops': 'en:Béres Drops',
    // Tên Việt.
    'Viên uống bổ sung sắt': 'vi:Viên uống bổ sung sắt',
    'Viên bổ sung': 'vi:Viên bổ sung',
    'Sữa non trẻ em': 'vi:Sữa non trẻ em',
    'Sữa non': 'vi:Sữa non',
    'Dầu cá': 'vi:Dầu cá',
    'Canxi': 'vi:Canxi',
    'Canxi 600 mg': 'vi:Canxi 600 mi li gam',
    'Kẽm 15mg': 'vi:Kẽm 15 mi li gam',
    'Vitamin tổng hợp cho bé': 'vi:Vitamin tổng hợp cho bé',
    'Magiê B6': 'vi:Magiê B6',
    'Canxi & Kẽm': 'vi:Canxi và Kẽm',
    'Sản phẩm B': 'vi:Sản phẩm B',
    // Lẫn hai tiếng.
    'Kẽm Blackmores': 'vi:Kẽm|en:Blackmores',
    'Blackmores Dầu cá': 'en:Blackmores|vi:Dầu cá',
    'Viên uống Nature Made Calcium': 'vi:Viên uống|en:Nature Made Calcium',
    'Canxi Life Extension + Vitamin D': 'vi:Canxi|en:Life Extension, Vitamin D',
    // Tiếng khác.
    'ビタミンC': 'ja:ビタミンC',
    'DHC ビタミン 亜鉛': 'ja:DHC ビタミン 亜鉛',
    '维生素C 片': 'zh:维生素C 片',
    '비타민 C': 'ko:비타민 C',
    'Swisse 钙片': 'en:Swisse|zh:钙片',
    'Витамин D3': 'ru:Витамин D3',
    'วิตามินซี': 'th:วิตามินซี',
    '®': '',
  };
  for (final MapEntry(key: name, value: expected) in names.entries) {
    test('tên "$name"', () => expect(_show(nameSpeech(name)), expected));
  }

  test('người dùng chọn tiếng: cả tên đọc bằng tiếng đó', () {
    expect(_show(nameSpeech('Magnésium Marin', language: NameLanguage.fr)), 'fr:Magnésium Marin');
    expect(_show(nameSpeech('Kẽm Blackmores 15 mg', language: NameLanguage.en)), 'en:Kẽm Blackmores 15 milligrams');
  });

  test('các tiếng tự nhận được, không lặp', () {
    expect(detectedLanguages('Kẽm Blackmores'), ['vi', 'en']);
    expect(detectedLanguages('Life Extension'), ['en']);
  });

  test('lượng đọc ra đúng lượng của lịch', () {
    String say(double units, [CountUnit unit = CountUnit.tablet, String label = 'viên']) =>
        amountSpeech(units, unit, label).text;
    expect(say(2, CountUnit.capsule, 'viên nang'), '2 viên nang.');
    expect(say(1), '1 viên.');
    expect(say(0.5), 'Nửa viên.');
    expect(say(1.5), '1 phẩy 5 viên.');
    expect(say(0.25), '0 phẩy 25 viên.');
    expect(say(10), '10 viên.');
    expect(say(100), '100 viên.');
    expect(say(5, CountUnit.g, 'g'), '5 gam.');
    expect(say(15, CountUnit.ml, 'ml'), '15 mi li lít.');
  });
}
