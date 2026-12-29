import '../widgets/book_image.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../models/parsed_book.dart';

class TrashScreen extends StatelessWidget {
  final List<ParsedBook> trashedBooks;
  final Function(ParsedBook book) onRestoreBook;
  final Function(ParsedBook book) onDeletePermanently;
  final VoidCallback onEmptyTrash;

  final Widget drawer;
  final Widget hamburgerIcon;

  const TrashScreen({
    super.key,
    required this.trashedBooks,
    required this.onRestoreBook,
    required this.onDeletePermanently,
    required this.onEmptyTrash,
    required this.drawer,
    required this.hamburgerIcon,
  });

  void _confirmEmptyTrash(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(
          AppStrings.t('Очистить корзину?', 'Empty trash?'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
        ),
        content: Text(
          AppStrings.t(
            'Все книги в корзине будут удалены без возможности восстановления.',
            'All books in trash will be permanently deleted.',
          ),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppStrings.t('Отмена', 'Cancel'),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onEmptyTrash();
            },
            child: Text(
              AppStrings.t('Очистить', 'Empty'),
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: drawer,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: hamburgerIcon,
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(
          AppStrings.t('Корзина', 'Trash'),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
        ),
        actions: [
          if (trashedBooks.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined,
                  color: Colors.redAccent, size: 26),
              onPressed: () => _confirmEmptyTrash(context),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: trashedBooks.isEmpty
          ? Center(
              child: Text(
                AppStrings.t('Корзина пуста', 'Trash is empty'),
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 16),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: trashedBooks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final book = trashedBooks[index];
                return Container(
                  height: 130,
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Row(
                      children: [
                        Container(
                          width: 90,
                          height: 130,
                          color: Colors.black.withOpacity(0.3),
                          child: book.cover != null
                              ? BookImage(data: book.cover!, fit: BoxFit.cover)
                              : const Icon(Icons.book_rounded,
                                  color: Colors.white12, size: 36),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      book.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      book.author,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 36,
                                        child: OutlinedButton(
                                          onPressed: () => onRestoreBook(book),
                                          style: OutlinedButton.styleFrom(
                                            side: const BorderSide(
                                                color: AppColors.orange),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                            ),
                                            padding: EdgeInsets.zero,
                                          ),
                                          child: Text(
                                            AppStrings.t('Вернуть', 'Restore'),
                                            style: const TextStyle(
                                                color: AppColors.orange,
                                                fontSize: 12),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: SizedBox(
                                        height: 36,
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              onDeletePermanently(book),
                                          style: OutlinedButton.styleFrom(
                                            side: const BorderSide(
                                                color: Colors.redAccent),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                            ),
                                            padding: EdgeInsets.zero,
                                          ),
                                          child: Text(
                                            AppStrings.t('Удалить', 'Delete'),
                                            style: const TextStyle(
                                                color: Colors.redAccent,
                                                fontSize: 12),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
