import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/models/parsed_book.dart';
import 'package:polka/services/books/book_decoder.dart';
import 'package:polka/services/books/book_loader.dart';
import 'package:polka/services/books/epub_content.dart';
import '../support/book_fixtures.dart';

void main() {
  test(
      'HTML keeps readable blocks, anchors and local images without active content',
      () {
    final content = EpubContent({});
    content.addDocument('OPS/text.xhtml', '''<body><h3 id="part">Heading</h3>
<p>Inline <em>words</em> &amp; entities<br/>After break</p>
<ol start="4"><li>Four</li><li>Five</li></ol><pre>Line one\nLine two</pre>
<p hidden>Hidden text</p><p aria-hidden="true">Hidden too</p>
<script>Never run</script><nav>Navigation hidden</nav>
<img src="https://example.test/remote.png" alt="Remote alternative"/>
<img src="data:image/png;base64,$pixelPng"/>
</body>''');
    final paragraphs = content.elements.whereType<ParagraphElement>().toList();
    expect(
        paragraphs.map((p) => p.text),
        containsAllInOrder([
          'Inline words & entities',
          'After break',
          '4. Four',
          '5. Five',
          'Line one',
          'Line two',
          'Remote alternative'
        ]));
    expect(paragraphs.where((p) => p.type == ParagraphType.poem), hasLength(2));
    expect(paragraphs.map((p) => p.text).join(), isNot(contains('Hidden')));
    expect(content.targets['OPS/text.xhtml#part'], 0);
    final image = content.elements.whereType<ImageElement>().single;
    expect(content.images[image.imageId], base64Decode(pixelPng));
  });

  test(
      'SVG wrappers, inline vectors and nested heading anchors remain readable',
      () {
    final content = EpubContent({'OPS/cover.png': base64Decode(pixelPng)});
    content.addDocument('OPS/body.xhtml',
        '<body><p>First</p><h2><span id="part2">Second</span></h2><svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"><image xlink:href="cover.png"/></svg><svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg></body>');
    expect(content.targets['OPS/body.xhtml#part2'], 1);
    final images = content.elements.whereType<ImageElement>().toList();
    expect(images, hasLength(2));
    expect(images.first.imageId, 'OPS/cover.png');
    expect(
        utf8.decode(content.images[images.last.imageId]!), contains('<rect'));
  });

  test('encrypted reading content reports a distinct error', () {
    final files = epubFiles();
    files['META-INF/encryption.xml'] =
        '<encryption><EncryptedData><CipherData><CipherReference URI="OPS/text/first.xhtml"/></CipherData></EncryptedData></encryption>';
    expect(
        () => const BookLoader().load(zipEntries(files)),
        throwsA(isA<BookLoadException>()
            .having((e) => e.reason, 'reason', BookLoadFailure.encryptedBook)));
  });

  test('unused obfuscated fonts do not prevent reading the book', () {
    final files = epubFiles();
    files['OPS/package.opf'] = (files['OPS/package.opf'] as String).replaceFirst(
        '</manifest>',
        '<item id="font" href="fonts/book.otf" media-type="font/otf"/></manifest>');
    files['META-INF/encryption.xml'] =
        '<encryption><EncryptedData><CipherData><CipherReference URI="OPS/fonts/book.otf"/></CipherData></EncryptedData></encryption>';
    expect(const BookLoader().load(zipEntries(files)).title, 'EPUB test story');
  });

  test(
      'missing navigation falls back to headings and skips non-linear appendices',
      () {
    final files = epubFiles();
    files['OPS/package.opf'] = (files['OPS/package.opf'] as String)
        .replaceAll('properties="nav"', 'properties=""')
        .replaceAll('toc="ncx"', '')
        .replaceAll(
            '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
            '')
        .replaceFirst('<itemref idref="second"/>',
            '<itemref idref="second" linear="no"/>');
    final book = const BookLoader().load(zipEntries(files));
    expect(book.chapters.map((e) => e.title), ['First heading']);
    expect(book.elements.whereType<TitleElement>().map((e) => e.text),
        ['First heading']);
  });

  test('broken package paths fail with a controlled book error', () {
    for (final change in [
      (Map<String, Object> f) => f.remove('META-INF/container.xml'),
      (Map<String, Object> f) => f['META-INF/container.xml'] = '<container/>',
      (Map<String, Object> f) => f['OPS/package.opf'] = '<package/>',
      (Map<String, Object> f) => f['OPS/package.opf'] =
          (f['OPS/package.opf'] as String)
              .replaceAll('text/first.xhtml', '../../../outside.xhtml'),
    ]) {
      final files = epubFiles();
      change(files);
      expect(() => const BookLoader().load(zipEntries(files)),
          throwsA(isA<BookLoadException>()));
    }
  });
}
