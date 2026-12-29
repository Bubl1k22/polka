import 'dart:typed_data';
import 'book_format.dart';

class ParsedBook {
  final String filePath;
  final BookFormat format;
  final String title;
  final String author;
  final List<BookElement> elements;
  final Map<String, Uint8List> images;
  final List<ChapterData> chapters;
  final Uint8List? cover;

  ParsedBook({
    required this.filePath,
    this.format = BookFormat.fb2,
    required this.title,
    required this.author,
    required List<BookElement> elements,
    required Map<String, Uint8List> images,
    required List<ChapterData> chapters,
    required this.cover,
  })  : elements = List.unmodifiable(elements),
        images = Map.unmodifiable(images),
        chapters = List.unmodifiable(chapters);

  ParsedBook withFilePath(String path) => ParsedBook(
        filePath: path,
        format: format,
        title: title,
        author: author,
        elements: elements,
        images: images,
        chapters: chapters,
        cover: cover,
      );
}

class ChapterData {
  final String title;
  final int elementIndex;
  final int depth;

  ChapterData({
    required this.title,
    required this.elementIndex,
    this.depth = 0,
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
