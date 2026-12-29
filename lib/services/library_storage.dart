import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LibraryStorage {
  static const _booksKey = 'saved_book_paths';
  static const _favoritesKey = 'favorite_book_paths';
  static const _trashKey = 'trash_book_paths';
  static const _progressPrefix = 'book_progress_';
  static const _readerPagePrefix = 'progress_';
  static const _readerPositionPrefix = 'reader_position_';
  static const _readerBookmarksPrefix = 'bookmarks_';
  static const _lastBookKey = 'last_opened_book_path';
  static const _openLastBookKey = 'settings_open_last_book';
  static const _collectionsKey = 'book_collections';

  static int _importSequence = 0;
  static Future<String> importBookFile(String sourcePath,
      {String extension = 'fb2'}) async {
    if (!RegExp(r'^[a-z0-9]+$').hasMatch(extension))
      throw const FormatException('Invalid book extension');
    final appDir = await getApplicationDocumentsDirectory();
    final booksDir = Directory('${appDir.path}/books');
    if (!await booksDir.exists()) {
      await booksDir.create(recursive: true);
    }

    final fileName =
        '${DateTime.now().microsecondsSinceEpoch}-${_importSequence++}.$extension';
    final savedFile = await File(sourcePath).copy('${booksDir.path}/$fileName');

    final prefs = await SharedPreferences.getInstance();
    final paths = prefs.getStringList(_booksKey) ?? [];
    paths.add(savedFile.path);
    await prefs.setStringList(_booksKey, paths);

    return savedFile.path;
  }

  static Future<void> deleteBookPermanently(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();

    final paths = prefs.getStringList(_booksKey) ?? [];
    paths.remove(filePath);
    await prefs.setStringList(_booksKey, paths);

    final favs = prefs.getStringList(_favoritesKey) ?? [];
    favs.remove(filePath);
    await prefs.setStringList(_favoritesKey, favs);

    final trash = prefs.getStringList(_trashKey) ?? [];
    trash.remove(filePath);
    await prefs.setStringList(_trashKey, trash);

    await prefs.remove('$_progressPrefix$filePath');
    await prefs.remove('$_readerPagePrefix$filePath');
    await prefs.remove('$_readerPositionPrefix$filePath');
    await prefs.remove('$_readerBookmarksPrefix$filePath');

    if (prefs.getString(_lastBookKey) == filePath) {
      await prefs.remove(_lastBookKey);
    }

    final collections = await getCollections();
    bool collectionsChanged = false;
    for (final list in collections.values) {
      if (list.remove(filePath)) {
        collectionsChanged = true;
      }
    }
    if (collectionsChanged) {
      await saveCollections(collections);
    }
  }

  static Future<List<String>> getSavedBookPaths() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_booksKey) ?? [];
  }

  static Future<Set<String>> getFavoritePaths() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_favoritesKey) ?? []).toSet();
  }

  static Future<void> saveFavoritePaths(Set<String> paths) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritesKey, paths.toList());
  }

  static Future<Set<String>> getTrashPaths() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_trashKey) ?? []).toSet();
  }

  static Future<void> saveTrashPaths(Set<String> paths) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_trashKey, paths.toList());
  }

  static Future<Map<String, double>> getAllProgress(
    List<String> paths,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, double>{};
    for (final path in paths) {
      map[path] = prefs.getDouble('$_progressPrefix$path') ?? 0.0;
    }
    return map;
  }

  static Future<void> saveProgress(String filePath, double progress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
        '$_progressPrefix$filePath', progress.clamp(0.0, 1.0));
  }

  static Future<void> saveLastOpenedBookPath(String filePath) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastBookKey, filePath);
  }

  static Future<String?> getLastOpenedBookPath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastBookKey);
  }

  static Future<void> saveOpenLastBookOnStart(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openLastBookKey, value);
  }

  static Future<bool> getOpenLastBookOnStart() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_openLastBookKey) ?? false;
  }

  static Future<Map<String, List<String>>> getCollections() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_collectionsKey);
    if (raw == null || raw.isEmpty) return {};

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(key, List<String>.from(value as List)),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveCollections(
    Map<String, List<String>> collections,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_collectionsKey, jsonEncode(collections));
  }
}
