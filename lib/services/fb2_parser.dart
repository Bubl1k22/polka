import 'package:archive/archive.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:xml/xml.dart';

/// Декодирует байты FB2 с поддержкой UTF-8 и Windows-1251
/// Декодирует байты FB2 (включая .fb2.zip) с поддержкой UTF-8 и Windows-1251
String decodeFb2Bytes(Uint8List bytes) {
  Uint8List fb2Bytes = bytes;

  // Проверяем сигнатуру ZIP-архива ("PK")
  if (bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final fb2File = archive.files.firstWhere(
          (f) => f.isFile && f.name.toLowerCase().endsWith('.fb2'),
      orElse: () => archive.files.firstWhere((f) => f.isFile),
    );
    fb2Bytes = Uint8List.fromList(fb2File.content as List<int>);
  }

  final headerLength = fb2Bytes.length < 200 ? fb2Bytes.length : 200;
  final header = latin1.decode(fb2Bytes.sublist(0, headerLength)).toLowerCase();

  if (header.contains('windows-1251') || header.contains('cp1251')) {
    return _decodeWindows1251(fb2Bytes);
  }

  try {
    return utf8.decode(fb2Bytes);
  } catch (_) {
    return _decodeWindows1251(fb2Bytes);
  }
}
String _decodeWindows1251(Uint8List bytes) {
  const table80toBF =
      '\u0402\u0403\u201A\u0453\u201E\u2026\u2020\u2021\u20AC\u2030\u0409\u2039\u040A\u040C\u040B\u040F'
      '\u0452\u2018\u2019\u201C\u201D\u2022\u2013\u2014\u0098\u2122\u0459\u203A\u045A\u045C\u045B\u045F'
      '\u00A0\u040E\u045E\u0408\u00A4\u0490\u00A6\u00A7\u0401\u00A9\u0404\u00AB\u00AC\u00AD\u00AE\u0407'
      '\u00B0\u00B1\u0406\u0456\u0491\u00B5\u00B6\u00B7\u0451\u2116\u0454\u00BB\u0458\u0405\u0455\u0457';

  final buffer = StringBuffer();
  for (final byte in bytes) {
    if (byte < 0x80) {
      buffer.writeCharCode(byte);
    } else if (byte < 0xC0) {
      buffer.write(table80toBF[byte - 0x80]);
    } else {
      buffer.writeCharCode(0x0410 + (byte - 0xC0));
    }
  }
  return buffer.toString();
}

/// =========================
/// MODELS
/// =========================

class ParsedBook {
  final String filePath;
  final String title;
  final String author;
  final List<BookElement> elements;
  final Map<String, Uint8List> images;
  final List<ChapterData> chapters;
  final Uint8List? cover;

  ParsedBook({
    required this.filePath,
    required this.title,
    required this.author,
    required this.elements,
    required this.images,
    required this.chapters,
    required this.cover,
  });
}

class ChapterData {
  final String title;
  final int elementIndex;

  ChapterData({
    required this.title,
    required this.elementIndex,
  });
}

/// =========================
/// BOOK ELEMENTS
/// =========================

enum ParagraphType {
  normal,
  subtitle,
  epigraph,
  cite,
  poem,
  textAuthor,
}

abstract class BookElement {}

class ParagraphElement extends BookElement {
  final String text;
  final ParagraphType type;
  final bool isContinuation;

  ParagraphElement(
      this.text, {
        this.type = ParagraphType.normal,
        this.isContinuation = false,
      });
}

class TitleElement extends BookElement {
  final String text;
  TitleElement(this.text);
}

class ImageElement extends BookElement {
  final String imageId;
  ImageElement(this.imageId);
}

/// =========================
/// HELPERS
/// =========================

String _cleanText(String raw) {
  return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String? _extractImageId(XmlElement imageNode) {
  for (final attr in imageNode.attributes) {
    if (attr.name.local == 'href') {
      return attr.value.replaceFirst('#', '').trim();
    }
  }
  return null;
}

String _extractTitleText(XmlElement titleNode) {
  final paragraphs = titleNode.children
      .whereType<XmlElement>()
      .where((e) => e.name.local == 'p')
      .map((p) => _cleanText(p.innerText))
      .where((t) => t.isNotEmpty)
      .toList();

  if (paragraphs.isNotEmpty) {
    return paragraphs.join(' — ');
  }
  return _cleanText(titleNode.innerText);
}

/// =========================
/// PARSER
/// =========================

ParsedBook parseFb2(String xmlString, {String filePath = ''}) {
  final document = XmlDocument.parse(xmlString);

  Iterable<XmlElement> find(String name) =>
      document.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == name);

  final titleInfo = find('title-info').firstOrNull;

  // TITLE
  final titleNode = (titleInfo ?? document.rootElement)
      .descendants
      .whereType<XmlElement>()
      .firstWhereOrNull((e) => e.name.local == 'book-title');
  final rawTitle = titleNode != null ? _cleanText(titleNode.innerText) : '';
  final title = rawTitle.isNotEmpty ? rawTitle : 'Без названия';

  // AUTHOR
  final authorNode = (titleInfo ?? document.rootElement)
      .descendants
      .whereType<XmlElement>()
      .firstWhereOrNull((e) => e.name.local == 'author');
  String author = 'Неизвестный автор';

  if (authorNode != null) {
    final firstName = authorNode.children
        .whereType<XmlElement>()
        .firstWhereOrNull((e) => e.name.local == 'first-name')
        ?.innerText
        .trim() ??
        '';
    final lastName = authorNode.children
        .whereType<XmlElement>()
        .firstWhereOrNull((e) => e.name.local == 'last-name')
        ?.innerText
        .trim() ??
        '';
    final fullName = _cleanText('$firstName $lastName');
    if (fullName.isNotEmpty) {
      author = fullName;
    }
  }

  // IMAGES
  final Map<String, Uint8List> images = {};
  for (final binary in find('binary')) {
    final id = binary.getAttribute('id')?.trim();
    if (id == null || id.isEmpty) continue;

    try {
      final cleanedBase64 = binary.innerText.replaceAll(RegExp(r'\s+'), '');
      images[id] = base64Decode(cleanedBase64);
    } catch (_) {}
  }

  // COVER
  Uint8List? cover;
  final coverPage = find('coverpage').firstOrNull;
  if (coverPage != null) {
    final image = coverPage.descendants
        .whereType<XmlElement>()
        .firstWhereOrNull((e) => e.name.local == 'image');

    if (image != null) {
      final imageId = _extractImageId(image);
      if (imageId != null) {
        cover = images[imageId];
      }
    }
  }

  // CONTENT (пропускаем body со сносками и комментариями)
  final List<BookElement> elements = [];
  final List<ChapterData> chapters = [];
  final bodies = find('body').where((b) {
    final bodyName = b.getAttribute('name')?.toLowerCase();
    return bodyName != 'notes' && bodyName != 'comments';
  });

  for (final body in bodies) {
    parseSection(body, elements, chapters);
  }

  return ParsedBook(
    filePath: filePath,
    title: title,
    author: author,
    elements: elements,
    images: images,
    chapters: chapters,
    cover: cover,
  );
}

void parseSection(
    XmlElement parent,
    List<BookElement> elements,
    List<ChapterData> chapters, {
      ParagraphType contextType = ParagraphType.normal,
    }) {
  for (final node in parent.children.whereType<XmlElement>()) {
    final name = node.name.local;

    if (name == 'section') {
      parseSection(node, elements, chapters, contextType: contextType);
    } else if (name == 'epigraph') {
      parseSection(node, elements, chapters, contextType: ParagraphType.epigraph);
    } else if (name == 'cite') {
      parseSection(node, elements, chapters, contextType: ParagraphType.cite);
    } else if (name == 'poem' || name == 'stanza') {
      parseSection(node, elements, chapters, contextType: ParagraphType.poem);
    } else if (name == 'title') {
      final titleText = _extractTitleText(node);
      if (titleText.isNotEmpty) {
        final index = elements.length;
        elements.add(TitleElement(titleText));
        chapters.add(ChapterData(title: titleText, elementIndex: index));
      }
    } else if (name == 'subtitle') {
      final text = _cleanText(node.innerText);
      if (text.isNotEmpty) {
        elements.add(ParagraphElement(text, type: ParagraphType.subtitle));
      }
    } else if (name == 'text-author') {
      final text = _cleanText(node.innerText);
      if (text.isNotEmpty) {
        elements.add(ParagraphElement(text, type: ParagraphType.textAuthor));
      }
    } else if (name == 'v') {
      final text = _cleanText(node.innerText);
      if (text.isNotEmpty) {
        elements.add(ParagraphElement(text, type: ParagraphType.poem));
      }
    } else if (name == 'p') {
      final text = _cleanText(node.innerText);
      if (text.isNotEmpty) {
        elements.add(ParagraphElement(text, type: contextType));
      }
    } else if (name == 'image') {
      final imageId = _extractImageId(node);
      if (imageId != null && imageId.isNotEmpty) {
        elements.add(ImageElement(imageId));
      }
    }
  }
}

extension FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}

extension FirstWhereOrNullExtension<E> on Iterable<E> {
  E? firstWhereOrNull(bool Function(E element) test) {
    for (final element in this) {
      if (test(element)) return element;
    }
    return null;
  }
}