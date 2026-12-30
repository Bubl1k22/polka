import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/screens/reader/reader_screen.dart';
import 'package:polka/services/books/book_loader.dart';
import 'package:polka/services/reading_stats.dart';
import 'package:polka/widgets/quote_share_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/book_fixtures.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.lang.value = 'ru';
  });

  for (final format in ['fb2', 'epub']) {
    Future<void> open(WidgetTester tester, {bool long = false}) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final paragraphs = List.generate(
              long ? 80 : 1,
              (i) =>
                  '<p>Paragraph $i. Original reading passage for selection and navigation. Every sentence is written for this test.</p>')
          .join();
      final files = epubFiles();
      files['OPS/text/first.xhtml'] = '<html><body>$paragraphs</body></html>';
      final bytes = format == 'fb2'
          ? fb2Bytes(content: '<section>$paragraphs</section>')
          : zipEntries(files);
      final book = const BookLoader().load(bytes, filePath: 'story.$format');
      await tester.pumpWidget(MaterialApp(
        home: ReaderScreen(book: book, onProgressChanged: (_) {}),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('$format records the first page, navigation and skips revisits',
        (tester) async {
      await open(tester, long: true);
      expect(ReadingStats.getTodayPages(await ReadingStats.load()), 1);
      final page = find.byType(PageView);
      final center = tester.getCenter(page);
      await tester.tapAt(Offset(tester.getRect(page).right - 10, center.dy));
      await tester.pumpAndSettle();
      expect(ReadingStats.getTodayPages(await ReadingStats.load()), 2);
      await tester.drag(page, const Offset(380, 0));
      await tester.pumpAndSettle();
      expect(ReadingStats.getTodayPages(await ReadingStats.load()), 2);
      tester.view.physicalSize = const Size(900, 400);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(ReadingStats.getTodayPages(await ReadingStats.load()), 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$format selection opens quote card and copies clean text',
        (tester) async {
      await open(tester);
      final text = find.textContaining('Paragraph 0.').first;
      final start = tester.getTopLeft(text) + const Offset(100, 8);
      await tester.longPressAt(start);
      await tester.pumpAndSettle();
      expect(find.text('Цитата'), findsOneWidget);
      expect(find.text('Копировать'), findsOneWidget);
      final clipboard = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData')
          clipboard.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.tap(find.text('Копировать'));
      await tester.pumpAndSettle();
      expect(clipboard.single, isNotEmpty);
      expect(clipboard.single, isNot(contains('\u00AD')));
      await tester.tapAt(tester.getCenter(find.byType(PageView)));
      await tester.pumpAndSettle();
      await tester.longPressAt(start);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Цитата'));
      await tester.pumpAndSettle();
      final card = tester.widget<QuoteShareSheet>(find.byType(QuoteShareSheet));
      expect(card.quoteText.trim(), isNotEmpty);
      expect(
          card.bookTitle, format == 'fb2' ? 'Test story' : 'EPUB test story');
      expect(tester.takeException(), isNull);
    });
  }
}
