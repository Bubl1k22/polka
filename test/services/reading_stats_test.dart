import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/services/reading_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('empty storage and date keys', () async {
    expect(await ReadingStats.load(), isEmpty);
    expect(ReadingStats.dateKey(DateTime(2026, 2, 3)), '2026-02-03');
  });

  test('migrates legacy pages once and preserves them on subsequent writes',
      () async {
    SharedPreferences.setMockInitialValues({
      'reading_heatmap_v1': jsonEncode({'2020-01-02': 7}),
    });
    expect((await ReadingStats.load())['2020-01-02']!.pages, 7);
    await ReadingStats.recordReadingTime(bookTitle: 'Story', seconds: 65);
    final loaded = await ReadingStats.load();
    expect(loaded['2020-01-02']!.pages, 7);
    final today = loaded[ReadingStats.dateKey(DateTime.now())]!;
    expect(today.pages, 0);
    expect(today.seconds, 65);
    expect(today.books, ['Story']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('reading_stats_v2'), isNotNull);
  });

  test('concurrent page and time writes never overwrite one another', () async {
    SharedPreferences.setMockInitialValues({
      'reading_heatmap_v1': jsonEncode({'2020-01-02': 7}),
    });
    await Future.wait([
      for (var i = 0; i < 10; i++)
        ReadingStats.recordPageRead(bookTitle: 'Story'),
      ReadingStats.recordReadingTime(bookTitle: 'Story', seconds: 65),
      ReadingStats.recordReadingTime(bookTitle: 'Other', seconds: 120),
    ]);
    final loaded = await ReadingStats.load();
    final today = loaded[ReadingStats.dateKey(DateTime.now())]!;
    expect(today.pages, 10);
    expect(today.seconds, 185);
    expect(today.books, ['Story', 'Other']);
  });

  test('ignores accidental visits and nonpositive page increments', () async {
    await ReadingStats.recordReadingTime(bookTitle: 'Story', seconds: 4);
    await ReadingStats.recordPageRead(bookTitle: 'Story', count: 0);
    await ReadingStats.recordPageRead(bookTitle: 'Story', count: -1);
    expect(await ReadingStats.load(), isEmpty);
    await ReadingStats.recordPageRead(bookTitle: '  ', count: 2);
    final today = (await ReadingStats.load()).values.single;
    expect(today.pages, 2);
    expect(today.books, isEmpty);
  });

  test('corrupt saved statistics do not prevent opening the app', () async {
    final prefs = await SharedPreferences.getInstance();
    for (final raw in ['broken', '[]', '{"2020-01-02":42}']) {
      await prefs.setString('reading_stats_v2', raw);
      expect(await ReadingStats.load(), isEmpty);
    }
    await prefs.remove('reading_stats_v2');
    await prefs.setString('reading_heatmap_v1', 'broken');
    expect(await ReadingStats.load(), isEmpty);
  });

  test('day stats round trip and missing optional fields', () {
    final original = const DayStats(pages: 3, seconds: 5, books: ['Story']);
    final restored = DayStats.fromJson(original.toJson());
    expect(restored.pages, 3);
    expect(restored.seconds, 5);
    expect(restored.books, ['Story']);
    final empty = DayStats.fromJson({});
    expect(empty.pages, 0);
    expect(empty.seconds, 0);
    expect(empty.books, isEmpty);
  });

  test('streak continues from yesterday and stops at a missing day', () {
    final now = DateTime.now();
    String key(int offset) =>
        ReadingStats.dateKey(DateTime(now.year, now.month, now.day + offset));
    final data = {
      key(-1): const DayStats(pages: 4),
      key(-2): const DayStats(pages: 1),
      key(-4): const DayStats(pages: 8),
    };
    expect(ReadingStats.getTodayPages(data), 0);
    expect(ReadingStats.getCurrentStreak(data), 2);
    data[key(0)] = const DayStats(pages: 3);
    expect(ReadingStats.getTodayPages(data), 3);
    expect(ReadingStats.getCurrentStreak(data), 3);
    expect(ReadingStats.getCurrentStreak({}), 0);
  });

  test('duration labels handle minute and hour boundaries', () {
    expect(ReadingStats.formatDuration(0), '< 1 мин');
    expect(ReadingStats.formatDuration(59), '< 1 мин');
    expect(ReadingStats.formatDuration(60), '1 мин');
    expect(ReadingStats.formatDuration(3599), '59 мин');
    expect(ReadingStats.formatDuration(3600), '1 ч');
    expect(ReadingStats.formatDuration(3660), '1 ч 1 мин');
  });
}
