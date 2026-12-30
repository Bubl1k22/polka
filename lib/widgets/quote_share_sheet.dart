import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';

class _QuoteCardStyle {
  final String name;
  final Color bg;
  final String? bgImage;
  final Color text;
  final Color secondary;
  final Color accent;

  const _QuoteCardStyle({
    required this.name,
    required this.bg,
    this.bgImage,
    required this.text,
    required this.secondary,
    required this.accent,
  });
}

class QuoteShareSheet extends StatefulWidget {
  final String quoteText;
  final String bookTitle;
  final String? author;

  const QuoteShareSheet({
    super.key,
    required this.quoteText,
    required this.bookTitle,
    this.author,
  });

  @override
  State<QuoteShareSheet> createState() => _QuoteShareSheetState();
}

class _QuoteShareSheetState extends State<QuoteShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  int _selectedStyle = 0;
  bool _isSharing = false;
  bool _isSaving = false;

  static const _styles = [
    _QuoteCardStyle(
      name: 'Тёмная',
      bg: Color(0xFF161618),
      text: Color(0xFFF3F3F3),
      secondary: Color(0xFF9A9AA0),
      accent: AppColors.orange,
    ),
    _QuoteCardStyle(
      name: 'Светлая',
      bg: Color(0xFFF7F5F0),
      text: Color(0xFF231F20),
      secondary: Color(0xFF766F68),
      accent: AppColors.orange,
    ),
    _QuoteCardStyle(
      name: 'Бумага',
      bg: Color(0xFFE8E4DC),
      bgImage: 'assets/images/paper_texture.jpg',
      text: Color(0xFF1E1B18),
      secondary: Color(0xFF5F5953),
      accent: AppColors.orange,
    ),
    _QuoteCardStyle(
      name: 'Полка',
      bg: AppColors.orange,
      text: Color(0xFF141414),
      secondary: Color(0xFF3A2012),
      accent: Color(0xFF141414),
    ),
  ];

  Future<ui.Image?> _captureCardImage() async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    return boundary.toImage(pixelRatio: 2.5);
  }

  Future<void> _saveCard() => _exportCard(save: true);

  Future<void> _shareCard() => _exportCard(save: false);

  Future<void> _exportCard({required bool save}) async {
    if (_isSaving || _isSharing) return;
    setState(() {
      _isSaving = save;
      _isSharing = !save;
    });
    ui.Image? image;
    try {
      image = await _captureCardImage();
      if (image == null || !mounted) return;
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData?.buffer.asUint8List();
      if (bytes == null || !mounted) return;

      if (save) {
        await Gal.putImageBytes(
          bytes,
          name: 'polka_quote_${DateTime.now().millisecondsSinceEpoch}',
        );
        if (mounted) {
          HapticFeedback.lightImpact();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(AppStrings.t('Сохранено в галерею', 'Saved to gallery')),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ));
        }
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(
            '${dir.path}/polka_quote_${DateTime.now().millisecondsSinceEpoch}.png');
        await file.writeAsBytes(bytes);
        if (!mounted) return;
        final box = context.findRenderObject() as RenderBox;
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(save
              ? AppStrings.t(
                  'Не удалось сохранить картинку', 'Failed to save image')
              : AppStrings.t(
                  'Не удалось поделиться цитатой', 'Failed to share quote')),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      image?.dispose();
      if (mounted)
        setState(() {
          _isSaving = false;
          _isSharing = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _styles[_selectedStyle];
    final cleanQuote = widget.quoteText.replaceAll('\u00AD', '').trim();
    final hasAuthor = widget.author != null && widget.author!.trim().isNotEmpty;

    return SingleChildScrollView(
      child: Container(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).padding.bottom + 20,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFF1C1C1E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),

            // Скругление оставляем только для превью, внутрь RepaintBoundary идёт чистый прямоугольник
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: RepaintBoundary(
                key: _cardKey,
                child: Container(
                  width: double.infinity,
                  color: style.bg,
                  child: Stack(
                    children: [
                      if (style.bgImage != null)
                        Positioned.fill(
                          child: Image.asset(
                            style.bgImage!,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '“',
                              style: TextStyle(
                                fontFamily: 'NotoSerif',
                                fontSize: 42,
                                height: 0.7,
                                color: style.accent,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 280),
                              child: Text(
                                cleanQuote,
                                overflow: TextOverflow.fade,
                                style: TextStyle(
                                  fontFamily: 'NotoSerif',
                                  fontSize: cleanQuote.length > 220 ? 14 : 17,
                                  height: 1.5,
                                  color: style.text,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.bookTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: style.text,
                                        ),
                                      ),
                                      if (hasAuthor) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          widget.author!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: style.secondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Image.asset(
                                  'assets/images/logo.png',
                                  height: 22,
                                  color: style.accent,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Выбор стиля карточки
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_styles.length, (index) {
                final s = _styles[index];
                final isSelected = index == _selectedStyle;
                return Tooltip(
                  message: s.name,
                  child: GestureDetector(
                    onTap: (_isSaving || _isSharing)
                        ? null
                        : () => setState(() => _selectedStyle = index),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: s.bg,
                        shape: BoxShape.circle,
                        image: s.bgImage != null
                            ? DecorationImage(
                                image: AssetImage(s.bgImage!),
                                fit: BoxFit.cover,
                              )
                            : null,
                        border: Border.all(
                          color: isSelected ? AppColors.orange : Colors.white24,
                          width: isSelected ? 2.5 : 1,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 18),

            // Кнопки: скачать в галерею + поделиться
            Row(
              children: [
                SizedBox(
                  width: 50,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: (_isSaving || _isSharing) ? null : _saveCard,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2C2C2E),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 22),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: (_isSharing || _isSaving) ? null : _shareCard,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      icon: _isSharing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.ios_share_rounded, size: 20),
                      label: Text(
                        AppStrings.t('Поделиться цитатой', 'Share quote'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
