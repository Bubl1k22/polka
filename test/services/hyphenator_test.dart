import 'package:flutter_test/flutter_test.dart';
import 'package:polka/services/hyphenator.dart';

void main() {
  test(
      'hyphenation only inserts optional breaks and preserves source characters',
      () {
    const source =
        'Поэзия, русский подъезд, майский район, строительство. ABC 123 😀';
    final result = RussianHyphenator.hyphenateText(source);
    expect(result, contains('\u00AD'));
    expect(result.replaceAll('\u00AD', ''), source);
    for (final word in result.split(RegExp(r'[\s,.]+'))) {
      if (word.contains('\u00AD')) {
        expect(word.split('\u00AD').first.length, greaterThanOrEqualTo(2));
        expect(word.split('\u00AD').last.length, greaterThanOrEqualTo(2));
      }
    }
  });
  test('short words, consonants, Latin text and empty strings remain unchanged',
      () {
    for (final source in ['', 'я он дом ёж', 'тссс', 'Flutter reader 2026']) {
      expect(RussianHyphenator.hyphenateText(source), source);
    }
  });
}
