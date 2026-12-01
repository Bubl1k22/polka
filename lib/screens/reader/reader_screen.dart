import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_strings.dart';
import '../../services/fb2_parser.dart';
import '../../services/hyphenator.dart';
import '../../services/library_storage.dart';
import '../../services/reading_stats.dart';
import 'reader_themes.dart';
import 'widgets/bottom_navigation_menu.dart';
import 'widgets/settings_bottom_sheet.dart';

class _ChapterItem {
  final String title;
  final int pageIndex;

  const _ChapterItem({required this.title, required this.pageIndex});
}

class ReaderScreen extends StatefulWidget {
  final ParsedBook book;
  final double initialProgress;
  final ValueChanged<double> onProgressChanged;

  const ReaderScreen({
    super.key,
    required this.book,
    this.initialProgress = 0.0,
    required this.onProgressChanged,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WidgetsBindingObserver {
  final Set<int> _readPagesInSession = {};
  DateTime? _sessionStart;
  final PageController _controller = PageController();

  ReaderTheme _currentTheme = readerThemes[0];
  String _currentFontFamily = 'NotoSerif';
  double _fontSizeMultiplier = 0.8;
  double _lineHeight = 1.6;
  double _horizontalPadding = 20.0;
  bool _useSystemBrightness = true;
  double _brightnessValue = 0.8;

  final double _baseFontSize = 22.0;

  Timer? _rebuildDebounce;
  int _layoutGeneration = 0;
  final Map<int, String> _hyphenCache = {};

  TextStyle get _readerStyle => TextStyle(
    fontFamily: _currentFontFamily,
    fontSize: _baseFontSize * _fontSizeMultiplier,
    height: _lineHeight,
    letterSpacing: 0.15,
    color: _currentTheme.textColor,
  );

  TextStyle get _titleStyle => TextStyle(
    fontFamily: _currentFontFamily,
    fontSize: (_baseFontSize * _fontSizeMultiplier) * 1.5,
    height: 1.35,
    fontWeight: FontWeight.w700,
    color: _currentTheme.textColor,
  );

  TextStyle _styleForParagraph(ParagraphType type) {
    switch (type) {
      case ParagraphType.subtitle:
        return _readerStyle.copyWith(
          fontSize: (_baseFontSize * _fontSizeMultiplier) * 1.15,
          fontWeight: FontWeight.w700,
        );
      case ParagraphType.epigraph:
      case ParagraphType.cite:
        return _readerStyle.copyWith(
          fontStyle: FontStyle.italic,
          color: _currentTheme.textColor.withOpacity(0.85),
        );
      case ParagraphType.textAuthor:
        return _readerStyle.copyWith(
          fontStyle: FontStyle.italic,
          fontSize: (_baseFontSize * _fontSizeMultiplier) * 0.9,
          color: _currentTheme.textColor.withOpacity(0.75),
        );
      case ParagraphType.poem:
        return _readerStyle.copyWith(
          fontStyle: FontStyle.italic,
          height: (_lineHeight - 0.15).clamp(1.1, 2.2),
        );
      case ParagraphType.normal:
        return _readerStyle;
    }
  }

  TextAlign _alignForParagraph(ParagraphType type) {
    switch (type) {
      case ParagraphType.subtitle:
        return TextAlign.center;
      case ParagraphType.epigraph:
      case ParagraphType.textAuthor:
        return TextAlign.right;
      case ParagraphType.poem:
        return TextAlign.left;
      case ParagraphType.cite:
      case ParagraphType.normal:
        return TextAlign.justify;
    }
  }

  double _bottomSpacingForParagraph(ParagraphType type) {
    switch (type) {
      case ParagraphType.normal:
        return 4.0;
      case ParagraphType.poem:
        return 6.0;
      case ParagraphType.cite:
      case ParagraphType.epigraph:
        return 10.0;
      case ParagraphType.subtitle:
        return 20.0;
      default:
        return 10.0;
    }
  }

  String _formatParagraphText(ParagraphElement element) {
    if (element.type == ParagraphType.normal && !element.isContinuation) {
      return '\u00A0\u00A0\u00A0\u00A0${element.text}';
    }
    return element.text;
  }

  String _getHyphenatedText(int index, ParagraphElement element) {
    if (element.type != ParagraphType.normal &&
        element.type != ParagraphType.cite) {
      return element.text;
    }
    return _hyphenCache.putIfAbsent(
      index,
          () => RussianHyphenator.hyphenateText(element.text),
    );
  }

  bool showMenu = false;
  int currentPage = 0;
  double? _pendingProgressRatio;
  bool _settingsLoaded = false;

  List<List<BookElement>> _pages = [];
  List<_ChapterItem> _chapters = [];
  Set<int> _bookmarks = {};

  String get _bookKey => widget.book.filePath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionStart = DateTime.now();
    LibraryStorage.saveLastOpenedBookPath(widget.book.filePath);
    _loadSavedSettingsAndProgress();

    _controller.addListener(() {
      final page = _controller.page?.round() ?? 0;
      if (page != currentPage && page >= 0 && page < _pages.length) {
        setState(() {
          currentPage = page;
        });
        _savePageProgress(page);
        _notifyProgress(page);
        if (_readPagesInSession.add(page)) {
          ReadingStats.recordPageRead(bookTitle: widget.book.title);
        }
      }
    });
  }

  void _flushReadingTime() {
    if (_sessionStart == null) return;
    final elapsed = DateTime.now().difference(_sessionStart!).inSeconds;
    _sessionStart = null;
    ReadingStats.recordReadingTime(
      bookTitle: widget.book.title,
      seconds: elapsed,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _flushReadingTime();
    } else if (state == AppLifecycleState.resumed) {
      _sessionStart = DateTime.now();
    }
  }

  @override
  void dispose() {
    _flushReadingTime();
    WidgetsBinding.instance.removeObserver(this);
    _rebuildDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _notifyProgress(int page) {
    if (_pages.length <= 1) return;
    final progress = (page / (_pages.length - 1)).clamp(0.0, 1.0);
    widget.onProgressChanged(progress);
  }

  Future<void> _loadSavedSettingsAndProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final savedThemeName = prefs.getString('reader_theme_name');
    if (savedThemeName != null) {
      _currentTheme = readerThemes.firstWhere(
            (t) => t.name == savedThemeName,
        orElse: () => readerThemes[0],
      );
    }
    _currentFontFamily = prefs.getString('reader_font_family') ?? 'NotoSerif';
    _fontSizeMultiplier = prefs.getDouble('reader_font_size_multiplier') ?? 0.8;
    _lineHeight = prefs.getDouble('reader_line_height') ?? 1.6;
    _horizontalPadding = prefs.getDouble('reader_horizontal_padding') ?? 20.0;
    _useSystemBrightness = prefs.getBool('reader_use_system_brightness') ?? true;
    _brightnessValue = prefs.getDouble('reader_brightness_value') ?? 0.8;
    currentPage = prefs.getInt('progress_$_bookKey') ?? 0;

    final savedBookmarks = prefs.getStringList('bookmarks_$_bookKey') ?? [];
    _bookmarks = savedBookmarks.map((e) => int.tryParse(e)).whereType<int>().toSet();
    _settingsLoaded = true;

    if (mounted) {
      setState(() {});
      _calculateAllPages();
    }
  }

  Future<void> _savePageProgress(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('progress_$_bookKey', page);
  }

  Future<void> _saveBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = _bookmarks.toList()..sort();
    await prefs.setStringList(
      'bookmarks_$_bookKey',
      sorted.map((e) => e.toString()).toList(),
    );
  }

  void _toggleBookmark() {
    setState(() {
      if (_bookmarks.contains(currentPage)) {
        _bookmarks.remove(currentPage);
      } else {
        _bookmarks.add(currentPage);
      }
    });
    _saveBookmarks();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('reader_theme_name', _currentTheme.name);
    await prefs.setString('reader_font_family', _currentFontFamily);
    await prefs.setDouble('reader_font_size_multiplier', _fontSizeMultiplier);
    await prefs.setDouble('reader_line_height', _lineHeight);
    await prefs.setDouble('reader_horizontal_padding', _horizontalPadding);
    await prefs.setBool('reader_use_system_brightness', _useSystemBrightness);
    await prefs.setDouble('reader_brightness_value', _brightnessValue);
  }

  void _rebuildLayout() {
    if (_pages.length > 1 && _pendingProgressRatio == null) {
      _pendingProgressRatio = (currentPage / (_pages.length - 1)).clamp(0.0, 1.0);
    }
    _layoutGeneration++;
    _rebuildDebounce?.cancel();
    _rebuildDebounce = Timer(const Duration(milliseconds: 280), () {
      _calculateAllPages();
    });
  }

  Future<void> _calculateAllPages() async {
    if (!_settingsLoaded || !mounted) return;
    final generation = ++_layoutGeneration;

    final mq = MediaQuery.of(context);
    final maxWidth = mq.size.width - (_horizontalPadding * 2);
    final safeHeight = mq.size.height - mq.padding.top - mq.padding.bottom;
    final maxHeight = safeHeight - 84;

    final List<List<BookElement>> builtPages = [];
    final List<_ChapterItem> builtChapters = [];
    List<BookElement> currentPageElements = [];
    double usedHeight = 0;

    final bookTitlePainter = TextPainter(
      text: TextSpan(
        text: widget.book.title,
        style: TextStyle(
          fontFamily: _currentFontFamily,
          fontSize: 34,
          height: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    usedHeight += bookTitlePainter.height + 32;

    void finishPage() {
      if (currentPageElements.isNotEmpty) {
        builtPages.add(currentPageElements);
        currentPageElements = [];
        usedHeight = 0;
      }
    }

    final elements = widget.book.elements;

    for (int i = 0; i < elements.length; i++) {
      final element = elements[i];

      if (element is ParagraphElement) {
        String remainingText = _getHyphenatedText(i, element);
        bool isContinuation = false;
        final style = _styleForParagraph(element.type);
        final align = _alignForParagraph(element.type);
        final spacing = _bottomSpacingForParagraph(element.type);
        final horizontalInset = (element.type == ParagraphType.poem ||
            element.type == ParagraphType.cite ||
            element.type == ParagraphType.epigraph)
            ? 24.0
            : 0.0;
        final effectiveWidth = maxWidth - horizontalInset;

        while (remainingText.isNotEmpty) {
          final displayText = (element.type == ParagraphType.normal && !isContinuation)
              ? '\u00A0\u00A0\u00A0\u00A0$remainingText'
              : remainingText;

          final painter = TextPainter(
            text: TextSpan(text: displayText, style: style),
            textDirection: TextDirection.ltr,
            textAlign: align,
          )..layout(maxWidth: effectiveWidth);

          final neededHeight = painter.height + spacing;

          if (usedHeight + neededHeight <= maxHeight) {
            currentPageElements.add(
              ParagraphElement(
                remainingText,
                type: element.type,
                isContinuation: isContinuation,
              ),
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
                  .getPositionForOffset(Offset(effectiveWidth, lastLine.baseline))
                  .offset;

              final prefixLen =
              (element.type == ParagraphType.normal && !isContinuation) ? 4 : 0;
              splitIndex -= prefixLen;

              if (splitIndex > 0 && splitIndex < remainingText.length) {
                if (remainingText[splitIndex] != ' ') {
                  final lastSpace = remainingText.lastIndexOf(' ', splitIndex);
                  if (lastSpace > 0) splitIndex = lastSpace;
                }
              }

              if (splitIndex > 0 && splitIndex < remainingText.length) {
                final part1 = remainingText.substring(0, splitIndex).trimRight();
                final part2 = remainingText.substring(splitIndex).trimLeft();

                if (part1.isNotEmpty) {
                  currentPageElements.add(
                    ParagraphElement(
                      part1,
                      type: element.type,
                      isContinuation: isContinuation,
                    ),
                  );
                }
                finishPage();
                remainingText = part2;
                isContinuation = true;
                continue;
              }
            }

            if (currentPageElements.isNotEmpty) {
              finishPage();
            } else {
              currentPageElements.add(
                ParagraphElement(
                  remainingText,
                  type: element.type,
                  isContinuation: isContinuation,
                ),
              );
              finishPage();
              remainingText = '';
            }
          }
        }
      } else if (element is TitleElement) {
        final painter = TextPainter(
          text: TextSpan(text: element.text, style: _titleStyle),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: maxWidth);
        final elementHeight = painter.height + 36;

        if (usedHeight + elementHeight > maxHeight && currentPageElements.isNotEmpty) {
          finishPage();
        }
        if (element.text.trim().isNotEmpty) {
          builtChapters.add(_ChapterItem(
            title: element.text.trim(),
            pageIndex: builtPages.length,
          ));
        }
        currentPageElements.add(element);
        usedHeight += elementHeight;
      } else if (element is ImageElement) {
        const elementHeight = 252.0;
        if (usedHeight + elementHeight > maxHeight && currentPageElements.isNotEmpty) {
          finishPage();
        }
        currentPageElements.add(element);
        usedHeight += elementHeight;
      }

      if (i % 25 == 0) {
        await Future.delayed(Duration.zero);
        if (!mounted || generation != _layoutGeneration) return;
      }
    }

    finishPage();

    if (!mounted || generation != _layoutGeneration) return;

    if (_pendingProgressRatio != null && builtPages.length > 1) {
      currentPage = (_pendingProgressRatio! * (builtPages.length - 1))
          .round()
          .clamp(0, builtPages.length - 1);
      _pendingProgressRatio = null;
      _savePageProgress(currentPage);
    } else if (currentPage == 0 && widget.initialProgress > 0 && builtPages.length > 1) {
      currentPage = (widget.initialProgress * (builtPages.length - 1)).round();
    }

    if (builtPages.isNotEmpty && currentPage >= builtPages.length) {
      currentPage = builtPages.length - 1;
    }

    setState(() {
      _pages = builtPages;
      _chapters = builtChapters;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_controller.hasClients && _pages.isNotEmpty) {
        _controller.jumpToPage(currentPage);
      }
    });

    _notifyProgress(currentPage);
  }

  void _handleScreenTap(TapUpDetails details) {
    final width = MediaQuery.of(context).size.width;
    final dx = details.localPosition.dx;

    if (showMenu) {
      setState(() => showMenu = false);
      return;
    }

    if (dx < width * 0.25) {
      if (currentPage > 0 && _controller.hasClients) {
        _controller.previousPage(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } else if (dx > width * 0.75) {
      if (currentPage < _pages.length - 1 && _controller.hasClients) {
        _controller.nextPage(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } else {
      setState(() => showMenu = !showMenu);
    }
  }

  Widget _buildElement(BookElement element) {
    if (element is ParagraphElement) {
      final spacing = _bottomSpacingForParagraph(element.type);
      final leftPad = (element.type == ParagraphType.poem ||
          element.type == ParagraphType.cite ||
          element.type == ParagraphType.epigraph)
          ? 24.0
          : 0.0;

      return Padding(
        padding: EdgeInsets.only(bottom: spacing, left: leftPad),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            _formatParagraphText(element),
            textAlign: _alignForParagraph(element.type),
            style: _styleForParagraph(element.type),
          ),
        ),
      );
    }
    if (element is TitleElement) {
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 24),
        child: Text(element.text, style: _titleStyle),
      );
    }
    if (element is ImageElement) {
      final imageBytes = widget.book.images[element.imageId];
      if (imageBytes == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 220,
            child: Image.memory(imageBytes, fit: BoxFit.contain),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  String _pagePreview(int pageIndex) {
    if (pageIndex < 0 || pageIndex >= _pages.length) return '';
    for (final el in _pages[pageIndex]) {
      if (el is ParagraphElement && el.text.trim().isNotEmpty) {
        return el.text.replaceAll('\u00AD', '').trim();
      }
      if (el is TitleElement && el.text.trim().isNotEmpty) {
        return el.text.trim();
      }
    }
    return '';
  }

  void _showTocBottomSheet() {
    final isDark = _currentTheme.textColor.computeLuminance() > 0.5;
    int selectedTab = 0;

    int activeChapterIndex = -1;
    for (int i = 0; i < _chapters.length; i++) {
      if (_chapters[i].pageIndex <= currentPage) {
        activeChapterIndex = i;
      } else {
        break;
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final sortedBookmarks = _bookmarks.toList()..sort();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.65,
              decoration: BoxDecoration(
                color: _currentTheme.menuColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setSheetState(() => selectedTab = 0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selectedTab == 0
                                    ? const Color(0xFFFF7E35).withOpacity(0.18)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Text(
                                  '${AppStrings.t('Оглавление', 'Contents')} (${_chapters.length})',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: selectedTab == 0 ? FontWeight.w600 : FontWeight.w400,
                                    color: selectedTab == 0
                                        ? const Color(0xFFFF7E35)
                                        : _currentTheme.textColor.withOpacity(0.6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setSheetState(() => selectedTab = 1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selectedTab == 1
                                    ? const Color(0xFFFF7E35).withOpacity(0.18)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Text(
                                  '${AppStrings.t('Закладки', 'Bookmarks')} (${sortedBookmarks.length})',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: selectedTab == 1 ? FontWeight.w600 : FontWeight.w400,
                                    color: selectedTab == 1
                                        ? const Color(0xFFFF7E35)
                                        : _currentTheme.textColor.withOpacity(0.6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: isDark ? Colors.white12 : Colors.black12,
                  ),
                  Expanded(
                    child: selectedTab == 0
                        ? (_chapters.isEmpty
                        ? Center(
                      child: Text(
                        AppStrings.t('В этой книге нет глав', 'No chapters in this book'),
                        style: TextStyle(
                          color: _currentTheme.textColor.withOpacity(0.6),
                          fontSize: 15,
                        ),
                      ),
                    )
                        : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _chapters.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: 20,
                        endIndent: 20,
                        color: isDark ? Colors.white10 : Colors.black12,
                      ),
                      itemBuilder: (_, index) {
                        final chapter = _chapters[index];
                        final isActive = index == activeChapterIndex;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          title: Text(
                            chapter.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                              color: isActive
                                  ? const Color(0xFFFF7E35)
                                  : _currentTheme.textColor,
                            ),
                          ),
                          trailing: Text(
                            '${chapter.pageIndex + 1}',
                            style: TextStyle(
                              fontSize: 13,
                              color: isActive
                                  ? const Color(0xFFFF7E35)
                                  : _currentTheme.textColor.withOpacity(0.5),
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => showMenu = false);
                            if (_controller.hasClients) {
                              _controller.jumpToPage(chapter.pageIndex);
                            }
                          },
                        );
                      },
                    ))
                        : (sortedBookmarks.isEmpty
                        ? Center(
                      child: Text(
                        AppStrings.t('Пока нет закладок', 'No bookmarks yet'),
                        style: TextStyle(
                          color: _currentTheme.textColor.withOpacity(0.6),
                          fontSize: 15,
                        ),
                      ),
                    )
                        : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: sortedBookmarks.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: 20,
                        endIndent: 20,
                        color: isDark ? Colors.white10 : Colors.black12,
                      ),
                      itemBuilder: (_, index) {
                        final pageIdx = sortedBookmarks[index];
                        final preview = _pagePreview(pageIdx);

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          title: Text(
                            '${AppStrings.t('Страница', 'Page')} ${pageIdx + 1}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _currentTheme.textColor,
                            ),
                          ),
                          subtitle: preview.isEmpty
                              ? null
                              : Text(
                            preview,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: _currentTheme.textColor.withOpacity(0.6),
                            ),
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: _currentTheme.textColor.withOpacity(0.5),
                              size: 20,
                            ),
                            onPressed: () {
                              setState(() => _bookmarks.remove(pageIdx));
                              setSheetState(() {});
                              _saveBookmarks();
                            },
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => showMenu = false);
                            if (_controller.hasClients && pageIdx < _pages.length) {
                              _controller.jumpToPage(pageIdx);
                            }
                          },
                        );
                      },
                    )),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSettingsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return SettingsBottomSheet(
          currentTheme: _currentTheme,
          currentFontFamily: _currentFontFamily,
          fontSizeMultiplier: _fontSizeMultiplier,
          lineHeight: _lineHeight,
          horizontalPadding: _horizontalPadding,
          brightnessValue: _brightnessValue,
          useSystemBrightness: _useSystemBrightness,
          onThemeChanged: (theme) {
            setState(() => _currentTheme = theme);
            _saveSettings();
          },
          onFontFamilyChanged: (fontFamily) {
            setState(() => _currentFontFamily = fontFamily);
            _rebuildLayout();
            _saveSettings();
          },
          onLineHeightChanged: (value) {
            setState(() => _lineHeight = value);
            _rebuildLayout();
            _saveSettings();
          },
          onHorizontalPaddingChanged: (value) {
            setState(() => _horizontalPadding = value);
            _rebuildLayout();
            _saveSettings();
          },
          onBrightnessChanged: (value) {
            setState(() => _brightnessValue = value);
            _saveSettings();
          },
          onUseSystemBrightnessChanged: (value) {
            setState(() => _useSystemBrightness = value);
            _saveSettings();
          },
          onFontSizeIncrement: () {
            if (_fontSizeMultiplier < 2.0) {
              setState(() => _fontSizeMultiplier += 0.1);
              _rebuildLayout();
              _saveSettings();
            }
          },
          onFontSizeDecrement: () {
            if (_fontSizeMultiplier > 0.5) {
              setState(() => _fontSizeMultiplier -= 0.1);
              _rebuildLayout();
              _saveSettings();
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalPages = _pages.isEmpty ? null : _pages.length;
    final isDarkTheme = _currentTheme.textColor.computeLuminance() > 0.5;
    final isBookmarked = _bookmarks.contains(currentPage);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDarkTheme ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _currentTheme.backgroundColor,
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: _handleScreenTap,
          child: Stack(
            children: [
              SafeArea(
                child: _pages.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  physics: const BouncingScrollPhysics(),
                  itemBuilder: (context, index) {
                    final page = _pages[index];

                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        _horizontalPadding,
                        24,
                        _horizontalPadding,
                        50,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (index == 0)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 32),
                              child: Text(
                                widget.book.title,
                                style: TextStyle(
                                  fontFamily: _currentFontFamily,
                                  fontSize: 34,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  color: _currentTheme.textColor,
                                ),
                              ),
                            ),
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const NeverScrollableScrollPhysics(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: page.map(_buildElement).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Верхняя панель при открытом меню
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                top: showMenu ? 0 : -120,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 4,
                    bottom: 8,
                    left: 8,
                    right: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _currentTheme.menuColor,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: _currentTheme.textColor,
                          size: 22,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Text(
                          widget.book.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _currentTheme.textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: isBookmarked
                              ? const Color(0xFFFF7E35)
                              : _currentTheme.textColor,
                          size: 26,
                        ),
                        onPressed: _toggleBookmark,
                      ),
                    ],
                  ),
                ),
              ),

              Positioned(
                bottom: 28,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: showMenu ? 1 : 0.55,
                    child: Center(
                      child: Text(
                        totalPages == null
                            ? '... / ...'
                            : '${currentPage + 1} / $totalPages',
                        style: TextStyle(
                          fontFamily: _currentFontFamily,
                          fontSize: 14,
                          color: _currentTheme.textColor.withOpacity(0.6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              if (!_useSystemBrightness)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Colors.black.withOpacity(
                        (1.0 - _brightnessValue).clamp(0.0, 0.85),
                      ),
                    ),
                  ),
                ),

              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                bottom: showMenu ? 0 : -200,
                left: 0,
                right: 0,
                child: BottomNavigationMenu(
                  controller: _controller,
                  currentPage: currentPage,
                  totalPages: totalPages,
                  theme: _currentTheme,
                  isBookmarked: isBookmarked,
                  onTocPressed: _showTocBottomSheet,
                  onBookmarkPressed: _toggleBookmark,
                  onSettingsPressed: _showSettingsBottomSheet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}