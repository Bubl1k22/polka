import 'dart:convert';
import 'dart:typed_data';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import '../../models/parsed_book.dart';
import 'book_source.dart';

/// Converts reflowable HTML into the same content model used by FB2.
/// CSS, scripts and remote resources are never executed or fetched.
class EpubContent {
  final Map<String, Uint8List> images;
  final List<BookElement> elements = [];
  final List<ChapterData> headings = [];
  final Map<String, int> targets = {};
  final StringBuffer _text = StringBuffer();
  ParagraphType _type = ParagraphType.normal;
  EpubContent(this.images);

  static String clean(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim();
  void addDocument(String path, String source) {
    targets[path] = elements.length;
    final body = html.parse(source).body;
    if (body != null) _walk(body, path, ParagraphType.normal);
    _flush();
  }

  void _flush() {
    final text = clean(_text.toString());
    _text.clear();
    if (text.isNotEmpty) elements.add(ParagraphElement(text, type: _type));
  }

  void _append(String value, ParagraphType type) {
    if (_type != type) _flush();
    _type = type;
    _text.write(value);
  }

  void _walk(dom.Node node, String path, ParagraphType type) {
    if (node is dom.Text) {
      _append(node.data, type);
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName ?? '';
    if (['head', 'script', 'style', 'nav'].contains(tag) ||
        node.attributes.containsKey('hidden') ||
        node.attributes['aria-hidden'] == 'true') return;
    final block = {
      'body',
      'p',
      'div',
      'section',
      'article',
      'main',
      'aside',
      'figure',
      'figcaption',
      'header',
      'footer',
      'blockquote',
      'ul',
      'ol',
      'li',
      'pre',
      'table',
      'tr',
      'td',
      'th',
      'dl',
      'dt',
      'dd'
    }.contains(tag);
    final heading = RegExp(r'^h[1-6]$').hasMatch(tag);
    if (block || heading) _flush();
    final id = node.id.isNotEmpty ? node.id : node.attributes['name'];
    if (id != null && id.isNotEmpty) targets['$path#$id'] = elements.length;
    if (heading) {
      final text = clean(node.text);
      for (final child in node.querySelectorAll('[id], [name]')) {
        final id = child.id.isNotEmpty ? child.id : child.attributes['name'];
        if (id != null && id.isNotEmpty) targets['$path#$id'] = elements.length;
      }
      if (text.isNotEmpty) {
        headings.add(ChapterData(
            title: text,
            elementIndex: elements.length,
            depth: int.parse(tag.substring(1)) - 1));
        elements.add(TitleElement(text));
      }
      return;
    }
    if (tag == 'svg' && node.querySelectorAll('image').isEmpty) {
      _flush();
      final key = '$path#inline-svg-${elements.length}';
      images[key] = Uint8List.fromList(utf8.encode(node.outerHtml));
      elements.add(ImageElement(key));
      return;
    }
    if (tag == 'img' || tag == 'image') {
      _flush();
      final ref = node.attributes['src'] ??
          node.attributes['href'] ??
          node.attributes.entries
              .where((e) => e.key.toString() == 'xlink:href')
              .firstOrNull
              ?.value;
      String? key;
      if (ref != null) {
        try {
          if (ref.startsWith('data:image/')) {
            final data = Uri.parse(ref).data!;
            final bytes = data.contentAsBytes();
            if (bytes.length <= 10 * 1024 * 1024) {
              key = '$path#inline-image-${elements.length}';
              images[key] = Uint8List.fromList(bytes);
            }
          } else {
            final candidate = BookArchive.resolve(path, ref);
            if (images.containsKey(candidate)) key = candidate;
          }
        } on FormatException {
          // Unsupported remote or malformed image: keep its alternative text.
        }
      }
      if (key != null) {
        elements.add(ImageElement(key));
      } else {
        final alt = node.attributes['alt'];
        if (alt != null) _append(alt, type);
      }
      return;
    }
    if (tag == 'br') {
      _flush();
      return;
    }
    if (tag == 'pre') {
      for (final line in node.text.split('\n')) {
        if (line.trim().isNotEmpty)
          elements.add(ParagraphElement(line.trim(), type: ParagraphType.poem));
      }
      return;
    }
    final start = elements.length;
    final childType = tag == 'blockquote' ? ParagraphType.cite : type;
    for (final child in node.nodes) {
      _walk(child, path, childType);
    }
    if (block) _flush();
    if (tag == 'li') {
      final ordered = node.parent?.localName == 'ol';
      final siblings =
          node.parent?.children.where((e) => e.localName == 'li').toList() ??
              [];
      final first = int.tryParse(node.parent?.attributes['start'] ?? '') ?? 1;
      final prefix = ordered ? '${first + siblings.indexOf(node)}. ' : '• ';
      for (var i = start; i < elements.length; i++) {
        final element = elements[i];
        if (element is ParagraphElement) {
          elements[i] =
              ParagraphElement('$prefix${element.text}', type: element.type);
          break;
        }
      }
    }
  }
}
