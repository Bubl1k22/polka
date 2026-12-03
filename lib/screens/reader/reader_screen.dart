import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_strings.dart';
import '../../models/reader_position.dart';
import '../../models/parsed_book.dart';
import '../../services/reader/book_paginator.dart';
import '../../services/reader/reader_typography.dart';
import '../../services/library_storage.dart';
import '../../services/reading_stats.dart';
import '../../widgets/quote_share_sheet.dart';
import 'reader_themes.dart';
import 'widgets/bottom_navigation_menu.dart';
import 'widgets/settings_bottom_sheet.dart';
import 'widgets/reader_page.dart';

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
  String _selectedText = '';
  Offset? _pointerDownPos;
  DateTime? _pointerDownTime;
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
  Size? _viewportSize;
  EdgeInsets? _viewportPadding;
  TextScaler? _textScaler;
  late final BookPaginator _paginator = BookPaginator(widget.book);
  ReaderPagination? _pagination;
  ReaderTypography get _typography => ReaderTypography(
      fontFamily: _currentFontFamily,
      fontSize: _baseFontSize * _fontSizeMultiplier,
      lineHeight: _lineHeight,
      textColor: _currentTheme.textColor);

  bool showMenu = false;
  int currentPage = 0;
  ReaderPosition? _position;
  bool _isPaginating = true;
  bool _settingsLoaded = false;

  List<List<BookElement>> _pages = [];
  List<ReaderChapter> _chapters = [];
  List<ReaderPosition> _pageStarts = [];
  final Set<ReaderPosition> _bookmarks = {};
  final Set<int> _legacyBookmarkPages = {};

  String get _bookKey => widget.book.filePath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionStart = DateTime.now();
    LibraryStorage.saveLastOpenedBookPath(widget.book.filePath);
    _loadSavedSettingsAndProgress();

    _controller.addListener(() {
      if (_isPaginating || !_controller.hasClients) return;
      final page = _controller.page?.round() ?? 0;
      if (page != currentPage && page >= 0 && page < _pages.length) {
        setState(() {
          currentPage = page;
          _position = _pageStarts[page];
        });
        _savePageProgress(page);
        _notifyProgress(page);
        if (_readPagesInSession.add(page)) {
          ReadingStats.recordPageRead(bookTitle: widget.book.title);
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mq = MediaQuery.of(context);
    if (_viewportSize != mq.size ||
        _viewportPadding != mq.padding ||
        _textScaler != mq.textScaler) {
      _viewportSize = mq.size;
      _viewportPadding = mq.padding;
      _textScaler = mq.textScaler;
      if (_settingsLoaded) _rebuildLayout();
    }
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
    if (_pages.isEmpty) return;
    final progress =
        _pages.length == 1 ? 1.0 : (page / (_pages.length - 1)).clamp(0.0, 1.0);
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
    _useSystemBrightness =
        prefs.getBool('reader_use_system_brightness') ?? true;
    _brightnessValue = prefs.getDouble('reader_brightness_value') ?? 0.8;
    currentPage = prefs.getInt('progress_$_bookKey') ?? 0;
    final savedPosition = prefs.getString('reader_position_$_bookKey');
    if (savedPosition != null) {
      final position = ReaderPosition.tryParse(savedPosition);
      if (position != null && _isValidPosition(position)) _position = position;
    }

    final savedBookmarks = prefs.getStringList('bookmarks_$_bookKey') ?? [];
    for (final value in savedBookmarks) {
      final position = ReaderPosition.tryParse(value);
      if (position != null && _isValidPosition(position)) {
        _bookmarks.add(position);
      } else {
        final legacyPage = int.tryParse(value);
        if (legacyPage != null && legacyPage >= 0) {
          _legacyBookmarkPages.add(legacyPage);
        }
      }
    }
    _settingsLoaded = true;

    if (mounted) {
      setState(() {});
      _calculateAllPages();
    }
  }

  Future<void> _savePageProgress(int page) async {
    final position = _position;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('progress_$_bookKey', page);
    if (position != null) {
      await prefs.setString('reader_position_$_bookKey', position.encode());
    }
  }

  Future<void> _saveBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = _bookmarks.toList()..sort();
    await prefs.setStringList(
      'bookmarks_$_bookKey',
      [
        ...sorted.map((position) => position.encode()),
        ...(_legacyBookmarkPages.toList()..sort())
            .map((page) => page.toString())
      ],
    );
  }

  void _toggleBookmark() {
    if (_pageStarts.isEmpty) return;
    final existing = _bookmarks
        .where((position) => _pageForPosition(position) == currentPage)
        .toList();
    setState(() {
      if (existing.isNotEmpty) {
        _bookmarks.removeAll(existing);
      } else {
        _bookmarks.add(_pageStarts[currentPage]);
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
    _isPaginating = true;
    _layoutGeneration++;
    _rebuildDebounce?.cancel();
    _rebuildDebounce = Timer(const Duration(milliseconds: 280), () {
      _calculateAllPages();
    });
  }

  Future<void> _calculateAllPages() async {
    if (!_settingsLoaded || !mounted) return;
    _isPaginating = true;
    final generation = ++_layoutGeneration;
    final mq = MediaQuery.of(context);
    ReaderPagination result;
    try {
      result = await _paginator.paginate(
          ReaderLayout(
              viewport: mq.size,
              safePadding: mq.padding,
              horizontalPadding: _horizontalPadding,
              textScaler: mq.textScaler,
              typography: _typography),
          isCancelled: () => !mounted || generation != _layoutGeneration);
    } on PaginationCancelled {
      return;
    }
    if (!mounted || generation != _layoutGeneration) return;
    _pagination = result;
    final builtPages = result.pages.map((page) => page.elements).toList();
    _pageStarts = result.pages.map((page) => page.start).toList();
    if (_position != null) {
      currentPage = _pageForPosition(_position!);
    } else if (currentPage == 0 &&
        widget.initialProgress > 0 &&
        builtPages.length > 1) {
      currentPage = (widget.initialProgress * (builtPages.length - 1)).round();
    }

    if (builtPages.isNotEmpty) {
      currentPage = currentPage.clamp(0, builtPages.length - 1);
      _position ??= _pageStarts[currentPage];
    }
    if (_legacyBookmarkPages.isNotEmpty && builtPages.isNotEmpty) {
      var migrated = false;
      for (final page in _legacyBookmarkPages.toList()) {
        if (page < _pageStarts.length) {
          _bookmarks.add(_pageStarts[page]);
          _legacyBookmarkPages.remove(page);
          migrated = true;
        }
      }
      if (migrated) _saveBookmarks();
    }

    setState(() {
      _pages = builtPages;
      _chapters = result.chapters;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _layoutGeneration) return;
      if (_controller.hasClients && _pages.isNotEmpty) {
        _controller.jumpToPage(currentPage);
        _savePageProgress(currentPage);
      }
      _isPaginating = false;
      _notifyProgress(currentPage);
    });
  }

  void _handleScreenTap(Offset globalPosition) {
    final width = MediaQuery.of(context).size.width;
    final dx = globalPosition.dx;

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

  String _plainText(String text) => text.replaceAll('\u00AD', '');

  String _sourceText(int index) {
    final element = widget.book.elements[index];
    if (element is ParagraphElement) return _plainText(element.text);
    if (element is TitleElement) return _plainText(element.text);
    return '';
  }

  bool _isValidPosition(ReaderPosition position) =>
      position.elementIndex < widget.book.elements.length &&
      position.textOffset <= _sourceText(position.elementIndex).length;

  int _pageForPosition(ReaderPosition position) =>
      _pagination?.pageForPosition(position) ?? 0;

  String _positionPreview(ReaderPosition position) =>
      _sourceText(position.elementIndex).substring(position.textOffset).trim();

  void _jumpToPosition(ReaderPosition position) {
    final page = _pageForPosition(position);
    setState(() {
      _position = position;
      currentPage = page;
      showMenu = false;
    });
    if (_controller.hasClients) _controller.jumpToPage(page);
    _savePageProgress(page);
    _notifyProgress(page);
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
            final sortedBookmarks = <({ReaderPosition? position, int page})>[
              for (final position in _bookmarks)
                (position: position, page: _pageForPosition(position)),
              for (final page in _legacyBookmarkPages)
                (position: null, page: page),
            ]..sort((a, b) => a.page.compareTo(b.page));

            return Material(
              color: _currentTheme.menuColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.65,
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedTab == 0
                                      ? const Color(0xFFFF7E35)
                                          .withOpacity(0.18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Center(
                                  child: Text(
                                    '${AppStrings.t('Оглавление', 'Contents')} (${_chapters.length})',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selectedTab == 0
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: selectedTab == 0
                                          ? const Color(0xFFFF7E35)
                                          : _currentTheme.textColor
                                              .withOpacity(0.6),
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedTab == 1
                                      ? const Color(0xFFFF7E35)
                                          .withOpacity(0.18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Center(
                                  child: Text(
                                    '${AppStrings.t('Закладки', 'Bookmarks')} (${sortedBookmarks.length})',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selectedTab == 1
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: selectedTab == 1
                                          ? const Color(0xFFFF7E35)
                                          : _currentTheme.textColor
                                              .withOpacity(0.6),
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
                                    AppStrings.t('В этой книге нет глав',
                                        'No chapters in this book'),
                                    style: TextStyle(
                                      color: _currentTheme.textColor
                                          .withOpacity(0.6),
                                      fontSize: 15,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  itemCount: _chapters.length,
                                  separatorBuilder: (_, __) => Divider(
                                    height: 1,
                                    indent: 20,
                                    endIndent: 20,
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.black12,
                                  ),
                                  itemBuilder: (_, index) {
                                    final chapter = _chapters[index];
                                    final isActive =
                                        index == activeChapterIndex;

                                    return ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 4,
                                      ),
                                      title: Text(
                                        chapter.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: isActive
                                              ? FontWeight.w600
                                              : FontWeight.w400,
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
                                              : _currentTheme.textColor
                                                  .withOpacity(0.5),
                                        ),
                                      ),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        setState(() => showMenu = false);
                                        if (_controller.hasClients) {
                                          _controller
                                              .jumpToPage(chapter.pageIndex);
                                        }
                                      },
                                    );
                                  },
                                ))
                          : (sortedBookmarks.isEmpty
                              ? Center(
                                  child: Text(
                                    AppStrings.t('Пока нет закладок',
                                        'No bookmarks yet'),
                                    style: TextStyle(
                                      color: _currentTheme.textColor
                                          .withOpacity(0.6),
                                      fontSize: 15,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  itemCount: sortedBookmarks.length,
                                  separatorBuilder: (_, __) => Divider(
                                    height: 1,
                                    indent: 20,
                                    endIndent: 20,
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.black12,
                                  ),
                                  itemBuilder: (_, index) {
                                    final entry = sortedBookmarks[index];
                                    final position = entry.position;
                                    final pageIdx = entry.page;
                                    final preview = position == null
                                        ? AppStrings.t(
                                            'Старая закладка — исходное место недоступно',
                                            'Legacy bookmark — original location unavailable')
                                        : _positionPreview(position);

                                    return ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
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
                                                color: _currentTheme.textColor
                                                    .withOpacity(0.6),
                                              ),
                                            ),
                                      trailing: IconButton(
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          color: _currentTheme.textColor
                                              .withOpacity(0.5),
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          setState(() => position == null
                                              ? _legacyBookmarkPages
                                                  .remove(pageIdx)
                                              : _bookmarks.remove(position));
                                          setSheetState(() {});
                                          _saveBookmarks();
                                        },
                                      ),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        if (_pageStarts.isEmpty) return;
                                        _jumpToPosition(position ??
                                            _pageStarts[pageIdx.clamp(
                                                0, _pageStarts.length - 1)]);
                                      },
                                    );
                                  },
                                )),
                    ),
                  ],
                ),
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

  void _showQuoteSheet(String text) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => QuoteShareSheet(
        quoteText: text,
        bookTitle: widget.book.title,
        author: widget.book.author,
      ),
    );
  }
  Widget _buildToolbarButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectablePage(Widget child) => Theme(
                              data: Theme.of(context).copyWith(
                                textSelectionTheme: TextSelectionThemeData(
                                  selectionColor: const Color(0xFFFF7E35).withOpacity(0.25),
                                  selectionHandleColor: const Color(0xFFFF7E35),
                                  cursorColor: const Color(0xFFFF7E35),
                                ),
                              ),
                              child: SelectionArea(
                                onSelectionChanged: (content) {
                                  _selectedText = content?.plainText ?? '';
                                },
                                contextMenuBuilder: (context, selectableRegionState) {
                                  final anchors = selectableRegionState.contextMenuAnchors;
                                  return TextSelectionToolbar(
                                    anchorAbove: anchors.primaryAnchor,
                                    anchorBelow: anchors.secondaryAnchor ?? anchors.primaryAnchor,
                                    toolbarBuilder: (context, child) {
                                      return Material(
                                        color: const Color(0xFF1E1E20),
                                        elevation: 8,
                                        shadowColor: Colors.black54,
                                        borderRadius: BorderRadius.circular(14),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: Colors.white.withOpacity(0.08),
                                            ),
                                          ),
                                          child: child,
                                        ),
                                      );
                                    },
                                    children: [
                                      _buildToolbarButton(
                                        icon: Icons.format_quote_rounded,
                                        label: AppStrings.t('Цитата', 'Quote'),
                                        color: const Color(0xFFFF7E35),
                                        onTap: () {
                                          final text = _selectedText.trim();
                                          selectableRegionState.hideToolbar();
                                          if (text.isNotEmpty) {
                                            _showQuoteSheet(text);
                                          }
                                        },
                                      ),
                                      _buildToolbarButton(
                                        icon: Icons.copy_rounded,
                                        label: AppStrings.t('Копировать', 'Copy'),
                                        color: Colors.white,
                                        onTap: () {
                                          final clean = _selectedText.replaceAll('\u00AD', '').trim();
                                          selectableRegionState.hideToolbar();
                                          if (clean.isNotEmpty) {
                                            Clipboard.setData(ClipboardData(text: clean));
                                            HapticFeedback.lightImpact();
                                          }
                                        },
                                      ),
                                    ],
                                  );
                                },
child: child,
),
);

  @override
  Widget build(BuildContext context) {
    final totalPages = _pages.isEmpty ? null : _pages.length;
    final isDarkTheme = _currentTheme.textColor.computeLuminance() > 0.5;
    final isBookmarked = _bookmarks.any(
      (position) => _pageForPosition(position) == currentPage,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            isDarkTheme ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _currentTheme.backgroundColor,
        body: Stack(
            children: [
              SafeArea(
                child: _pages.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : Listener(
                        behavior: HitTestBehavior.translucent,
                        onPointerDown: (event) {
                          _pointerDownPos = event.position;
                          _pointerDownTime = DateTime.now();
                        },
                        onPointerUp: (event) {
                          if (_pointerDownPos == null || _pointerDownTime == null) return;
                          final distance = (event.position - _pointerDownPos!).distance;
                          final elapsed = DateTime.now().difference(_pointerDownTime!).inMilliseconds;
                          _pointerDownPos = null;
                          _pointerDownTime = null;
                          if (distance > 12 || elapsed > 260) return;
                          if (_selectedText.isNotEmpty) return;
                          _handleScreenTap(event.position);
                        },
                        child: PageView.builder(
                        controller: _controller,
                        itemCount: _pages.length,
                        physics: const BouncingScrollPhysics(),
                        itemBuilder: (context, index) {
                          final page = _pages[index];

                          return _buildSelectablePage(ReaderPage(
                              book: widget.book,
                              index: index,
                              elements: page,
                              typography: _typography,
                              horizontalPadding: _horizontalPadding));
                        },
                      ),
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
    );
  }
}
