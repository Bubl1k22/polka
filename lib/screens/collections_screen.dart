import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../models/parsed_book.dart';
import '../widgets/book_card.dart';

class CollectionsScreen extends StatelessWidget {
  final List<ParsedBook> books;
  final Map<String, List<String>> collections;
  final Function(String name) onCreateCollection;
  final Function(String name) onDeleteCollection;
  final Function(String collectionName, String bookPath)
      onToggleBookInCollection;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;
  final Widget drawer;
  final Widget hamburgerIcon;

  const CollectionsScreen({
    super.key,
    required this.books,
    required this.collections,
    required this.onCreateCollection,
    required this.onDeleteCollection,
    required this.onToggleBookInCollection,
    required this.onDeleteBook,
    required this.onToggleFavorite,
    required this.isFavorite,
    required this.getProgress,
    required this.onProgressChanged,
    required this.drawer,
    required this.hamburgerIcon,
  });

  String _pluralizeBooks(int count) {
    if (AppStrings.isEn) {
      return count == 1 ? '1 book' : '$count books';
    }
    final mod100 = count % 100;
    final mod10 = count % 10;
    if (mod100 >= 11 && mod100 <= 14) return '$count книг';
    if (mod10 == 1) return '$count книга';
    if (mod10 >= 2 && mod10 <= 4) return '$count книги';
    return '$count книг';
  }

  void _showCreateDialog(BuildContext context) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppStrings.t('Новая коллекция', 'New collection'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
          cursorColor: AppColors.orange,
          decoration: InputDecoration(
            hintText: AppStrings.t('Например: Классика', 'e.g. Classics'),
            hintStyle: const TextStyle(color: AppColors.textSecondary),
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.divider),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.orange),
            ),
          ),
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
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                onCreateCollection(name);
              }
              Navigator.pop(ctx);
            },
            child: Text(
              AppStrings.t('Создать', 'Create'),
              style: const TextStyle(color: AppColors.orange),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteCollection(BuildContext context, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppStrings.t('Удалить коллекцию?', 'Delete collection?'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
        ),
        content: Text(
          AppStrings.t(
            'Коллекция «$name» будет удалена. Книги останутся в библиотеке.',
            'Collection "$name" will be deleted. Books will remain in your library.',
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
              onDeleteCollection(name);
            },
            child: Text(
              AppStrings.t('Удалить', 'Delete'),
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = collections.keys.toList();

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
          AppStrings.t('Коллекции', 'Collections'),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded,
                color: AppColors.textPrimary, size: 28),
            onPressed: () => _showCreateDialog(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: names.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.collections_bookmark_outlined,
                      size: 56,
                      color: AppColors.textSecondary.withOpacity(0.4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.t(
                        'Пока нет коллекций',
                        'No collections yet',
                      ),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => _showCreateDialog(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: const Color(0xFF802E00),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        AppStrings.t('Создать коллекцию', 'Create collection'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: names.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final name = names[index];
                final paths = collections[name] ?? [];
                final collectionBooks =
                    books.where((b) => paths.contains(b.filePath)).toList();

                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _CollectionBooksScreen(
                          collectionName: name,
                          allBooks: books,
                          initialPaths: List<String>.from(paths),
                          onToggleBook: (path) =>
                              onToggleBookInCollection(name, path),
                          onDeleteBook: onDeleteBook,
                          onToggleFavorite: onToggleFavorite,
                          isFavorite: isFavorite,
                          getProgress: getProgress,
                          onProgressChanged: onProgressChanged,
                        ),
                      ),
                    );
                  },
                  onLongPress: () => _confirmDeleteCollection(context, name),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: AppColors.orange.withOpacity(0.15),
                            border: Border.all(
                              color: AppColors.orange.withOpacity(0.4),
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.collections_bookmark_rounded,
                            color: AppColors.orange,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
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
                                _pluralizeBooks(collectionBooks.length),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () =>
                              _confirmDeleteCollection(context, name),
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

class _CollectionBooksScreen extends StatefulWidget {
  final String collectionName;
  final List<ParsedBook> allBooks;
  final List<String> initialPaths;
  final Function(String bookPath) onToggleBook;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;

  const _CollectionBooksScreen({
    required this.collectionName,
    required this.allBooks,
    required this.initialPaths,
    required this.onToggleBook,
    required this.onDeleteBook,
    required this.onToggleFavorite,
    required this.isFavorite,
    required this.getProgress,
    required this.onProgressChanged,
  });

  @override
  State<_CollectionBooksScreen> createState() => _CollectionBooksScreenState();
}

class _CollectionBooksScreenState extends State<_CollectionBooksScreen> {
  late Set<String> _selectedPaths;

  @override
  void initState() {
    super.initState();
    _selectedPaths = widget.initialPaths.toSet();
  }

  void _showManageBooksSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.65,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      AppStrings.t('Добавить книги', 'Add books'),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.divider),
                  Expanded(
                    child: widget.allBooks.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.t(
                                'В библиотеке пока нет книг',
                                'No books in library yet',
                              ),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: widget.allBooks.length,
                            itemBuilder: (_, index) {
                              final book = widget.allBooks[index];
                              final isChecked =
                                  _selectedPaths.contains(book.filePath);

                              return CheckboxListTile(
                                value: isChecked,
                                activeColor: AppColors.orange,
                                checkColor: const Color(0xFF802E00),
                                title: Text(
                                  book.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                  ),
                                ),
                                subtitle: Text(
                                  book.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                onChanged: (_) {
                                  setState(() {
                                    if (isChecked) {
                                      _selectedPaths.remove(book.filePath);
                                    } else {
                                      _selectedPaths.add(book.filePath);
                                    }
                                  });
                                  setSheetState(() {});
                                  widget.onToggleBook(book.filePath);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final collectionBooks = widget.allBooks
        .where((b) => _selectedPaths.contains(b.filePath))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          widget.collectionName,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 20),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded,
                color: AppColors.textPrimary, size: 28),
            onPressed: _showManageBooksSheet,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: collectionBooks.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppStrings.t(
                      'В этой коллекции пока пусто',
                      'This collection is empty',
                    ),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _showManageBooksSheet,
                    child: Text(
                      AppStrings.t('Добавить книги', 'Add books'),
                      style: const TextStyle(
                        color: AppColors.orange,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: collectionBooks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final book = collectionBooks[index];
                return BookCard(
                  book: book,
                  isFavorite: widget.isFavorite(book),
                  progress: widget.getProgress(book),
                  onFavoriteToggle: () {
                    widget.onToggleFavorite(book);
                    setState(() {});
                  },
                  onDelete: () {
                    widget.onDeleteBook(book);
                    setState(() => _selectedPaths.remove(book.filePath));
                  },
                  onProgressChanged: (v) {
                    widget.onProgressChanged(book, v);
                    setState(() {});
                  },
                );
              },
            ),
    );
  }
}
