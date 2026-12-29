import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../models/parsed_book.dart';
import '../widgets/book_card.dart';

class AuthorsScreen extends StatefulWidget {
  final List<ParsedBook> books;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;

  final Widget drawer;
  final Widget hamburgerIcon;

  const AuthorsScreen({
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
  State<AuthorsScreen> createState() => _AuthorsScreenState();
}

String _formatAuthorName(String author) {
  final trimmed = author.trim();
  if (trimmed.isEmpty ||
      trimmed == 'Неизвестный автор' ||
      trimmed == 'Unknown author') {
    return trimmed;
  }

  final parts = trimmed.split(RegExp(r'\s+'));
  if (parts.length < 2) return trimmed;

  final initials = parts
      .sublist(0, parts.length - 1)
      .map((p) => p.endsWith('.') ? p : '${p[0].toUpperCase()}.')
      .join(' ');

  return '$initials ${parts.last}';
}

class _AuthorsScreenState extends State<AuthorsScreen> {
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

  String _getInitials(String author) {
    final parts = author.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String _pluralizeWorks(int count) {
    if (AppStrings.isEn) {
      return count == 1 ? '1 work' : '$count works';
    }
    final mod100 = count % 100;
    final mod10 = count % 10;
    if (mod100 >= 11 && mod100 <= 14) return '$count произведений';
    if (mod10 == 1) return '$count произведение';
    if (mod10 >= 2 && mod10 <= 4) return '$count произведения';
    return '$count произведений';
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, List<ParsedBook>> grouped = {};
    for (final book in widget.books) {
      final name = book.author.trim().isEmpty
          ? AppStrings.t('Неизвестный автор', 'Unknown author')
          : book.author.trim();
      grouped.putIfAbsent(name, () => []).add(book);
    }

    final allAuthors = grouped.keys.toList()..sort();
    final authors = _query.isEmpty
        ? allAuthors
        : allAuthors.where((a) => a.toLowerCase().contains(_query)).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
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
                  hintText:
                      AppStrings.t('Поиск авторов...', 'Search authors...'),
                  hintStyle: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 16),
                  border: InputBorder.none,
                ),
                onChanged: (value) {
                  setState(() => _query = value.trim().toLowerCase());
                },
              )
            : Text(
                AppStrings.t('Авторы', 'Authors'),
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
      body: authors.isEmpty
          ? Center(
              child: Text(
                _isSearching
                    ? AppStrings.t('Ничего не найдено', 'Nothing found')
                    : AppStrings.t('Пока нет авторов', 'No authors yet'),
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 16),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: authors.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final author = authors[index];
                final authorBooks = grouped[author]!;

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _AuthorBooksScreen(
                          author: author,
                          books: authorBooks,
                          onDeleteBook: widget.onDeleteBook,
                          onToggleFavorite: widget.onToggleFavorite,
                          isFavorite: widget.isFavorite,
                          getProgress: widget.getProgress,
                          onProgressChanged: widget.onProgressChanged,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.orange.withOpacity(0.15),
                            border: Border.all(
                              color: AppColors.orange.withOpacity(0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              _getInitials(author),
                              style: const TextStyle(
                                color: AppColors.orange,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formatAuthorName(author),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _pluralizeWorks(authorBooks.length),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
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

class _AuthorBooksScreen extends StatelessWidget {
  final String author;
  final List<ParsedBook> books;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;

  const _AuthorBooksScreen({
    required this.author,
    required this.books,
    required this.onDeleteBook,
    required this.onToggleFavorite,
    required this.isFavorite,
    required this.getProgress,
    required this.onProgressChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          _formatAuthorName(author),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 20),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: books.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final book = books[index];
          return BookCard(
            book: book,
            isFavorite: isFavorite(book),
            progress: getProgress(book),
            onFavoriteToggle: () => onToggleFavorite(book),
            onDelete: () {
              onDeleteBook(book);
              Navigator.pop(context);
            },
            onProgressChanged: (value) => onProgressChanged(book, value),
          );
        },
      ),
    );
  }
}
