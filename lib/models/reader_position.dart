import 'dart:convert';

/// A position in the parsed book, independent of fonts and page dimensions.
/// Offsets count UTF-16 code units, excluding discretionary soft hyphens.
class ReaderPosition implements Comparable<ReaderPosition> {
  final int elementIndex;
  final int textOffset;

  const ReaderPosition(this.elementIndex, [this.textOffset = 0]);

  String encode() => jsonEncode({
        'element': elementIndex,
        'offset': textOffset,
      });

  static ReaderPosition? tryParse(String value) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic>) return null;
      final element = decoded['element'];
      final offset = decoded['offset'];
      if (element is! int || offset is! int || element < 0 || offset < 0) {
        return null;
      }
      return ReaderPosition(element, offset);
    } on FormatException {
      return null;
    }
  }

  @override
  int compareTo(ReaderPosition other) {
    final elementOrder = elementIndex.compareTo(other.elementIndex);
    return elementOrder != 0
        ? elementOrder
        : textOffset.compareTo(other.textOffset);
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderPosition &&
      elementIndex == other.elementIndex &&
      textOffset == other.textOffset;

  @override
  int get hashCode => Object.hash(elementIndex, textOffset);
}
