import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../services/reading_stats.dart';
import '../widgets/reading_heatmap.dart';

class StatsScreen extends StatefulWidget {
  final Widget drawer;
  final Widget hamburgerIcon;
  final int refreshTick;

  const StatsScreen({
    super.key,
    required this.drawer,
    required this.hamburgerIcon,
    required this.refreshTick,
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsMap _stats = {};

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _loadStats();
    }
  }

  Future<void> _loadStats() async {
    final data = await ReadingStats.load();
    if (mounted) {
      setState(() => _stats = data);
    }
  }

  Widget _buildStatTile(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todayPages = ReadingStats.getTodayPages(_stats);
    final streak = ReadingStats.getCurrentStreak(_stats);
    final totalPages = _stats.values.fold(0, (sum, v) => sum + v.pages);

    return Scaffold(
      drawer: widget.drawer,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: widget.hamburgerIcon,
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(
          AppStrings.t('Статистика', 'Statistics'),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              _buildStatTile('$todayPages', AppStrings.t('Сегодня', 'Today')),
              const SizedBox(width: 10),
              _buildStatTile('$streak дн.', AppStrings.t('Серия', 'Streak')),
              const SizedBox(width: 10),
              _buildStatTile(
                  '$totalPages', AppStrings.t('Всего стр.', 'Total')),
            ],
          ),
          const SizedBox(height: 16),
          ReadingHeatmapCard(data: _stats),
        ],
      ),
    );
  }
}
