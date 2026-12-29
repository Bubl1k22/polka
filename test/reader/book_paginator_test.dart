import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/models/parsed_book.dart';
import 'package:polka/models/reader_position.dart';
import 'package:polka/services/reader/book_paginator.dart';
import 'package:polka/services/reader/reader_typography.dart';

ParsedBook document(List<BookElement> elements,
        {List<ChapterData> chapters = const []}) =>
    ParsedBook(
        filePath: 'test.fb2',
        title: 'Test title',
        author: 'Test author',
        elements: elements,
        images: {},
        chapters: chapters,
        cover: null);
ReaderLayout layout(
        {Size size = const Size(400, 800),
        double fontSize = 18,
        double scale = 1}) =>
    ReaderLayout(
        viewport: size,
        horizontalPadding: 20,
        safePadding: const EdgeInsets.only(top: 24, bottom: 16),
        textScaler: TextScaler.linear(scale),
        typography: ReaderTypography(
            fontFamily: 'NotoSerif',
            fontSize: fontSize,
            lineHeight: 1.6,
            textColor: Colors.black));
String canonical(Iterable<BookElement> elements) => elements
    .map((e) => e is ParagraphElement
        ? e.text
        : e is TitleElement
            ? e.text
            : '')
    .join()
    .replaceAll('\u00AD', '')
    .replaceAll(RegExp(r'\s+'), '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('preserves every character and image in source order across layouts',
      () async {
    final book = document([
      TitleElement('Начало'),
      for (var i = 0; i < 16; i++)
        ParagraphElement(
            'Абзац $i. Чтение помогает замечать подробности. За окном деревья, а на столе открытая книга. Unique ending $i — emoji 🌿 и символы ё & < >.'),
      ParagraphElement('Первая строка стихотворения', type: ParagraphType.poem),
      ParagraphElement('Цитата из оригинальной тестовой истории',
          type: ParagraphType.cite),
      ParagraphElement('Эпиграф', type: ParagraphType.epigraph),
      ParagraphElement('Автор эпиграфа', type: ParagraphType.textAuthor),
      ParagraphElement('Подзаголовок', type: ParagraphType.subtitle),
      ImageElement('first-image'),
      TitleElement('Конец'),
      ParagraphElement(List.filled(80, 'Оченьдлинноесловобезпробелов').join()),
      ImageElement('last-image'),
    ]);
    final paginator = BookPaginator(book);
    for (final config in [
      layout(),
      layout(size: const Size(800, 360)),
      layout(fontSize: 28, scale: 1.5)
    ]) {
      final result = await paginator.paginate(config);
      final flattened = result.pages.expand((page) => page.elements).toList();
      expect(canonical(flattened), canonical(book.elements));
      expect(flattened.whereType<ImageElement>().map((e) => e.imageId),
          ['first-image', 'last-image']);
      expect(result.pages.every((page) => page.elements.isNotEmpty), isTrue);
      for (var i = 0; i < result.pages.length; i++) {
        final page = result.pages[i];
        final source = book.elements[page.start.elementIndex];
        final fragment = page.elements.first;
        if (source is ParagraphElement && fragment is ParagraphElement) {
          final suffix = source.text
              .replaceAll('\u00AD', '')
              .substring(page.start.textOffset);
          expect(suffix.startsWith(fragment.text.replaceAll('\u00AD', '')),
              isTrue);
        }
        if (i > 0)
          expect(result.pages[i - 1].start.compareTo(page.start), lessThan(0));
      }
    }
  });
  test('source anchor resolves to the page containing its text after reflow',
      () async {
    final prefix = List.filled(70, 'A short sentence. ').join();
    final book = document([
      TitleElement('Chapter'),
      ParagraphElement('${prefix}ANCHOR_UNIQUE_END final words.')
    ]);
    final position = ReaderPosition(1, prefix.length);
    final paginator = BookPaginator(book);
    for (final config in [
      layout(),
      layout(size: const Size(800, 360)),
      layout(fontSize: 30)
    ]) {
      final result = await paginator.paginate(config);
      final target = result.pages[result.pageForPosition(position)];
      expect(canonical(target.elements), contains('ANCHOR_UNIQUE_END'));
    }
  });
  test('explicit EPUB contents point to paragraphs without synthetic headings',
      () async {
    final book = document([
      ParagraphElement('First section.'),
      ParagraphElement('Target section.')
    ], chapters: [
      ChapterData(title: 'Contents label', elementIndex: 1, depth: 2)
    ]);
    final result = await BookPaginator(book).paginate(layout());
    expect(result.chapters.single.title, 'Contents label');
    expect(result.chapters.single.depth, 2);
    expect(canonical(result.pages[result.chapters.single.pageIndex].elements),
        contains('Targetsection.'));
  });
  test('empty documents and out-of-range positions do not crash', () async {
    final empty = await BookPaginator(document([])).paginate(layout());
    expect(empty.pages, isEmpty);
    expect(empty.pageForPosition(const ReaderPosition(999)), 0);
    final result = await BookPaginator(document([ParagraphElement('Text')]))
        .paginate(layout());
    expect(result.pageForPosition(const ReaderPosition(999)), 0);
  });
  test('cancelled layout does not return stale pages', () async {
    expect(
        () => BookPaginator(document([ParagraphElement('Text')]))
            .paginate(layout(), isCancelled: () => true),
        throwsA(isA<PaginationCancelled>()));
  });
  test('narrow viewports keep inset paragraphs readable', () async {
    final book = document(
        [ParagraphElement('A short quotation.', type: ParagraphType.cite)]);
    final result =
        await BookPaginator(book).paginate(layout(size: const Size(50, 180)));
    expect(
        canonical(result.pages.expand((p) => p.elements)), 'Ashortquotation.');
  });
}
