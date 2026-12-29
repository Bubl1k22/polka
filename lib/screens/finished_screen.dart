import '../widgets/book_image.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../models/parsed_book.dart';
import 'reader/reader_screen.dart';

class FinishedScreen extends StatelessWidget {
  final List<ParsedBook> books;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;
  final Widget drawer;
  final Widget hamburgerIcon;

  const FinishedScreen({
    super.key,
    required this.books,
    required this.onDeleteBook,
    required this.onToggleFavorite,
    required this.isFavorite,
    required this.getProgress,
    required this.onProgressChanged,
    required this.drawer,
    required this.hamburgerIcon,
  });

  @override
  Widget build(BuildContext context) {
    final finishedBooks = books.where((b) => getProgress(b) >= 0.98).toList();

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
          AppStrings.t('Прочитанные', 'Finished'),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
        ),
      ),
      body: finishedBooks.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 56,
                      color: AppColors.textSecondary.withOpacity(0.4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.t(
                        'Пока нет прочитанных книг',
                        'No finished books yet',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: finishedBooks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final book = finishedBooks[index];
                final fav = isFavorite(book);

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReaderScreen(
                          book: book,
                          initialProgress: getProgress(book),
                          onProgressChanged: (p) => onProgressChanged(book, p),
                        ),
                      ),
                    );
                  },
                  onLongPress: () => onDeleteBook(book),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 56,
                            height: 82,
                            child: book.cover != null
                                ? BookImage(
                                    data: book.cover!, fit: BoxFit.cover)
                                : Container(
                                    color: AppColors.background,
                                    child: const Icon(
                                      Icons.menu_book_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                book.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                book.author,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.orange,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppStrings.t('Прочитано', 'Finished'),
                                    style: const TextStyle(
                                      color: AppColors.orange,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            fav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: fav
                                ? AppColors.orange
                                : AppColors.textSecondary,
                          ),
                          onPressed: () => onToggleFavorite(book),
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
