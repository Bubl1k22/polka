import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../models/parsed_book.dart';
import '../widgets/book_card.dart';
import '../widgets/add_button.dart';

class LibraryScreen extends StatefulWidget {
  final List<ParsedBook> books;
  final Map<String, List<String>> collections;
  final Function(String collectionName, String bookPath)
      onToggleBookInCollection;
  final Function(String path) onAddBook;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;

  final Widget drawer;
  final Widget hamburgerIcon;

  const LibraryScreen({
    super.key,
    required this.books,
    required this.collections,
    required this.onToggleBookInCollection,
    required this.onAddBook,
    required this.onDeleteBook,
    required this.onToggleFavorite,
    required this.isFavorite,
    required this.getProgress,
    required this.onProgressChanged,
    required this.drawer,
    required this.hamburgerIcon,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        _query = '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredBooks = _query.isEmpty
        ? widget.books
        : widget.books.where((book) {
            return book.title.toLowerCase().contains(_query) ||
                book.author.toLowerCase().contains(_query);
          }).toList();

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
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style:
                    const TextStyle(color: AppColors.textPrimary, fontSize: 16),
                cursorColor: AppColors.orange,
                decoration: InputDecoration(
                  hintText: AppStrings.t('Поиск книг...', 'Search books...'),
                  hintStyle: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 16),
                  border: InputBorder.none,
                ),
                onChanged: (value) {
                  setState(() => _query = value.trim().toLowerCase());
                },
              )
            : Text(
                AppStrings.t('Моя библиотека', 'My Library'),
                style:
                    const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
              ),
        actions: [
          IconButton(
            icon: Icon(
              _isSearching ? Icons.close : Icons.search,
              color: AppColors.textPrimary,
              size: 28,
            ),
            onPressed: _toggleSearch,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isSearching && filteredBooks.isEmpty
          ? Center(
              child: Text(
                AppStrings.t('Ничего не найдено', 'Nothing found'),
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 16),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              itemCount: _isSearching
                  ? filteredBooks.length
                  : filteredBooks.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                if (index < filteredBooks.length) {
                  final book = filteredBooks[index];
                  return BookCard(
                    book: book,
                    isFavorite: widget.isFavorite(book),
                    progress: widget.getProgress(book),
                    onFavoriteToggle: () => widget.onToggleFavorite(book),
                    onDelete: () => widget.onDeleteBook(book),
                    onProgressChanged: (value) =>
                        widget.onProgressChanged(book, value),
                    collections: widget.collections,
                    onToggleBookInCollection: widget.onToggleBookInCollection,
                  );
                }
                return AddButton(onFilePicked: widget.onAddBook);
              },
            ),
    );
  }
}
