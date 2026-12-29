import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/services/fb2_parser.dart';
import '../support/book_fixtures.dart';

void main() {
  test('reads UTF-8 metadata, cover and chapter content', () {
    final book = parseFb2(decodeFb2Bytes(fb2Bytes()));
    expect(book.title, 'Test story');
    expect(book.author, 'Test Author');
    expect(book.cover, base64Decode(pixelPng));
    expect(book.chapters.single.title, 'First chapter');
    expect((book.elements.last as ParagraphElement).text,
        'Original test paragraph.');
  });
  test('decodes Windows-1251 explicitly declared by the document', () {
    final bytes = Uint8List.fromList([
      ...ascii.encode(
          '<?xml version="1.0" encoding="windows-1251"?><FictionBook><description><title-info><book-title>'),
      0xcf,
      0xf0,
      0xe8,
      0xe2,
      0xe5,
      0xf2,
      ...ascii.encode(
          '</book-title></title-info></description><body><p>Text</p></body></FictionBook>'),
    ]);
    expect(parseFb2(decodeFb2Bytes(bytes)).title, 'Привет');
  });
  test('finds FB2 inside ZIP independently of directory order', () {
    final zipped = zipEntries(
        {'readme.txt': 'Not a book', 'nested/story.FB2': fb2Bytes()});
    expect(parseFb2(decodeFb2Bytes(zipped)).title, 'Test story');
  });
  test('rejects archives without FictionBook content', () {
    expect(
        () => decodeFb2Bytes(
            zipEntries({'story.xml': '<html><body>Not a book</body></html>'})),
        throwsFormatException);
  });
  test('rejects non-FB2 XML even when it contains a body', () {
    expect(() => parseFb2('<html><body><p>Not a FictionBook</p></body></html>'),
        throwsFormatException);
  });
  test('keeps paragraph kinds and excludes notes', () {
    final xml = fb2Xml(
            content:
                '<section><title><p>Chapter</p></title><epigraph><p>An epigraph</p><text-author>Author</text-author></epigraph><cite><p>A quotation</p></cite><poem><stanza><v>A verse</v></stanza></poem><subtitle>Subtitle</subtitle></section>')
        .replaceFirst('</FictionBook>',
            '<body name="notes"><section><p>A footnote</p></section></body></FictionBook>');
    final book = parseFb2(xml);
    final paragraphs = book.elements.whereType<ParagraphElement>().toList();
    expect(paragraphs.map((p) => p.type), [
      ParagraphType.epigraph,
      ParagraphType.textAuthor,
      ParagraphType.cite,
      ParagraphType.poem,
      ParagraphType.subtitle
    ]);
    expect(paragraphs.map((p) => p.text), isNot(contains('A footnote')));
  });
}
