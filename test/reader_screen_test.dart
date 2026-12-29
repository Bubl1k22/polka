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
    {bool short = false, ValueChanged<double>? onProgress}) async {
  await tester.pumpWidget(MaterialApp(
    home: ReaderScreen(
      book: book(short: short),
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
  await tester.tapAt(const Offset(200, 400));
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
