import 'package:flutter/material.dart';
import '../../../constants/app_strings.dart';
import '../reader_themes.dart';

class BottomNavigationMenu extends StatefulWidget {
  final PageController controller;
  final int currentPage;
  final int? totalPages;
  final ReaderTheme theme;
  final bool isBookmarked;
  final VoidCallback onTocPressed;
  final VoidCallback onBookmarkPressed;
  final VoidCallback onSettingsPressed;

  const BottomNavigationMenu({
    super.key,
    required this.controller,
    required this.currentPage,
    required this.totalPages,
    required this.theme,
    required this.isBookmarked,
    required this.onTocPressed,
    required this.onBookmarkPressed,
    required this.onSettingsPressed,
  });

  @override
  State<BottomNavigationMenu> createState() => _BottomNavigationMenuState();
}

class _BottomNavigationMenuState extends State<BottomNavigationMenu> {
  double progress = 0;

  @override
  void initState() {
    super.initState();
    progress = widget.currentPage.toDouble();
    widget.controller.addListener(_updateProgress);
  }

  @override
  void didUpdateWidget(covariant BottomNavigationMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentPage.toDouble() != progress) {
      progress = widget.currentPage.toDouble();
    }
  }

  void _updateProgress() {
    if (mounted) {
      setState(() {
        progress = widget.controller.page ?? 0;
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_updateProgress);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double maxSliderValue = (widget.totalPages ?? 1).toDouble() - 1;
    if (maxSliderValue < 1) maxSliderValue = 1;

    final isDark = widget.theme.textColor.computeLuminance() > 0.5;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: BoxDecoration(
        color: widget.theme.menuColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: const [
          BoxShadow(
              blurRadius: 20, color: Colors.black12, offset: Offset(0, -4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.totalPages == null
                ? AppStrings.t(
                    'Страница ${widget.currentPage + 1}',
                    'Page ${widget.currentPage + 1}',
                  )
                : AppStrings.t(
                    'Страница ${widget.currentPage + 1} из ${widget.totalPages}',
                    'Page ${widget.currentPage + 1} of ${widget.totalPages}',
                  ),
            style: TextStyle(
              fontFamily: 'NotoSerif',
              fontSize: 14,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: progress.clamp(0.0, maxSliderValue),
              max: maxSliderValue,
              activeColor: const Color(0xFFFF7E35),
              inactiveColor: isDark ? Colors.white24 : Colors.black26,
              onChanged: (v) {
                widget.controller.jumpToPage(v.round());
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                icon: const Icon(Icons.list_rounded),
                color: isDark ? Colors.white70 : Colors.black54,
                onPressed: widget.onTocPressed,
              ),
              IconButton(
                icon: Icon(
                  widget.isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                ),
                color: widget.isBookmarked
                    ? const Color(0xFFFF7E35)
                    : (isDark ? Colors.white70 : Colors.black54),
                onPressed: widget.onBookmarkPressed,
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                color: isDark ? Colors.white70 : Colors.black54,
                onPressed: widget.onSettingsPressed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
