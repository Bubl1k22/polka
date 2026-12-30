import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class DayStats {
  final int pages;
  final int seconds;
  final List<String> books;

  const DayStats({
    this.pages = 0,
    this.seconds = 0,
    this.books = const [],
  });

  factory DayStats.fromJson(Map<String, dynamic> json) {
    return DayStats(
      pages: (json['pages'] as num?)?.toInt() ?? 0,
      seconds: (json['seconds'] as num?)?.toInt() ?? 0,
      books: (json['books'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'pages': pages,
        'seconds': seconds,
        'books': books,
      };
}

typedef StatsMap = Map<String, DayStats>;

class ReadingStats {
  static const _v1Key = 'reading_heatmap_v1';
  static const _v2Key = 'reading_stats_v2';
  static Future<void>? _pending;

  // Migration, reads and writes share a queue so a late migration cannot
  // overwrite pages or time recorded while the reader is opening.
  static Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _pending == null
        ? Future<T>.sync(action)
        : _pending!.then((_) => action());
    late final Future<void> tail;
    void clear() {
      if (identical(_pending, tail)) _pending = null;
    }

    tail = result.then<void>((_) => clear(),
        onError: (Object _, StackTrace __) => clear());
    _pending = tail;
    return result;
  }

  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static Future<StatsMap> load() => _enqueue(() async {
        return _load(await SharedPreferences.getInstance());
      });

  static Future<StatsMap> _load(SharedPreferences prefs) async {
    try {
      final rawV2 = prefs.getString(_v2Key);

      if (rawV2 != null) {
        final decoded = jsonDecode(rawV2) as Map<String, dynamic>;
        return decoded.map(
          (k, v) => MapEntry(k, DayStats.fromJson(v as Map<String, dynamic>)),
        );
      }

      // Мягкая миграция со старого формата
      final rawV1 = prefs.getString(_v1Key);
      if (rawV1 == null) return {};
      final decoded = jsonDecode(rawV1) as Map<String, dynamic>;
      final migrated = decoded.map(
        (k, v) => MapEntry(k, DayStats(pages: (v as num).toInt())),
      );
      await _save(prefs, migrated);
      return migrated;
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
  }

  static Future<void> _save(SharedPreferences prefs, StatsMap map) async {
    final encoded = map.map((k, v) => MapEntry(k, v.toJson()));
    await prefs.setString(_v2Key, jsonEncode(encoded));
  }

  static Future<void> recordPageRead({
    required String bookTitle,
    int count = 1,
  }) async {
    if (count <= 0) return;
    await _record(bookTitle: bookTitle, pages: count);
  }

  static Future<void> recordReadingTime({
    required String bookTitle,
    required int seconds,
  }) async {
    if (seconds < 5) return; // Отсекаем случайные заходы на пару секунд
    await _record(bookTitle: bookTitle, seconds: seconds);
  }

  static Future<void> _record({
    required String bookTitle,
    int pages = 0,
    int seconds = 0,
  }) {
    final today = dateKey(DateTime.now());
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      final map = await _load(prefs);
      final current = map[today] ?? const DayStats();

      final updatedBooks = List<String>.from(current.books);
      if (bookTitle.trim().isNotEmpty && !updatedBooks.contains(bookTitle)) {
        updatedBooks.add(bookTitle);
      }

      map[today] = DayStats(
        pages: current.pages + pages,
        seconds: current.seconds + seconds,
        books: updatedBooks,
      );
      await _save(prefs, map);
    });
  }

  static int getTodayPages(StatsMap data) {
    return data[dateKey(DateTime.now())]?.pages ?? 0;
  }

  static int getCurrentStreak(StatsMap data) {
    var streak = 0;
    var day = DateTime.now();

    if ((data[dateKey(day)]?.pages ?? 0) == 0) {
      day = DateTime(day.year, day.month, day.day - 1);
    }

    while ((data[dateKey(day)]?.pages ?? 0) > 0) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  static String formatDuration(int totalSeconds) {
    if (totalSeconds < 60) return '< 1 мин';
    final minutes = totalSeconds ~/ 60;
    if (minutes < 60) return '$minutes мин';
    final hours = minutes ~/ 60;
    final remMinutes = minutes % 60;
    return remMinutes == 0 ? '$hours ч' : '$hours ч $remMinutes мин';
  }
}
