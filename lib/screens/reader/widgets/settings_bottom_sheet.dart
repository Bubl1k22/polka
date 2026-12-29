import 'package:flutter/material.dart';
import '../../../constants/app_strings.dart';
import '../reader_themes.dart';

class _FontOption {
  final String label;
  final String family;

  const _FontOption(this.label, this.family);
}

const List<_FontOption> _availableFonts = [
  _FontOption('Noto Serif', 'NotoSerif'),
  _FontOption('Roboto', 'Roboto'),
  _FontOption('Serif', 'serif'),
  _FontOption('Mono', 'monospace'),
];

class SettingsBottomSheet extends StatefulWidget {
  final ReaderTheme currentTheme;
  final String currentFontFamily;
  final double fontSizeMultiplier;
  final double lineHeight;
  final double horizontalPadding;
  final double brightnessValue;
  final bool useSystemBrightness;

  final ValueChanged<ReaderTheme> onThemeChanged;
  final ValueChanged<String> onFontFamilyChanged;
  final ValueChanged<double> onLineHeightChanged;
  final ValueChanged<double> onHorizontalPaddingChanged;
  final ValueChanged<double> onBrightnessChanged;
  final ValueChanged<bool> onUseSystemBrightnessChanged;
  final VoidCallback onFontSizeIncrement;
  final VoidCallback onFontSizeDecrement;

  const SettingsBottomSheet({
    super.key,
    required this.currentTheme,
    required this.currentFontFamily,
    required this.fontSizeMultiplier,
    required this.lineHeight,
    required this.horizontalPadding,
    required this.brightnessValue,
    required this.useSystemBrightness,
    required this.onThemeChanged,
    required this.onFontFamilyChanged,
    required this.onLineHeightChanged,
    required this.onHorizontalPaddingChanged,
    required this.onBrightnessChanged,
    required this.onUseSystemBrightnessChanged,
    required this.onFontSizeIncrement,
    required this.onFontSizeDecrement,
  });

  @override
  State<SettingsBottomSheet> createState() => _SettingsBottomSheetState();
}

class _SettingsBottomSheetState extends State<SettingsBottomSheet> {
  late ReaderTheme _theme;
  late String _fontFamily;
  late double _fontSizeMultiplier;
  late double _lineHeight;
  late double _horizontalPadding;
  late double _brightnessValue;
  late bool _useSystemBrightness;

  @override
  void initState() {
    super.initState();
    _theme = widget.currentTheme;
    _fontFamily = widget.currentFontFamily;
    _fontSizeMultiplier = widget.fontSizeMultiplier;
    _lineHeight = widget.lineHeight;
    _horizontalPadding = widget.horizontalPadding;
    _brightnessValue = widget.brightnessValue;
    _useSystemBrightness = widget.useSystemBrightness;
  }

  int get _currentFontIndex {
    final idx = _availableFonts.indexWhere((f) => f.family == _fontFamily);
    return idx >= 0 ? idx : 0;
  }

  void _cycleFont() {
    final nextIndex = (_currentFontIndex + 1) % _availableFonts.length;
    final nextFont = _availableFonts[nextIndex];
    setState(() => _fontFamily = nextFont.family);
    widget.onFontFamilyChanged(nextFont.family);
  }

  String _translateThemeName(String name) {
    if (!AppStrings.isEn) return name;
    switch (name) {
      case 'Черный':
        return 'Black';
      case 'Серый':
        return 'Gray';
      case 'Белый':
        return 'White';
      case 'Сепия':
      case 'Бежевый':
        return 'Sepia';
      default:
        return name;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMenuDark = _theme.textColor.computeLuminance() > 0.5;
    final Color primaryTextColor =
        isMenuDark ? Colors.white : const Color(0xFF1E1B18);
    final Color secondaryTextColor =
        isMenuDark ? Colors.white60 : Colors.black54;
    final currentFontOption = _availableFonts[_currentFontIndex];

    return Container(
      decoration: BoxDecoration(
        color: _theme.menuColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppStrings.t('Настройки', 'Settings'),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'NotoSerif',
                      color: primaryTextColor,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 28, color: primaryTextColor),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Панель яркости
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _theme.backgroundColor.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t('Яркость', 'Brightness'),
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: primaryTextColor),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            value: _brightnessValue,
                            activeColor: const Color(0xFFFF7E35),
                            inactiveColor:
                                isMenuDark ? Colors.white24 : Colors.black12,
                            onChanged: _useSystemBrightness
                                ? null
                                : (value) {
                                    setState(() => _brightnessValue = value);
                                    widget.onBrightnessChanged(value);
                                  },
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: () {
                        final next = !_useSystemBrightness;
                        setState(() => _useSystemBrightness = next);
                        widget.onUseSystemBrightnessChanged(next);
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                              child: Text(
                            AppStrings.t(
                              'Использовать системную яркость',
                              'Use system brightness',
                            ),
                            style: TextStyle(
                                color: secondaryTextColor, fontSize: 13),
                          )),
                          Icon(
                            _useSystemBrightness
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: _useSystemBrightness
                                ? const Color(0xFFFF7E35)
                                : secondaryTextColor,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Выбор темы
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: readerThemes.map((theme) {
                  final isSelected = _theme.name == theme.name;
                  Color buttonBgColor = const Color(0xFFE7DFCF);
                  if (theme.name == 'Черный') buttonBgColor = Colors.black;
                  if (theme.name == 'Серый')
                    buttonBgColor = const Color(0xFF5A5A5A);
                  if (theme.name == 'Белый') buttonBgColor = Colors.white;

                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _theme = theme);
                        widget.onThemeChanged(theme);
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: buttonBgColor,
                          borderRadius: BorderRadius.circular(20),
                          border: isSelected
                              ? Border.all(
                                  color: const Color(0xFFFF7E35), width: 2)
                              : Border.all(
                                  color: isMenuDark
                                      ? Colors.white10
                                      : Colors.black12,
                                  width: 1),
                        ),
                        child: Center(
                          child: Text(
                            _translateThemeName(theme.name),
                            style: TextStyle(
                              color: theme.name == 'Черный' ||
                                      theme.name == 'Серый'
                                  ? Colors.white
                                  : Colors.black,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Панель шрифта и размера
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: GestureDetector(
                      onTap: _cycleFont,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(minHeight: 100),
                        decoration: BoxDecoration(
                          color: _theme.backgroundColor.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Center(
                              child: Text(
                                AppStrings.t('Шрифт', 'Font'),
                                style: TextStyle(
                                    fontSize: 13, color: secondaryTextColor),
                              ),
                            ),
                            Center(
                              child: Text(
                                currentFontOption.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: currentFontOption.family,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: primaryTextColor,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(_availableFonts.length,
                                  (index) {
                                final isCurrent = index == _currentFontIndex;
                                return Container(
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 2.5),
                                  width: isCurrent ? 8 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    color: isCurrent
                                        ? const Color(0xFFFF7E35)
                                        : (isMenuDark
                                            ? Colors.white24
                                            : Colors.black12),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(minHeight: 100),
                      decoration: BoxDecoration(
                        color: _theme.backgroundColor.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppStrings.t('Размер шрифта', 'Font size'),
                            style: TextStyle(
                                fontSize: 13, color: secondaryTextColor),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.remove_circle_outline,
                                    size: 28, color: primaryTextColor),
                                onPressed: () {
                                  if (_fontSizeMultiplier > 0.5) {
                                    setState(() => _fontSizeMultiplier -= 0.1);
                                    widget.onFontSizeDecrement();
                                  }
                                },
                              ),
                              Text(
                                '${(_fontSizeMultiplier * 100).round()}%',
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: primaryTextColor),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.add_circle_outline,
                                    size: 28, color: primaryTextColor),
                                onPressed: () {
                                  if (_fontSizeMultiplier < 2.0) {
                                    setState(() => _fontSizeMultiplier += 0.1);
                                    widget.onFontSizeIncrement();
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Интервал и боковые поля
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(minHeight: 100),
                      decoration: BoxDecoration(
                        color: _theme.backgroundColor.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppStrings.t('Интервал', 'Line height'),
                            style: TextStyle(
                                fontSize: 13, color: secondaryTextColor),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.remove_circle_outline,
                                    size: 24, color: primaryTextColor),
                                onPressed: () {
                                  if (_lineHeight > 1.25) {
                                    final next = double.parse(
                                        (_lineHeight - 0.1).toStringAsFixed(1));
                                    setState(() => _lineHeight = next);
                                    widget.onLineHeightChanged(next);
                                  }
                                },
                              ),
                              Text(
                                _lineHeight.toStringAsFixed(1),
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: primaryTextColor),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.add_circle_outline,
                                    size: 24, color: primaryTextColor),
                                onPressed: () {
                                  if (_lineHeight < 2.15) {
                                    final next = double.parse(
                                        (_lineHeight + 0.1).toStringAsFixed(1));
                                    setState(() => _lineHeight = next);
                                    widget.onLineHeightChanged(next);
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(minHeight: 100),
                      decoration: BoxDecoration(
                        color: _theme.backgroundColor.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppStrings.t('Поля', 'Margins'),
                            style: TextStyle(
                                fontSize: 13, color: secondaryTextColor),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.remove_circle_outline,
                                    size: 24, color: primaryTextColor),
                                onPressed: () {
                                  if (_horizontalPadding > 12) {
                                    final next = _horizontalPadding - 4;
                                    setState(() => _horizontalPadding = next);
                                    widget.onHorizontalPaddingChanged(next);
                                  }
                                },
                              ),
                              Text(
                                '${_horizontalPadding.round()}',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: primaryTextColor),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.add_circle_outline,
                                    size: 24, color: primaryTextColor),
                                onPressed: () {
                                  if (_horizontalPadding < 36) {
                                    final next = _horizontalPadding + 4;
                                    setState(() => _horizontalPadding = next);
                                    widget.onHorizontalPaddingChanged(next);
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
