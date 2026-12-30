import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../services/reading_stats.dart';

class ReadingHeatmapCard extends StatefulWidget {
  final StatsMap data;

  const ReadingHeatmapCard({
    super.key,
    required this.data,
  });

  @override
  State<ReadingHeatmapCard> createState() => _ReadingHeatmapCardState();
}

class _ReadingHeatmapCardState extends State<ReadingHeatmapCard> {
  static const _monthsNominative = [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];

  static const _monthsGenitive = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];

  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

  late DateTime _selectedDate;
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  void _changeMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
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
      return 'Сегодня, ${date.day} ${_monthsGenitive[date.month - 1]}';
    }
    return '${date.day} ${_monthsGenitive[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final emptyColor = Colors.white.withValues(alpha: 0.06);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = ReadingStats.dateKey(today);

    final isCurrentMonth = _displayedMonth.year == today.year &&
        _displayedMonth.month == today.month;

    final firstDayOfMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final leadingEmpty = firstDayOfMonth.weekday - 1;
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final totalCells = leadingEmpty + daysInMonth;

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                  child: Text(
                '${_monthsNominative[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              )),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded, size: 24),
                    color: AppColors.textPrimary,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _changeMonth(-1),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded, size: 24),
                    color: isCurrentMonth
                        ? AppColors.textSecondary.withValues(alpha: 0.3)
                        : AppColors.textPrimary,
                    visualDensity: VisualDensity.compact,
                    onPressed: isCurrentMonth ? null : () => _changeMonth(1),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: _weekdays.map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              if (index < leadingEmpty) {
                return const SizedBox.shrink();
              }

              final dayNumber = index - leadingEmpty + 1;
              final date = DateTime(
                _displayedMonth.year,
                _displayedMonth.month,
                dayNumber,
              );
              final isFuture = date.isAfter(today);
              final key = ReadingStats.dateKey(date);
              final count = isFuture ? 0 : (widget.data[key]?.pages ?? 0);
              final isSelected = !isFuture && key == selectedKey;
              final isToday = key == todayKey;

              return GestureDetector(
                onTap: isFuture
                    ? null
                    : () => setState(() => _selectedDate = date),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isFuture
                        ? Colors.transparent
                        : _colorForCount(count, emptyColor),
                    borderRadius: BorderRadius.circular(10),
                    border: isSelected
                        ? Border.all(color: Colors.white, width: 1.5)
                        : isToday
                            ? Border.all(
                                color: AppColors.orange.withValues(alpha: 0.6),
                                width: 1,
                              )
                            : null,
                  ),
                  child: Text(
                    '$dayNumber',
                    style: TextStyle(
                      color: isFuture
                          ? AppColors.textSecondary.withValues(alpha: 0.3)
                          : count > 15
                              ? Colors.white
                              : AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: isSelected || isToday || count > 0
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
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
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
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
