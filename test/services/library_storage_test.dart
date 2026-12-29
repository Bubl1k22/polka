import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:polka/services/library_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/book_fixtures.dart';
import '../support/test_path_provider.dart';

void main() {
  late Directory directory;
  late PathProviderPlatform original;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('polka-storage-test-');
    original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(directory.path);
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() async {
    PathProviderPlatform.instance = original;
    await directory.delete(recursive: true);
  });
  Future<File> source(String name, List<int> bytes) async =>
      File('${directory.path}/$name').writeAsBytes(bytes);

  test('copies EPUB bytes with its format and persists paths across reload',
      () async {
    final input = await source('input.bin', epubBytes());
    final saved =
        await LibraryStorage.importBookFile(input.path, extension: 'epub');
    expect(saved.endsWith('.epub'), isTrue);
    expect(await File(saved).readAsBytes(), await input.readAsBytes());
    expect(await LibraryStorage.getSavedBookPaths(), [saved]);
    expect(await input.exists(), isTrue);
  });
  test('concurrent imports retain every book and do not overwrite files',
      () async {
    final a = await source('a.fb2', fb2Bytes(title: 'First'));
    final b = await source('b.fb2', fb2Bytes(title: 'Second'));
    final saved = await Future.wait([
      LibraryStorage.importBookFile(a.path),
      LibraryStorage.importBookFile(b.path)
    ]);
    expect(saved.toSet(), hasLength(2));
    expect(await LibraryStorage.getSavedBookPaths(), unorderedEquals(saved));
    expect(await File(saved[0]).readAsBytes(), await a.readAsBytes());
    expect(await File(saved[1]).readAsBytes(), await b.readAsBytes());
  });
  test('failed import does not add a path and does not block the next import',
      () async {
    await expectLater(
        LibraryStorage.importBookFile('${directory.path}/missing'),
        throwsA(isA<FileSystemException>()));
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
    final input = await source('valid.fb2', fb2Bytes());
    final saved = await LibraryStorage.importBookFile(input.path);
    expect(await LibraryStorage.getSavedBookPaths(), [saved]);
  });
  test('rejects invalid extension before writing anything', () async {
    await expectLater(
        LibraryStorage.importBookFile('missing', extension: '../epub'),
        throwsFormatException);
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
  });
  test('permanent deletion removes the file and every associated record',
      () async {
    final input = await source('source.fb2', fb2Bytes());
    final saved = await LibraryStorage.importBookFile(input.path);
    await LibraryStorage.saveFavoritePaths({saved, 'other'});
    await LibraryStorage.saveTrashPaths({saved});
    await LibraryStorage.saveProgress(saved, 0.6);
    await LibraryStorage.saveLastOpenedBookPath(saved);
    await LibraryStorage.saveCollections({
      'Reading': [saved, 'other'],
      'Empty': []
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('progress_$saved', 5);
    await prefs.setString('reader_position_$saved', '{"element":2,"offset":8}');
    await prefs.setStringList('bookmarks_$saved', ['1']);
    await LibraryStorage.deleteBookPermanently(saved);
    expect(await File(saved).exists(), isFalse);
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
    expect(await LibraryStorage.getFavoritePaths(), {'other'});
    expect(await LibraryStorage.getTrashPaths(), isEmpty);
    expect(await LibraryStorage.getLastOpenedBookPath(), isNull);
    expect(await LibraryStorage.getCollections(), {
      'Reading': ['other'],
      'Empty': []
    });
    for (final prefix in [
      'book_progress_',
      'progress_',
      'reader_position_',
      'bookmarks_'
    ]) {
      expect(prefs.containsKey('$prefix$saved'), isFalse);
    }
  });
  test('missing book file still permits metadata cleanup', () async {
    SharedPreferences.setMockInitialValues({
      'saved_book_paths': ['missing'],
      'last_opened_book_path': 'other'
    });
    await LibraryStorage.deleteBookPermanently('missing');
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
    expect(await LibraryStorage.getLastOpenedBookPath(), 'other');
  });
  test('progress clamps invalid ranges and defaults missing books to zero',
      () async {
    await LibraryStorage.saveProgress('first', -0.5);
    await LibraryStorage.saveProgress('second', 1.4);
    expect(await LibraryStorage.getAllProgress(['first', 'second', 'missing']),
        {'first': 0.0, 'second': 1.0, 'missing': 0.0});
  });
  test('collections round-trip and malformed preferences recover to empty',
      () async {
    await LibraryStorage.saveCollections({
      'Fiction': ['one', 'two']
    });
    expect(await LibraryStorage.getCollections(), {
      'Fiction': ['one', 'two']
    });
    for (final raw in ['', 'not json', '[]', '{"Broken":42}']) {
      SharedPreferences.setMockInitialValues({'book_collections': raw});
      expect(await LibraryStorage.getCollections(), isEmpty);
    }
  });
  test('open-last-book preference persists both states', () async {
    expect(await LibraryStorage.getOpenLastBookOnStart(), isFalse);
    await LibraryStorage.saveOpenLastBookOnStart(true);
    expect(await LibraryStorage.getOpenLastBookOnStart(), isTrue);
    await LibraryStorage.saveOpenLastBookOnStart(false);
    expect(await LibraryStorage.getOpenLastBookOnStart(), isFalse);
  });
}
