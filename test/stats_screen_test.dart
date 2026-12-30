import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/main.dart';
import 'package:polka/screens/stats_screen.dart';
import 'package:polka/services/reading_stats.dart';
import 'package:polka/widgets/reading_heatmap.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'library_workflow_test.dart' show navigate, settleIo;
import 'support/test_path_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.lang.value = 'ru';
  });

  testWidgets(
      'statistics loads persisted data and refreshes on drawer navigation',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync('polka-stats-');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = TestPathProvider(directory.path);
    addTearDown(() {
      PathProviderPlatform.instance = original;
      directory.deleteSync(recursive: true);
    });
    await tester.pumpWidget(const PolkaApp());
    await settleIo(tester);
    await navigate(tester, 'Статистика');
    expect(find.byType(StatsScreen), findsOneWidget);
    expect(find.text('Нет чтения'), findsOneWidget);
    await navigate(tester, 'Моя библиотека');
    await ReadingStats.recordPageRead(bookTitle: 'Original story', count: 16);
    await ReadingStats.recordReadingTime(
        bookTitle: 'Original story', seconds: 185);
    await navigate(tester, 'Статистика');
    expect(find.text('16 стр. · 3 мин'), findsOneWidget);
    expect(find.text('Original story'), findsOneWidget);
    expect(find.text('1 дн.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar navigates months and shows activity for selected days',
      (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1, 1);
    final data = {
      for (final (day, pages) in [(1, 1), (2, 6), (3, 16), (4, 31)])
        ReadingStats.dateKey(DateTime(previous.year, previous.month, day)):
            DayStats(
                pages: pages,
                seconds: day == 1 ? 0 : 3600,
                books: ['Story $day']),
    };
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ReadingHeatmapCard(data: data))));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<IconButton>(
                find.widgetWithIcon(IconButton, Icons.chevron_right_rounded))
            .onPressed,
        isNull);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    for (final (day, pages) in [(1, 1), (2, 6), (3, 16), (4, 31)]) {
      await tester.tap(find.text('$day'));
      await tester.pumpAndSettle();
      expect(
          find.text(day == 1 ? '1 стр.' : '$pages стр. · 1 ч'), findsOneWidget);
      expect(find.text('Story $day'), findsOneWidget);
    }
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<IconButton>(
                find.widgetWithIcon(IconButton, Icons.chevron_right_rounded))
            .onPressed,
        isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar summary fits a narrow screen with long reading time',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReadingHeatmapCard(data: {
      ReadingStats.dateKey(DateTime.now()): const DayStats(
          pages: 12345, seconds: 3660, books: ['A long original story title']),
    }))));
    await tester.pumpAndSettle();
    expect(find.text('12345 стр. · 1 ч 1 мин'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
