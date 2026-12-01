import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../services/reading_stats.dart';

class ReadingHeatmapCard extends StatefulWidget {
  final StatsMap data;
  final int weeks;

  const ReadingHeatmapCard({
    super.key,
    required this.data,
    this.weeks = 20,
  });

  @override
  State<ReadingHeatmapCard> createState() => _ReadingHeatmapCardState();
}

class _ReadingHeatmapCardState extends State<ReadingHeatmapCard> {
  static const _months = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
  ];

  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
  }

  Color _colorForCount(int count, Color emptyColor) {
    if (count <= 0) return emptyColor;
    if (count <= 5) return AppColors.orange.withValues(alpha: 0.30);
    if (count <= 15) return AppColors.orange.withValues(alpha: 0.55);
    if (count <= 30) return AppColors.orange.withValues(alpha: 0.80);
    return AppColors.orange;
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (ReadingStats.dateKey(date) == ReadingStats.dateKey(now)) {
      return 'Сегодня, ${date.day} ${_months[date.month - 1]}';
    }
    return '${date.day} ${_months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final emptyColor = Colors.white.withValues(alpha: 0.07);

    final today = DateTime.now();
    final startOfThisWeek = today.subtract(Duration(days: today.weekday - 1));
    final startDate =
    startOfThisWeek.subtract(Duration(days: (widget.weeks - 1) * 7));

    final selectedKey = ReadingStats.dateKey(_selectedDate);
    final selectedStats = widget.data[selectedKey] ?? const DayStats();
    final hasActivity = selectedStats.pages > 0 || selectedStats.seconds > 0;

    final summaryText = !hasActivity
        ? 'Нет чтения'
        : selectedStats.seconds > 0
        ? '${selectedStats.pages} стр. · ${ReadingStats.formatDuration(selectedStats.seconds)}'
        : '${selectedStats.pages} стр.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Активность чтения',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Последние ${widget.weeks} недель · нажми на день для деталей',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              children: List.generate(widget.weeks, (weekIndex) {
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Column(
                    children: List.generate(7, (dayIndex) {
                      final date = startDate.add(
                        Duration(days: weekIndex * 7 + dayIndex),
                      );
                      final isFuture = date.isAfter(today);
                      final key = ReadingStats.dateKey(date);
                      final count =
                      isFuture ? 0 : (widget.data[key]?.pages ?? 0);
                      final isSelected = !isFuture && key == selectedKey;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: GestureDetector(
                          onTap: isFuture
                              ? null
                              : () => setState(() => _selectedDate = date),
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: isFuture
                                  ? Colors.transparent
                                  : _colorForCount(count, emptyColor),
                              borderRadius: BorderRadius.circular(3),
                              border: isSelected
                                  ? Border.all(color: Colors.white, width: 1.5)
                                  : null,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDate(_selectedDate),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      summaryText,
                      style: TextStyle(
                        color: hasActivity
                            ? AppColors.orange
                            : AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (selectedStats.books.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: selectedStats.books.map((title) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}