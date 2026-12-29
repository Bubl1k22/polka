import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/main.dart';
import 'package:polka/screens/reader/reader_screen.dart';
import 'package:polka/services/library_storage.dart';
import 'package:polka/widgets/add_button.dart';
import 'package:polka/widgets/book_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/book_fixtures.dart';
import 'support/test_path_provider.dart';

class Documents extends FileSelectorPlatform {
  String? nextPath;
  @override
  Future<XFile?> openFile(
          {List<XTypeGroup>? acceptedTypeGroups,
          String? initialDirectory,
          String? confirmButtonText}) async =>
      nextPath == null ? null : XFile(nextPath!);
}

Future<void> settleIo(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }
}

Future<void> navigate(WidgetTester tester, String title) async {
  await tester.tap(find
      .descendant(
          of: find.byType(AppBar).first, matching: find.byType(IconButton))
      .first);
  await tester.pumpAndSettle();
  expect(find.text(title), findsWidgets,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .join(' | '));
  final item = find.text(title).last;
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  late Directory directory;
  late Documents picker;
  late FileSelectorPlatform originalPicker;
  late PathProviderPlatform originalPaths;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('polka-workflow-');
    originalPicker = FileSelectorPlatform.instance;
    originalPaths = PathProviderPlatform.instance;
    picker = Documents();
    FileSelectorPlatform.instance = picker;
    PathProviderPlatform.instance = TestPathProvider(directory.path);
    SharedPreferences.setMockInitialValues({});
    AppStrings.lang.value = 'en';
  });
  tearDown(() {
    FileSelectorPlatform.instance = originalPicker;
    PathProviderPlatform.instance = originalPaths;
    directory.deleteSync(recursive: true);
  });
  Future<File> source(String name, Uint8List bytes) async =>
      File('${directory.path}/$name')..writeAsBytesSync(bytes);
  Future<void> import(WidgetTester tester, File file) async {
    picker.nextPath = file.path;
    await tester.ensureVisible(find.byType(AddButton));
    await tester.tap(find.byType(AddButton));
    await settleIo(tester);
  }

  Future<void> menu(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
  }

  Future<void> trash(WidgetTester tester) async {
    await menu(tester);
    await tester.tap(find.text('Move to trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'imports EPUB and FB2, prevents duplicates, searches and reloads saved books',
      (tester) async {
    final epub = await source('story.epub', epubBytes());
    final fb2 = await source('story.fb2', fb2Bytes());
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    await import(tester, epub);
    await import(tester, fb2);
    expect(find.byType(BookCard), findsNWidgets(2));
    final paths = await LibraryStorage.getSavedBookPaths();
    expect(paths.map((p) => p.split('.').last), ['epub', 'fb2']);
    await import(tester, epub);
    expect(await LibraryStorage.getSavedBookPaths(), paths);
    expect(find.textContaining('already in your library'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SECOND AUTHOR');
    await tester.pumpAndSettle();
    expect(find.byType(BookCard), findsOneWidget);
    expect(find.text('EPUB test story'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'does not exist');
    await tester.pumpAndSettle();
    expect(find.text('Nothing found'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    expect(find.byType(BookCard), findsNWidgets(2));
    expect(find.text('EPUB test story'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'invalid imports leave the library intact and picker cancellation is harmless',
      (tester) async {
    final bad = await source('broken.epub', Uint8List.fromList([1, 2, 3]));
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    await import(tester, bad);
    expect(find.textContaining('Failed to open book'), findsOneWidget);
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
    picker.nextPath = null;
    await tester.tap(find.byType(AddButton));
    await tester.pumpAndSettle();
    expect(find.byType(BookCard), findsNothing);
  });

  testWidgets('trash can restore on reimport and permanently remove a book',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final file = await source('story.fb2', fb2Bytes());
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    await import(tester, file);
    final path = (await LibraryStorage.getSavedBookPaths()).single;
    await trash(tester);
    expect(await LibraryStorage.getTrashPaths(), {path});
    await import(tester, file);
    expect(await LibraryStorage.getTrashPaths(), isEmpty);
    expect(await LibraryStorage.getSavedBookPaths(), [path]);
    await trash(tester);
    await navigate(tester, 'Trash');
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty'), findsOneWidget);
    await navigate(tester, 'My Library');
    await trash(tester);
    await navigate(tester, 'Trash');
    await tester.tap(find.text('Delete'));
    await settleIo(tester);
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
    expect(File(path).existsSync(), isFalse);
    expect(find.text('Trash is empty'), findsOneWidget);
  });

  testWidgets(
      'favorites, authors, completed books and collections keep persisted membership',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final file = await source('story.fb2', fb2Bytes());
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    await import(tester, file);
    final path = (await LibraryStorage.getSavedBookPaths()).single;
    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await tester.pumpAndSettle();
    expect(await LibraryStorage.getFavoritePaths(), {path});
    await navigate(tester, 'Favorites');
    expect(find.byType(BookCard), findsOneWidget);
    await navigate(tester, 'Authors');
    await tester.tap(find.text('T. Author'));
    await tester.pumpAndSettle();
    expect(find.byType(BookCard), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await navigate(tester, 'Collections');
    await tester.tap(find.text('Create collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Weekend');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add books'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect((await LibraryStorage.getCollections())['Weekend'], [path]);
    Navigator.of(tester.element(find.byType(CheckboxListTile))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect((await LibraryStorage.getAllProgress([path]))[path], 1);
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await navigate(tester, 'Finished');
    expect(find.text('Test story'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets(
      'emptying trash deletes every stored file and collection references',
      (tester) async {
    final first = await source('one.fb2', fb2Bytes(title: 'First'));
    final second = await source('two.epub', epubBytes());
    SharedPreferences.setMockInitialValues({
      'saved_book_paths': [first.path, second.path],
      'trash_book_paths': [first.path, second.path],
      'book_collections': '{"Weekend":["${first.path}","${second.path}"]}',
    });
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    await navigate(tester, 'Trash');
    await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await LibraryStorage.getSavedBookPaths(), hasLength(2));
    await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empty'));
    await settleIo(tester);
    expect(await LibraryStorage.getSavedBookPaths(), isEmpty);
    expect((await LibraryStorage.getCollections())['Weekend'], isEmpty);
    expect(first.existsSync(), isFalse);
    expect(second.existsSync(), isFalse);
    expect(find.text('Trash is empty'), findsOneWidget);
  });

  testWidgets('startup opens the last readable book but never a trashed book',
      (tester) async {
    final file = await source('saved.epub', epubBytes());
    SharedPreferences.setMockInitialValues({
      'saved_book_paths': [file.path],
      'last_opened_book_path': file.path,
      'settings_open_last_book': true
    });
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    expect(find.byType(ReaderScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.setMockInitialValues({
      'saved_book_paths': [file.path],
      'last_opened_book_path': file.path,
      'settings_open_last_book': true,
      'trash_book_paths': [file.path]
    });
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    expect(find.byType(ReaderScreen), findsNothing);
  });
}
