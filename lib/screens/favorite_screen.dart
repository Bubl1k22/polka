import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../models/parsed_book.dart';
import '../widgets/book_card.dart';

class FavoriteScreen extends StatelessWidget {
  final List<ParsedBook> favoriteBooks;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;

  final Widget drawer;
  final Widget hamburgerIcon;

  const FavoriteScreen({
    super.key,
    required this.favoriteBooks,
    required this.onDeleteBook,
    required this.onToggleFavorite,
    required this.getProgress,
    required this.onProgressChanged,
    required this.drawer,
    required this.hamburgerIcon,
  });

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
          AppStrings.t('Избранное', 'Favorites'),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
        ),
      ),
      body: favoriteBooks.isEmpty
          ? Center(
              child: Text(
                AppStrings.t('Нет избранных книг', 'No favorite books'),
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 16),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: favoriteBooks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final book = favoriteBooks[index];
                return BookCard(
                  book: book,
                  isFavorite: true,
                  progress: getProgress(book),
                  onFavoriteToggle: () => onToggleFavorite(book),
                  onDelete: () => onDeleteBook(book),
                  onProgressChanged: (value) => onProgressChanged(book, value),
                );
              },
            ),
    );
  }
}
