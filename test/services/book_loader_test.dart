import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/models/book_format.dart';
import 'package:polka/models/parsed_book.dart';
import 'package:polka/services/books/book_decoder.dart';
import 'package:polka/services/books/book_loader.dart';
import 'package:polka/services/books/book_source.dart';
import '../support/book_fixtures.dart';

class TextDecoder implements BookDecoder {
  @override
  BookFormat get format => const BookFormat(
      id: 'text', label: 'Text', extension: 'txt', mimeTypes: ['text/plain']);
  @override
  bool supports(BookSource source) =>
      utf8.decode(source.bytes).startsWith('TEXT:');
  @override
  ParsedBook decode(BookSource source, {required String filePath}) =>
      ParsedBook(
          filePath: filePath,
          format: format,
          title: 'Text book',
          author: 'Test',
          elements: [ParagraphElement(utf8.decode(source.bytes).substring(5))],
          images: {},
          chapters: [],
          cover: null);
}

void main() {
  test('legacy ZIP entries without UTF-8 names remain readable', () {
    final bytes = zipEntries({'a.fb2': fb2Bytes()});
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 46 < bytes.length; i++) {
      final signature = data.getUint32(i, Endian.little);
      if (signature == 0x04034b50) {
        bytes[i + 30] = 0x82;
        data.setUint16(i + 6, data.getUint16(i + 6, Endian.little) & ~0x800,
            Endian.little);
      }
      if (signature == 0x02014b50) {
        bytes[i + 46] = 0x82;
        data.setUint16(i + 8, data.getUint16(i + 8, Endian.little) & ~0x800,
            Endian.little);
      }
    }
    expect(const BookLoader().load(bytes).title, 'Test story');
  });

  test(
      'old ZIP imports with extensionless or XML FictionBook entries keep their path',
      () {
    for (final name in ['book.xml', 'book']) {
      final book = const BookLoader().load(
          zipEntries({'readme.txt': 'Not a book', name: fb2Xml()}),
          filePath: 'old-library.fb2');
      expect(book.title, 'Test story');
      expect(book.filePath, 'old-library.fb2');
    }
  });

  const loader = BookLoader();
  test('detects an old zipped FB2 stored with a .fb2 extension', () {
    final book = loader.load(
        zipEntries({'readme.txt': 'Test', 'story.fb2': fb2Bytes()}),
        filePath: '/library/old.fb2');
    expect(book.title, 'Test story');
    expect(book.filePath, '/library/old.fb2');
    expect(book.format.id, 'fb2');
  });
  for (final epub2 in [false, true]) {
    test('reads EPUB ${epub2 ? 2 : 3} by content despite the wrong extension',
        () {
      final book =
          loader.load(epubBytes(epub2: epub2), filePath: '/cache/book.bin');
      expect(book.format.id, 'epub');
      expect(book.title, 'EPUB test story');
      expect(book.author, 'Test Author, Second Author');
      expect(book.cover, base64Decode(pixelPng));
      expect(book.elements.whereType<TitleElement>().map((e) => e.text),
          ['First heading', 'Second heading']);
      expect(book.chapters.map((c) => c.title), ['Opening', 'Ending']);
      expect(book.chapters.map((c) => c.depth), [0, 1]);
      expect(
          (book.elements[book.chapters[1].elementIndex] as TitleElement).text,
          'Second heading');
      expect(book.elements.whereType<ParagraphElement>().map((e) => e.text),
          contains('First original paragraph & its continuation.'));
      expect(book.elements.whereType<ImageElement>().single.imageId,
          'OPS/images/cover.png');
    });
  }
  test('new formats register without changing library or reader code', () {
    final custom = BookLoader(decoders: [TextDecoder()]);
    final book =
        custom.load(Uint8List.fromList(utf8.encode('TEXT:Original text')));
    expect(custom.supportedFormats.single.extension, 'txt');
    expect(book.format.id, 'text');
    expect((book.elements.single as ParagraphElement).text, 'Original text');
  });
  test('does not import an empty book or arbitrary ZIP/XML', () {
    for (final bytes in [
      Uint8List(0),
      zipEntries({'file.txt': 'Text'}),
      Uint8List.fromList(utf8.encode('<html><body>Text</body></html>')),
      fb2Bytes(content: '')
    ]) {
      expect(() => loader.load(bytes), throwsA(isA<BookLoadException>()));
    }
  });
  test('rejects EPUB with a missing spine resource', () {
    final files = epubFiles()..remove('OPS/text/second.xhtml');
    expect(() => loader.load(zipEntries(files)),
        throwsA(isA<BookLoadException>()));
  });
}
