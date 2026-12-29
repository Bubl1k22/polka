import 'package:flutter/material.dart';
import '../../../models/parsed_book.dart';
import '../../../services/reader/reader_typography.dart';
import '../../../widgets/book_image.dart';

/// The whole page scrolls when content (including its title) exceeds the viewport.
class ReaderPage extends StatelessWidget {
  final ParsedBook book;
  final int index;
  final List<BookElement> elements;
  final ReaderTypography typography;
  final double horizontalPadding;
  const ReaderPage(
      {super.key,
      required this.book,
      required this.index,
      required this.elements,
      required this.typography,
      required this.horizontalPadding});
  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.fromLTRB(horizontalPadding, 24, horizontalPadding, 50),
        child: SingleChildScrollView(
          key: ValueKey('reader-page-$index'),
          physics: const ClampingScrollPhysics(),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (index == 0)
              Padding(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: Text(book.title, style: typography.bookTitle)),
            ...elements.map(_element),
          ]),
        ),
      );
  Widget _element(BookElement element) {
    if (element is ParagraphElement) {
      return Padding(
          padding: EdgeInsets.only(
              bottom: typography.spacing(element.type),
              left: typography.inset(element.type)),
          child: SizedBox(
              width: double.infinity,
              child: Text(typography.paragraphText(element),
                  textAlign: typography.align(element.type),
                  style: typography.paragraph(element.type))));
    }
    if (element is TitleElement)
      return Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 24),
          child: Text(element.text, style: typography.title));
    if (element is ImageElement) {
      final bytes = book.images[element.imageId];
      if (bytes == null) return const SizedBox.shrink();
      return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(height: 220, child: BookImage(data: bytes))));
    }
    return const SizedBox.shrink();
  }
}
