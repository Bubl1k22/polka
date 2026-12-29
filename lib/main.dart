import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'constants/app_colors.dart';
import 'constants/app_strings.dart';
import 'screens/main_navigation.dart';
import 'screens/reader/reader_screen.dart';
import 'models/parsed_book.dart';
import 'services/books/book_loader.dart';
import 'services/books/book_decoder.dart';
import 'services/library_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStrings.load();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  final prefs = await SharedPreferences.getInstance();
  await SystemChrome.setEnabledSystemUIMode(
    prefs.getBool('settings_full_screen') ?? false
        ? SystemUiMode.immersiveSticky
        : SystemUiMode.edgeToEdge,
  );

  runApp(const PolkaApp());
}

class PolkaApp extends StatefulWidget {
  final BookLoader bookLoader;
  const PolkaApp({super.key, this.bookLoader = const BookLoader()});

  @override
  State<PolkaApp> createState() => _PolkaAppState();
}

class _PolkaAppState extends State<PolkaApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  final List<ParsedBook> _books = [];
  Set<String> _favoritePaths = {};
  Set<String> _trashPaths = {};
  Map<String, double> _progressMap = {};
  Map<String, List<String>> _collections = {};

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  void _showSnackBar(String message, {bool isError = false}) {
    _scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
            ),
          ),
          backgroundColor:
              isError ? const Color(0xFF4A1C1C) : AppColors.cardBackground,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isError ? Colors.redAccent : AppColors.divider,
              width: 1,
            ),
          ),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: Duration(seconds: isError ? 4 : 2),
        ),
      );
  }

  Future<void> _loadLibrary() async {
    final paths = await LibraryStorage.getSavedBookPaths();
    final favorites = await LibraryStorage.getFavoritePaths();
    final trash = await LibraryStorage.getTrashPaths();
    final progress = await LibraryStorage.getAllProgress(paths);
    final collections = await LibraryStorage.getCollections();
    final openLastBook = await LibraryStorage.getOpenLastBookOnStart();
    final lastBookPath = await LibraryStorage.getLastOpenedBookPath();
    final loadedBooks = <ParsedBook>[];

    for (final path in paths) {
      final file = File(path);
      if (!await file.exists()) continue;
      try {
        final bytes = await file.readAsBytes();
        loadedBooks.add(widget.bookLoader.load(bytes, filePath: path));
      } catch (e) {
        debugPrint('Ошибка загрузки книги $path: $e');
      }
    }

    if (!mounted) return;

    setState(() {
      _books.addAll(loadedBooks);
      _favoritePaths = favorites;
      _trashPaths = trash;
      _progressMap = progress;
      _collections = collections;
    });

    if (openLastBook && lastBookPath != null && !trash.contains(lastBookPath)) {
      final matching = loadedBooks.where((b) => b.filePath == lastBookPath);
      if (matching.isNotEmpty) {
        final bookToOpen = matching.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _navigatorKey.currentState?.push(
            MaterialPageRoute(
              builder: (_) => ReaderScreen(
                book: bookToOpen,
                initialProgress: _getProgress(bookToOpen),
                onProgressChanged: (val) => _updateProgress(bookToOpen, val),
              ),
            ),
          );
        });
      }
    }
  }

  Future<void> _addBook(String sourcePath) async {
    try {
      final sourceBytes = await File(sourcePath).readAsBytes();
      final preview = widget.bookLoader.load(sourceBytes, filePath: sourcePath);

      if (preview.elements.isEmpty) {
        throw const FormatException('Empty book content');
      }

      final newTitle = preview.title.trim().toLowerCase();
      final newAuthor = preview.author.trim().toLowerCase();

      final existingIndex = _books.indexWhere(
        (b) =>
            b.title.trim().toLowerCase() == newTitle &&
            b.author.trim().toLowerCase() == newAuthor,
      );

      if (existingIndex != -1) {
        final existing = _books[existingIndex];
        if (_trashPaths.contains(existing.filePath)) {
          _restoreFromTrash(existing);
          _showSnackBar(
            AppStrings.t(
              'Книга «${existing.title}» восстановлена из корзины',
              'Book "${existing.title}" restored from trash',
            ),
          );
        } else {
          _showSnackBar(
            AppStrings.t(
              'Книга «${existing.title}» уже есть на полке',
              'Book "${existing.title}" is already in your library',
            ),
          );
        }
        return;
      }

      final savedPath = await LibraryStorage.importBookFile(sourcePath,
          extension: preview.format.extension);
      final parsed = preview.withFilePath(savedPath);

      if (!mounted) return;
      setState(() {
        _books.add(parsed);
        _progressMap[savedPath] = 0.0;
      });

      _showSnackBar(
        AppStrings.t(
          'Книга «${parsed.title}» добавлена',
          'Book "${parsed.title}" added',
        ),
      );
    } catch (e) {
      debugPrint('Ошибка импорта книги: $e');
      _showSnackBar(
        AppStrings.t(
          e is BookLoadException && e.reason == BookLoadFailure.encryptedBook
              ? 'Книги EPUB с зашифрованным содержимым не поддерживаются'
              : 'Не удалось открыть книгу. Поддерживаются FB2, FB2 ZIP и EPUB',
          e is BookLoadException && e.reason == BookLoadFailure.encryptedBook
              ? 'EPUB books with encrypted content are not supported'
              : 'Failed to open book. Supported formats: FB2, FB2 ZIP and EPUB',
        ),
        isError: true,
      );
    }
  }

  void _moveToTrash(ParsedBook book) {
    setState(() {
      _trashPaths.add(book.filePath);
    });
    LibraryStorage.saveTrashPaths(_trashPaths);
  }

  void _restoreFromTrash(ParsedBook book) {
    setState(() {
      _trashPaths.remove(book.filePath);
    });
    LibraryStorage.saveTrashPaths(_trashPaths);
  }

  Future<void> _deletePermanently(ParsedBook book) async {
    await LibraryStorage.deleteBookPermanently(book.filePath);
    setState(() {
      _books.removeWhere((b) => b.filePath == book.filePath);
      _favoritePaths.remove(book.filePath);
      _trashPaths.remove(book.filePath);
      _progressMap.remove(book.filePath);
      for (final list in _collections.values) {
        list.remove(book.filePath);
      }
    });
    LibraryStorage.saveCollections(_collections);
  }

  Future<void> _emptyTrash() async {
    final trashed =
        _books.where((b) => _trashPaths.contains(b.filePath)).toList();
    for (final book in trashed) {
      await LibraryStorage.deleteBookPermanently(book.filePath);
    }
    setState(() {
      _books.removeWhere((b) => _trashPaths.contains(b.filePath));
      _favoritePaths.removeWhere((p) => _trashPaths.contains(p));
      _progressMap.removeWhere((p, _) => _trashPaths.contains(p));
      for (final list in _collections.values) {
        list.removeWhere((p) => _trashPaths.contains(p));
      }
      _trashPaths.clear();
    });
    LibraryStorage.saveCollections(_collections);
  }

  void _createCollection(String name) {
    if (_collections.containsKey(name)) return;
    setState(() {
      _collections[name] = [];
    });
    LibraryStorage.saveCollections(_collections);
  }

  void _deleteCollection(String name) {
    setState(() {
      _collections.remove(name);
    });
    LibraryStorage.saveCollections(_collections);
  }

  void _toggleBookInCollection(String collectionName, String bookPath) {
    setState(() {
      final list = _collections.putIfAbsent(collectionName, () => []);
      if (list.contains(bookPath)) {
        list.remove(bookPath);
      } else {
        list.add(bookPath);
      }
    });
    LibraryStorage.saveCollections(_collections);
  }

  void _updateProgress(ParsedBook book, double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    setState(() {
      _progressMap[book.filePath] = clamped;
    });
    LibraryStorage.saveProgress(book.filePath, clamped);
  }

  void _toggleFavorite(ParsedBook book) {
    setState(() {
      if (_favoritePaths.contains(book.filePath)) {
        _favoritePaths.remove(book.filePath);
      } else {
        _favoritePaths.add(book.filePath);
      }
    });
    LibraryStorage.saveFavoritePaths(_favoritePaths);
  }

  bool _isFavorite(ParsedBook book) => _favoritePaths.contains(book.filePath);

  double _getProgress(ParsedBook book) => _progressMap[book.filePath] ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final activeBooks =
        _books.where((b) => !_trashPaths.contains(b.filePath)).toList();
    final favoriteBooks =
        activeBooks.where((b) => _favoritePaths.contains(b.filePath)).toList();
    final trashedBooks =
        _books.where((b) => _trashPaths.contains(b.filePath)).toList();

    return ValueListenableBuilder<String>(
      valueListenable: AppStrings.lang,
      builder: (_, __, ___) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          scaffoldMessengerKey: _scaffoldMessengerKey,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: AppColors.background,
            fontFamily: 'Unbounded',
            useMaterial3: true,
          ),
          home: MainNavigationScreen(
            books: activeBooks,
            favoriteBooks: favoriteBooks,
            trashedBooks: trashedBooks,
            collections: _collections,
            onCreateCollection: _createCollection,
            onDeleteCollection: _deleteCollection,
            onToggleBookInCollection: _toggleBookInCollection,
            onAddBook: _addBook,
            onDeleteBook: _moveToTrash,
            onRestoreBook: _restoreFromTrash,
            onDeletePermanently: _deletePermanently,
            onEmptyTrash: _emptyTrash,
            onToggleFavorite: _toggleFavorite,
            isFavorite: _isFavorite,
            getProgress: _getProgress,
            onProgressChanged: _updateProgress,
          ),
        );
      },
    );
  }
}
