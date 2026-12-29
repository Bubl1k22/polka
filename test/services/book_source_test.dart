import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/services/books/book_source.dart';
import '../support/book_fixtures.dart';

void main() {
  test('resolves escaped relative resources and same-document anchors', () {
    expect(
        BookArchive.resolve(
            'OPS/text/chapter.xhtml', '../images/my%20cover.png#part'),
        'OPS/images/my cover.png');
    expect(BookArchive.resolve('OPS/text/chapter.xhtml', '#part'),
        'OPS/text/chapter.xhtml');
    expect(BookArchive.normalize('OPS/./text/../image.png'), 'OPS/image.png');
  });
  test('rejects external, absolute and escaping paths', () {
    for (final reference in [
      'https://example.test/a',
      '//example.test/a',
      '/absolute',
      '../../../escape',
      '%2e%2e/%2e%2e/%2e%2e/escape'
    ]) {
      expect(() => BookArchive.resolve('OPS/text/a.xhtml', reference),
          throwsFormatException);
    }
    expect(() => BookArchive.normalize(r'OPS\bad'), throwsFormatException);
  });
  test('archive entries cannot collide after normalization', () {
    expect(() => BookArchive(zipEntries({'a/../same': 'One', 'same': 'Two'})),
        throwsFormatException);
    expect(() => BookArchive(zipEntries({'../escape': 'Text'})),
        throwsFormatException);
  });
  test('reads UTF-8 BOM and both UTF-16 byte orders', () {
    expect(
        BookArchive.decodeUnicode(
            Uint8List.fromList([0xef, 0xbb, 0xbf, ...utf8.encode('Текст')])),
        'Текст');
    expect(
        BookArchive.decodeUnicode(
            Uint8List.fromList([0xff, 0xfe, 0x22, 0x04, 0x35, 0x04])),
        'Те');
    expect(
        BookArchive.decodeUnicode(
            Uint8List.fromList([0xfe, 0xff, 0x04, 0x22, 0x04, 0x35])),
        'Те');
    expect(() => BookArchive.decodeUnicode(Uint8List.fromList([0xff, 0xfe, 1])),
        throwsFormatException);
  });
  test('rejects too many archive entries before reading resources', () {
    expect(
        () => BookArchive(
            zipEntries({for (var i = 0; i < 10001; i++) '$i.txt': ''})),
        throwsFormatException);
  });
  test('rejects a declared expanded size above the book limit', () {
    final archive = Archive()
      ..addFile(ArchiveFile('oversized', 256 * 1024 * 1024 + 1, [1]));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    expect(() => BookArchive(bytes), throwsFormatException);
  });
  test('checks resource CRC and reports corrupt bytes consistently', () {
    final bytes = zipEntries({'text.txt': 'Original text'});
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 20 < bytes.length; i++) {
      if (data.getUint32(i, Endian.little) == 0x04034b50)
        data.setUint32(i + 14, 123, Endian.little);
      if (data.getUint32(i, Endian.little) == 0x02014b50)
        data.setUint32(i + 16, 123, Endian.little);
    }
    expect(() => BookArchive(bytes).read('text.txt'), throwsFormatException);
  });
  test('stops inflation when forged size headers understate the output', () {
    final bytes =
        zipEntries({'payload': List<int>.filled(4 * 1024 * 1024, 65)});
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 46 < bytes.length; i++) {
      if (data.getUint32(i, Endian.little) == 0x04034b50)
        data.setUint32(i + 22, 1, Endian.little);
      if (data.getUint32(i, Endian.little) == 0x02014b50)
        data.setUint32(i + 24, 1, Endian.little);
    }
    expect(
        () => BookArchive(bytes).read('payload'),
        throwsA(isA<FormatException>().having(
            (e) => e.message, 'message', contains('exceeds declared'))));
  });
  test('rejects symbolic links before decoding their payload', () {
    final bytes = zipEntries({'link': 'target'});
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 46 < bytes.length; i++) {
      if (data.getUint32(i, Endian.little) == 0x02014b50) {
        data.setUint16(i + 4, 3 << 8, Endian.little);
        data.setUint32(i + 38, 0xa000 << 16, Endian.little);
      }
    }
    expect(() => BookArchive(bytes), throwsFormatException);
  });
  test('missing resources and empty book inputs report a format error', () {
    final archive = BookArchive(zipEntries({'text.txt': 'Text'}));
    expect(archive.text('text.txt'), 'Text');
    expect(archive.contains('text.txt'), isTrue);
    expect(() => archive.read('missing'), throwsFormatException);
    expect(() => BookSource(Uint8List(0)), throwsFormatException);
  });
}
