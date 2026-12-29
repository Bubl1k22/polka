import 'dart:typed_data';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:xml/xml.dart';
import '../../models/book_format.dart';
import '../../models/parsed_book.dart';
import 'book_decoder.dart';
import 'book_source.dart';
import 'epub_content.dart';

class _ManifestItem {
  final String path;
  final String type;
  final Set<String> properties;
  const _ManifestItem(this.path, this.type, this.properties);
}

class EpubDecoder implements BookDecoder {
  const EpubDecoder();
  @override
  BookFormat get format => BookFormat.epub;
  @override
  bool supports(BookSource source) =>
      source.archive?.contains('META-INF/container.xml') ?? false;

  Iterable<XmlElement> _named(XmlNode node, String name) => node.descendants
      .whereType<XmlElement>()
      .where((e) => e.name.local == name);
  String _text(XmlNode node, String name) => _named(node, name)
      .map((e) => EpubContent.clean(e.innerText))
      .where((t) => t.isNotEmpty)
      .join(', ');

  @override
  ParsedBook decode(BookSource source, {required String filePath}) {
    final archive = source.archive!;
    final container = XmlDocument.parse(archive.text('META-INF/container.xml'));
    final root = _named(container, 'rootfile')
            .where((e) =>
                e.getAttribute('media-type') == 'application/oebps-package+xml')
            .firstOrNull ??
        _named(container, 'rootfile').firstOrNull;
    final rootPath = root?.getAttribute('full-path');
    if (rootPath == null)
      throw const FormatException('EPUB has no package document');
    final packagePath = BookArchive.resolve('', rootPath);
    final package = XmlDocument.parse(archive.text(packagePath));
    if (package.rootElement.name.local != 'package')
      throw const FormatException('Invalid EPUB package');
    final version = package.rootElement.getAttribute('version') ?? '';
    if (!version.startsWith('2.') && !version.startsWith('3.'))
      throw const FormatException('Unsupported EPUB version');
    final metadata = _named(package, 'metadata').firstOrNull;
    final title = metadata == null ? '' : _text(metadata, 'title');
    final author = metadata == null ? '' : _text(metadata, 'creator');
    final manifest = <String, _ManifestItem>{};
    for (final item in _named(package, 'item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id == null || href == null || manifest.containsKey(id))
        throw const FormatException('Invalid EPUB manifest');
      if (Uri.parse(href).hasScheme || href.startsWith('//')) continue;
      manifest[id] = _ManifestItem(
          BookArchive.resolve(packagePath, href),
          item.getAttribute('media-type') ?? '',
          (item.getAttribute('properties') ?? '')
              .split(RegExp(r'\s+'))
              .where((p) => p.isNotEmpty)
              .toSet());
    }
    _checkEncryption(archive, manifest);
    final images = <String, Uint8List>{};
    for (final item
        in manifest.values.where((e) => e.type.startsWith('image/'))) {
      if (archive.contains(item.path))
        images[item.path] = archive.read(item.path);
    }
    final content = EpubContent(images);
    final spine = _named(package, 'spine').firstOrNull;
    if (spine == null) throw const FormatException('EPUB has no reading order');
    for (final ref in _named(spine, 'itemref')) {
      if (ref.getAttribute('linear') == 'no') continue;
      final item = manifest[ref.getAttribute('idref')];
      if (item == null ||
          !['application/xhtml+xml', 'text/html'].contains(item.type))
        throw const FormatException(
            'Unsupported or missing EPUB reading resource');
      content.addDocument(item.path, archive.text(item.path));
    }
    final nav =
        manifest.values.where((e) => e.properties.contains('nav')).firstOrNull;
    var chapters = nav == null
        ? <ChapterData>[]
        : _navigation(archive, nav.path, content.targets);
    if (chapters.isEmpty) {
      final ncx = manifest[spine.getAttribute('toc')] ??
          manifest.values
              .where((e) => e.type == 'application/x-dtbncx+xml')
              .firstOrNull;
      if (ncx != null) chapters = _ncx(archive, ncx.path, content.targets);
    }
    if (chapters.isEmpty) chapters = content.headings;
    chapters = chapters
        .where((c) =>
            c.elementIndex >= 0 && c.elementIndex < content.elements.length)
        .toList();
    final coverId = metadata == null
        ? null
        : _named(metadata, 'meta')
            .where((m) => m.getAttribute('name') == 'cover')
            .firstOrNull
            ?.getAttribute('content');
    final cover = manifest.values
            .where((e) => e.properties.contains('cover-image'))
            .firstOrNull ??
        manifest[coverId];
    return ParsedBook(
        filePath: filePath,
        format: format,
        title: title.isEmpty ? 'Без названия' : title,
        author: author.isEmpty ? 'Неизвестный автор' : author,
        elements: content.elements,
        images: images,
        chapters: chapters,
        cover: cover == null ? null : images[cover.path]);
  }

  void _checkEncryption(
      BookArchive archive, Map<String, _ManifestItem> manifest) {
    if (!archive.contains('META-INF/encryption.xml')) return;
    final xml = XmlDocument.parse(archive.text('META-INF/encryption.xml'));
    for (final ref in _named(xml, 'CipherReference')) {
      final uri = ref.getAttribute('URI');
      if (uri == null)
        throw const FormatException('Invalid encrypted resource reference');
      final path = BookArchive.resolve('', uri);
      final item = manifest.values.where((e) => e.path == path).firstOrNull;
      // Embedded fonts are not used; no decryption or deobfuscation is attempted.
      if (item != null &&
          (item.type.startsWith('font/') ||
              item.type.contains('font') ||
              item.type == 'application/vnd.ms-opentype')) continue;
      throw const BookLoadException(BookLoadFailure.encryptedBook,
          'Encrypted EPUB content is not supported');
    }
  }

  int? _target(String base, String href, Map<String, int> targets) {
    try {
      final path = BookArchive.resolve(base, href);
      final fragment = Uri.decodeComponent(Uri.parse(href).fragment);
      return targets[fragment.isEmpty ? path : '$path#$fragment'] ??
          targets[path];
    } on FormatException {
      return null;
    }
  }

  List<ChapterData> _navigation(
      BookArchive archive, String path, Map<String, int> targets) {
    final document = html.parse(archive.text(path));
    final navs = document.querySelectorAll('nav');
    final nav = navs
            .where((n) => n.attributes.entries.any((e) =>
                e.key.toString().endsWith('type') &&
                e.value.split(RegExp(r'\s+')).contains('toc')))
            .firstOrNull ??
        navs.firstOrNull;
    if (nav == null) return [];
    final result = <ChapterData>[];
    for (final anchor in nav.querySelectorAll('a[href]')) {
      final index = _target(path, anchor.attributes['href']!, targets);
      final title = EpubContent.clean(anchor.text);
      if (index == null || title.isEmpty) continue;
      var depth = -1;
      for (dom.Element? parent = anchor.parent;
          parent != null && parent != nav;
          parent = parent.parent) {
        if (parent.localName == 'ol') depth++;
      }
      result.add(ChapterData(
          title: title, elementIndex: index, depth: depth < 0 ? 0 : depth));
    }
    return result;
  }

  List<ChapterData> _ncx(
      BookArchive archive, String path, Map<String, int> targets) {
    final xml = XmlDocument.parse(archive.text(path));
    final result = <ChapterData>[];
    void visit(XmlElement point, int depth) {
      final content = point.children
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'content')
          .firstOrNull;
      final href = content?.getAttribute('src');
      final label = point.children
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'navLabel')
          .firstOrNull;
      final title = label == null ? '' : _text(label, 'text');
      final index = href == null ? null : _target(path, href, targets);
      if (index != null && title.isNotEmpty)
        result
            .add(ChapterData(title: title, elementIndex: index, depth: depth));
      for (final child in point.children
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'navPoint')) {
        visit(child, depth + 1);
      }
    }

    for (final map in _named(xml, 'navMap')) {
      for (final point in map.children
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'navPoint')) {
        visit(point, 0);
      }
    }
    return result;
  }
}
