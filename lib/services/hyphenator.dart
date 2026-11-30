class RussianHyphenator {
  static const String _vowels = 'аеёиоуыэюяАЕЁИОУЫЭЮЯ';
  static const String _special = 'йьъЙЬЪ';
  static const String _shy = '\u00AD';

  static final RegExp _wordRegex = RegExp(r'[а-яА-ЯёЁ]{4,}');

  static bool _isVowel(String ch) => _vowels.contains(ch);
  static bool _isSpecial(String ch) => _special.contains(ch);

  static String hyphenateText(String text) {
    if (text.isEmpty) return text;
    return text.replaceAllMapped(_wordRegex, (match) {
      return _hyphenateWord(match.group(0)!);
    });
  }

  static String _hyphenateWord(String word) {
    final len = word.length;
    if (len < 4) return word;

    final vowelIndices = < int >[];
    for (int i = 0; i < len; i++) {
      if (_isVowel(word[i])) {
        vowelIndices.add(i);
      }
    }

    if (vowelIndices.length < 2) return word;

    final breakPoints = < int >{};

    for (int k = 0; k < vowelIndices.length - 1; k++) {
      final v1 = vowelIndices[k];
      final v2 = vowelIndices[k + 1];
      final consonantsBetween = v2 - v1 - 1;

      int breakPos;
      if (consonantsBetween == 0) {
        breakPos = v1 + 1;
      } else if (consonantsBetween == 1) {
        final c = word[v1 + 1];
        breakPos = _isSpecial(c) ? v1 + 2 : v1 + 1;
      } else {
        breakPos = v1 + 2;
        while (breakPos < v2 && _isSpecial(word[breakPos])) {
          breakPos++;
        }
      }

      if (breakPos >= 2 && breakPos <= len - 2) {
        breakPoints.add(breakPos);
      }
    }

    if (breakPoints.isEmpty) return word;

    final buffer = StringBuffer();
    for (int i = 0; i < len; i++) {
      if (breakPoints.contains(i)) {
        buffer.write(_shy);
      }
      buffer.write(word[i]);
    }
    return buffer.toString();
  }
}