import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/screens/reader/reader_screen.dart';
import 'package:polka/services/fb2_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

ParsedBook book({bool short = false}) => ParsedBook(
      filePath: 'reader.fb2',
      title: 'Test book',
      author: 'Test author',
      elements: [
        TitleElement('Chapter one'),
        for (var i = 0; i < (short ? 1 : 40); i++)
          ParagraphElement('Paragraph $i. '
              'Reading preserves the place in a story as the screen changes. '
              'Every paragraph has its own number so bookmarks can be checked. '
              'The next sentence gives the page enough text to wrap across lines.'),
      ],
      images: {},
      chapters: [],
      cover: null,
    );

Future<void> openReader(WidgetTester tester,
    {bool short = false,
    ParsedBook? document,
    ValueChanged<double>? onProgress}) async {
  await tester.pumpWidget(MaterialApp(
    home: ReaderScreen(
      book: document ?? book(short: short),
      onProgressChanged: onProgress ?? (_) {},
    ),
  ));
  await tester.pumpAndSettle();
}

int pageCount(WidgetTester tester) => tester
    .widget<PageView>(find.byType(PageView))
    .childrenDelegate
    .estimatedChildCount!;

Future<void> openContents(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.byType(PageView)));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.list_rounded));
  await tester.pumpAndSettle();
}

Future<String> bookmarkPreview(WidgetTester tester) async {
  await openContents(tester);
  await tester.tap(find.text('Закладки (1)'));
  await tester.pumpAndSettle();
  final tile = tester.widget<ListTile>(find.byType(ListTile));
  return (tile.subtitle! as Text).data!;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.lang.value = 'ru';
  });

  testWidgets('reader settings change layout and persist across restart',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openReader(tester);
    final originalCount = pageCount(tester);
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Белый'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Noto Serif'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_circle_outline).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_circle_outline).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Использовать системную яркость'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider).last, const Offset(-60, 0));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('reader_theme_name'), 'Белый');
    expect(prefs.getString('reader_font_family'), 'Roboto');
    expect(prefs.getDouble('reader_font_size_multiplier'), closeTo(0.9, 0.001));
    expect(prefs.getDouble('reader_line_height'), closeTo(1.7, 0.001));
    expect(prefs.getDouble('reader_horizontal_padding'), 24);
    expect(prefs.getBool('reader_use_system_brightness'), isFalse);
    expect(prefs.getDouble('reader_brightness_value'), lessThan(0.8));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(pageCount(tester), greaterThan(originalCount));
    await tester.pumpWidget(const SizedBox.shrink());
    await openReader(tester);
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Roboto'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);
  });

  testWidgets('bookmark can be created, revisited after paging and deleted',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openReader(tester);
    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded).last);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('reader_position_reader.fb2');
    expect(prefs.getStringList('bookmarks_reader.fb2'), [saved]);
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-380, 0));
    await tester.pumpAndSettle();
    await openContents(tester);
    await tester.tap(find.text('Закладки (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(prefs.getString('reader_position_reader.fb2'), saved);
    await openContents(tester);
    await tester.tap(find.text('Закладки (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    expect(prefs.getStringList('bookmarks_reader.fb2'), isEmpty);
    expect(find.text('Пока нет закладок'), findsOneWidget);
  });

  testWidgets(
      'keeps unmappable legacy bookmarks when the first layout is shorter',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'bookmarks_reader.fb2': ['999']
    });
    await openReader(tester);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('bookmarks_reader.fb2'), contains('999'));
    await openContents(tester);
    await tester.tap(find.text('Закладки (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Страница 1000'), findsOneWidget);
  });

  testWidgets('long first-page title and body remain reachable in landscape',
      (tester) async {
    tester.view.physicalSize = const Size(800, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final longBook = ParsedBook(
        filePath: 'long.fb2',
        title: List.filled(80, 'Very long title').join(' '),
        author: 'Test',
        elements: [ParagraphElement('The final body paragraph is reachable.')],
        images: {},
        chapters: [],
        cover: null);
    await openReader(tester, document: longBook);
    expect(tester.takeException(), isNull);
    final pageScroll = find
        .descendant(
            of: find.byType(PageView),
            matching: find.byType(SingleChildScrollView))
        .first;
    await tester.drag(pageScroll, const Offset(0, -10000));
    await tester.pumpAndSettle();
    expect(find.textContaining('The final body paragraph').hitTestable(),
        findsOneWidget);
  });

  testWidgets('a one-page book reaches completed progress', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final progress = <double>[];
    await openReader(tester, short: true, onProgress: progress.add);
    expect(pageCount(tester), 1);
    expect(progress, contains(1.0));
  });

  testWidgets('rotation repaginates for the available height', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openReader(tester);
    final portraitPages = pageCount(tester);
    tester.view.physicalSize = const Size(800, 400);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(pageCount(tester), greaterThan(portraitPages));
  });

  testWidgets('contents opens without framework assertions', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openReader(tester);
    await openContents(tester);
    expect(find.text('Оглавление (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('legacy bookmark keeps its text after font change and restart',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'bookmarks_reader.fb2': ['1'],
      'reader_font_size_multiplier': 0.8,
    });
    await openReader(tester);
    final original = await bookmarkPreview(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('reader_font_size_multiplier', 1.4);
    await openReader(tester);
    expect(await bookmarkPreview(tester), original);
  });
}
