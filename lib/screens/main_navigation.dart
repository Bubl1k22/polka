import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../models/parsed_book.dart';
import '../widgets/app_drawer.dart';
import 'authors_screen.dart';
import 'collections_screen.dart';
import 'favorite_screen.dart';
import 'finished_screen.dart';
import 'library_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'trash_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final List<ParsedBook> books;
  final List<ParsedBook> favoriteBooks;
  final List<ParsedBook> trashedBooks;
  final Map<String, List<String>> collections;

  final Function(String name) onCreateCollection;
  final Function(String name) onDeleteCollection;
  final Function(String collectionName, String bookPath)
      onToggleBookInCollection;
  final Function(String path) onAddBook;
  final Function(ParsedBook book) onDeleteBook;
  final Function(ParsedBook book) onRestoreBook;
  final Function(ParsedBook book) onDeletePermanently;
  final VoidCallback onEmptyTrash;
  final Function(ParsedBook book) onToggleFavorite;
  final bool Function(ParsedBook book) isFavorite;
  final double Function(ParsedBook book) getProgress;
  final Function(ParsedBook book, double progress) onProgressChanged;

  const MainNavigationScreen({
    super.key,
    required this.books,
    required this.favoriteBooks,
    required this.trashedBooks,
    required this.collections,
    required this.onCreateCollection,
    required this.onDeleteCollection,
    required this.onToggleBookInCollection,
    required this.onAddBook,
    required this.onDeleteBook,
    required this.onRestoreBook,
    required this.onDeletePermanently,
    required this.onEmptyTrash,
    required this.onToggleFavorite,
    required this.isFavorite,
    required this.getProgress,
    required this.onProgressChanged,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;
  int _statsRefreshTick = 0;

  void _onDrawerItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      if (index == 7) _statsRefreshTick++;
    });
  }

  Widget _buildHamburgerIcon() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(width: 24, height: 2.5, color: AppColors.textPrimary),
        const SizedBox(height: 5),
        Container(width: 16, height: 2.5, color: AppColors.textPrimary),
        const SizedBox(height: 5),
        Container(width: 20, height: 2.5, color: AppColors.textPrimary),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final drawer = AppDrawer(
      selectedIndex: _selectedIndex,
      onItemSelected: _onDrawerItemTapped,
    );

    return Scaffold(
      drawer: drawer,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          LibraryScreen(
            books: widget.books,
            collections: widget.collections,
            onToggleBookInCollection: widget.onToggleBookInCollection,
            onAddBook: widget.onAddBook,
            onDeleteBook: widget.onDeleteBook,
            onToggleFavorite: widget.onToggleFavorite,
            isFavorite: widget.isFavorite,
            getProgress: widget.getProgress,
            onProgressChanged: widget.onProgressChanged,
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          FavoriteScreen(
            favoriteBooks: widget.favoriteBooks,
            onDeleteBook: widget.onDeleteBook,
            onToggleFavorite: widget.onToggleFavorite,
            getProgress: widget.getProgress,
            onProgressChanged: widget.onProgressChanged,
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          AuthorsScreen(
            books: widget.books,
            onDeleteBook: widget.onDeleteBook,
            onToggleFavorite: widget.onToggleFavorite,
            isFavorite: widget.isFavorite,
            getProgress: widget.getProgress,
            onProgressChanged: widget.onProgressChanged,
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          TrashScreen(
            trashedBooks: widget.trashedBooks,
            onRestoreBook: widget.onRestoreBook,
            onDeletePermanently: widget.onDeletePermanently,
            onEmptyTrash: widget.onEmptyTrash,
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          SettingsScreen(
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          FinishedScreen(
            books: widget.books,
            onDeleteBook: widget.onDeleteBook,
            onToggleFavorite: widget.onToggleFavorite,
            isFavorite: widget.isFavorite,
            getProgress: widget.getProgress,
            onProgressChanged: widget.onProgressChanged,
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          CollectionsScreen(
            books: widget.books,
            collections: widget.collections,
            onCreateCollection: widget.onCreateCollection,
            onDeleteCollection: widget.onDeleteCollection,
            onToggleBookInCollection: widget.onToggleBookInCollection,
            onDeleteBook: widget.onDeleteBook,
            onToggleFavorite: widget.onToggleFavorite,
            isFavorite: widget.isFavorite,
            getProgress: widget.getProgress,
            onProgressChanged: widget.onProgressChanged,
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
          ),
          StatsScreen(
            drawer: drawer,
            hamburgerIcon: _buildHamburgerIcon(),
            refreshTick: _statsRefreshTick,
          ),
        ],
      ),
    );
  }
}
