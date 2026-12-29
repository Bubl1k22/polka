import 'package:flutter/material.dart';
import '../../models/parsed_book.dart';
import '../../models/reader_position.dart';
import '../hyphenator.dart';
import 'reader_typography.dart';

class ReaderLayout {
  final Size viewport;
  final EdgeInsets safePadding;
  final double horizontalPadding;
  final TextScaler textScaler;
  final ReaderTypography typography;
  const ReaderLayout(
      {required this.viewport,
      this.safePadding = EdgeInsets.zero,
      required this.horizontalPadding,
      this.textScaler = TextScaler.noScaling,
      required this.typography});
}

class BookPage {
  final List<BookElement> elements;
  final ReaderPosition start;
  BookPage(List<BookElement> elements, this.start)
      : elements = List.unmodifiable(elements);
}

class ReaderChapter {
  final String title;
  final int pageIndex;
  final int depth;
  const ReaderChapter(
      {required this.title, required this.pageIndex, this.depth = 0});
}

class ReaderPagination {
  final List<BookPage> pages;
  final List<ReaderChapter> chapters;
  ReaderPagination(List<BookPage> pages, List<ReaderChapter> chapters)
      : pages = List.unmodifiable(pages),
        chapters = List.unmodifiable(chapters);
  int pageForPosition(ReaderPosition position) {
    if (pages.isEmpty) return 0;
    var low = 0;
    var high = pages.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (pages[mid].start.compareTo(position) <= 0) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return (low - 1).clamp(0, pages.length - 1);
  }
}

class PaginationCancelled implements Exception {
  const PaginationCancelled();
}

/// Format-neutral pagination. The reader supplies typography and viewport;
/// tests exercise text continuity and source-position mapping through this interface.
class BookPaginator {
  final ParsedBook book;
  final Map<int, String> _hyphenCache = {};
  BookPaginator(this.book);
  String _plainText(String value) => value.replaceAll('\u00AD', '');
  String _getHyphenatedText(int index, ParagraphElement element) =>
      element.type != ParagraphType.normal && element.type != ParagraphType.cite
          ? element.text
          : _hyphenCache.putIfAbsent(
              index, () => RussianHyphenator.hyphenateText(element.text));
  Future<ReaderPagination> paginate(ReaderLayout layout,
      {bool Function()? isCancelled}) async {
    final maxWidth = (layout.viewport.width - (layout.horizontalPadding * 2))
        .clamp(1.0, double.infinity);
    final safeHeight = layout.viewport.height -
        layout.safePadding.top -
        layout.safePadding.bottom;
    final maxHeight = (safeHeight - 84).clamp(1.0, double.infinity);

    final List<List<BookElement>> builtPages = [];
    final builtPageStarts = <ReaderPosition>[];
    final List<ReaderChapter> builtChapters = [];
    List<BookElement> currentPageElements = [];
    ReaderPosition? pageStart;
    double usedHeight = 0;

    final bookTitlePainter = TextPainter(
      textScaler: layout.textScaler,
      text: TextSpan(
        text: book.title,
        style: TextStyle(
          fontFamily: layout.typography.fontFamily,
          fontSize: 34,
          height: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    usedHeight += bookTitlePainter.height + 32;
    bookTitlePainter.dispose();

    void addElement(BookElement element, ReaderPosition position) {
      pageStart ??= position;
      currentPageElements.add(element);
    }

    void finishPage() {
      if (currentPageElements.isNotEmpty) {
        builtPages.add(currentPageElements);
        builtPageStarts.add(pageStart!);
        currentPageElements = [];
        pageStart = null;
        usedHeight = 0;
      }
    }

    final elements = book.elements;

    for (int i = 0; i < elements.length; i++) {
      final element = elements[i];

      if (element is ParagraphElement) {
        String remainingText = _getHyphenatedText(i, element);
        bool isContinuation = false;
        int textOffset = 0;
        final style = layout.typography.paragraph(element.type);
        final align = layout.typography.align(element.type);
        final spacing = layout.typography.spacing(element.type);
        final horizontalInset = (element.type == ParagraphType.poem ||
                element.type == ParagraphType.cite ||
                element.type == ParagraphType.epigraph)
            ? 24.0
            : 0.0;
        final effectiveWidth =
            (maxWidth - horizontalInset).clamp(1.0, double.infinity);

        while (remainingText.isNotEmpty) {
          final displayText =
              (element.type == ParagraphType.normal && !isContinuation)
                  ? '\u00A0\u00A0\u00A0\u00A0$remainingText'
                  : remainingText;

          final painter = TextPainter(
            textScaler: layout.textScaler,
            text: TextSpan(text: displayText, style: style),
            textDirection: TextDirection.ltr,
            textAlign: align,
          )..layout(maxWidth: effectiveWidth);
          try {
            final neededHeight = painter.height + spacing;

            if (usedHeight + neededHeight <= maxHeight) {
              addElement(
                ParagraphElement(
                  remainingText,
                  type: element.type,
                  isContinuation: isContinuation,
                ),
                ReaderPosition(i, textOffset),
              );
              usedHeight += neededHeight;
              remainingText = '';
            } else {
              final availableHeight = maxHeight - usedHeight;
              final lines = painter.computeLineMetrics();

              double h = 0;
              int fittingLines = 0;
              for (final line in lines) {
                if (h + line.height <= availableHeight) {
                  h += line.height;
                  fittingLines++;
                } else {
                  break;
                }
              }

              if (fittingLines > 0 && fittingLines < lines.length) {
                final lastLine = lines[fittingLines - 1];
                int splitIndex = painter
                    .getPositionForOffset(
                        Offset(effectiveWidth, lastLine.baseline))
                    .offset;

                final prefixLen =
                    (element.type == ParagraphType.normal && !isContinuation)
                        ? 4
                        : 0;
                splitIndex -= prefixLen;

                if (splitIndex > 0 && splitIndex < remainingText.length) {
                  if (remainingText[splitIndex] != ' ') {
                    final lastSpace =
                        remainingText.lastIndexOf(' ', splitIndex);
                    if (lastSpace > 0) splitIndex = lastSpace;
                  }
                }

                if (splitIndex > 0 && splitIndex < remainingText.length) {
                  final part1 =
                      remainingText.substring(0, splitIndex).trimRight();
                  final part2 = remainingText.substring(splitIndex).trimLeft();

                  if (part1.isNotEmpty) {
                    addElement(
                      ParagraphElement(
                        part1,
                        type: element.type,
                        isContinuation: isContinuation,
                      ),
                      ReaderPosition(i, textOffset),
                    );
                  }
                  finishPage();
                  textOffset += _plainText(remainingText).length -
                      _plainText(part2).length;
                  remainingText = part2;
                  isContinuation = true;
                  continue;
                }
              }

              if (currentPageElements.isNotEmpty) {
                finishPage();
              } else {
                addElement(
                  ParagraphElement(
                    remainingText,
                    type: element.type,
                    isContinuation: isContinuation,
                  ),
                  ReaderPosition(i, textOffset),
                );
                finishPage();
                remainingText = '';
              }
            }
          } finally {
            painter.dispose();
          }
        }
      } else if (element is TitleElement) {
        final painter = TextPainter(
          textScaler: layout.textScaler,
          text: TextSpan(text: element.text, style: layout.typography.title),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: maxWidth);
        final elementHeight = painter.height + 36;
        painter.dispose();

        if (usedHeight + elementHeight > maxHeight &&
            currentPageElements.isNotEmpty) {
          finishPage();
        }
        if (element.text.trim().isNotEmpty) {
          builtChapters.add(ReaderChapter(
            title: element.text.trim(),
            pageIndex: builtPages.length,
          ));
        }
        addElement(element, ReaderPosition(i));
        usedHeight += elementHeight;
      } else if (element is ImageElement) {
        const elementHeight = 252.0;
        if (usedHeight + elementHeight > maxHeight &&
            currentPageElements.isNotEmpty) {
          finishPage();
        }
        addElement(element, ReaderPosition(i));
        usedHeight += elementHeight;
      }

      if (i % 25 == 0) {
        await Future.delayed(Duration.zero);
        if (isCancelled?.call() ?? false) throw const PaginationCancelled();
      }
    }

    finishPage();

    if (isCancelled?.call() ?? false) throw const PaginationCancelled();

    final pages = [
      for (var i = 0; i < builtPages.length; i++)
        BookPage(builtPages[i], builtPageStarts[i])
    ];
    final mapping = ReaderPagination(pages, const []);
    if (book.chapters.isNotEmpty) {
      builtChapters.clear();
      for (final chapter in book.chapters) {
        if (chapter.elementIndex < 0 || chapter.elementIndex >= elements.length)
          continue;
        builtChapters.add(ReaderChapter(
            title: chapter.title,
            pageIndex:
                mapping.pageForPosition(ReaderPosition(chapter.elementIndex)),
            depth: chapter.depth));
      }
    }
    return ReaderPagination(pages, builtChapters);
  }
}
