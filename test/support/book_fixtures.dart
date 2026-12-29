import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';

const pixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP40CT3HwAGhgKQOfBCfgAAAABJRU5ErkJggg==';

String fb2Xml(
        {String title = 'Test story',
        String content =
            '<section><title><p>First chapter</p></title><p>Original test paragraph.</p></section>'}) =>
    '''<?xml version="1.0" encoding="UTF-8"?>
<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0" xmlns:l="http://www.w3.org/1999/xlink">
<description><title-info><author><first-name>Test</first-name><last-name>Author</last-name></author><book-title>$title</book-title><coverpage><image l:href="#cover"/></coverpage></title-info></description>
<body>$content</body><binary id="cover" content-type="image/png">$pixelPng</binary></FictionBook>''';

Uint8List fb2Bytes({String title = 'Test story', String? content}) =>
    Uint8List.fromList(utf8.encode(fb2Xml(
        title: title,
        content: content ??
            '<section><title><p>First chapter</p></title><p>Original test paragraph.</p></section>')));

Uint8List zipEntries(Map<String, Object> entries) {
  final archive = Archive();
  for (final entry in entries.entries) {
    final bytes = entry.value is String
        ? utf8.encode(entry.value as String)
        : entry.value as List<int>;
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

Map<String, Object> epubFiles({bool epub2 = false}) => {
      'mimetype': 'application/epub+zip',
      'META-INF/container.xml':
          '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/package.opf" media-type="application/oebps-package+xml"/></rootfiles></container>',
      'OPS/package.opf':
          '''<package xmlns="http://www.idpf.org/2007/opf" version="${epub2 ? '2.0' : '3.0'}" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">test-book</dc:identifier><dc:title>EPUB test story</dc:title><dc:creator>Test Author</dc:creator><dc:creator>Second Author</dc:creator><meta name="cover" content="cover"/></metadata><manifest>
  <item id="second" href="text/second.xhtml" media-type="application/xhtml+xml"/>
  <item id="first" href="text/first.xhtml" media-type="application/xhtml+xml"/>
  <item id="cover" href="images/cover.png" media-type="image/png" properties="${epub2 ? '' : 'cover-image'}"/>
  <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="${epub2 ? '' : 'nav'}"/>
  <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
  </manifest><spine toc="ncx"><itemref idref="first"/><itemref idref="second"/></spine></package>''',
      'OPS/nav.xhtml':
          '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol><li><a href="text/first.xhtml#opening">Opening</a><ol><li><a href="text/second.xhtml#ending">Ending</a></li></ol></li></ol></nav></body></html>',
      'OPS/toc.ncx':
          '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><navMap><navPoint><navLabel><text>Opening</text></navLabel><content src="text/first.xhtml#opening"/><navPoint><navLabel><text>Ending</text></navLabel><content src="text/second.xhtml#ending"/></navPoint></navPoint></navMap></ncx>',
      'OPS/text/first.xhtml':
          '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Hidden document title</title><style>p{color:red}</style></head><body><h1 id="opening">First heading</h1><p>First <strong>original</strong> paragraph &amp; its continuation.</p><p><img src="../images/cover.png" alt="Test image"/></p><ul><li>First list item</li><li>Second list item</li></ul></body></html>',
      'OPS/text/second.xhtml':
          '<html xmlns="http://www.w3.org/1999/xhtml"><body><h2 id="ending">Second heading</h2><blockquote><p>Original quoted passage.</p></blockquote><p>Final original paragraph.</p></body></html>',
      'OPS/images/cover.png': base64Decode(pixelPng),
    };

Uint8List epubBytes({bool epub2 = false}) =>
    zipEntries(epubFiles(epub2: epub2));
