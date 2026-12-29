// lib/screens/reader/reader_themes.dart
import 'package:flutter/material.dart';

class ReaderTheme {
  final String name;
  final Color backgroundColor;
  final Color textColor;
  final Color menuColor;

  const ReaderTheme({
    required this.name,
    required this.backgroundColor,
    required this.textColor,
    required this.menuColor,
  });
}

final List<ReaderTheme> readerThemes = [
  const ReaderTheme(
    name: 'Сепия',
    backgroundColor: Color(0xFFD8D2C4),
    textColor: Color(0xFF2D2A26),
    menuColor: Color(0xFFE7DFCF),
  ),
  const ReaderTheme(
    name: 'Черный',
    backgroundColor: Color(0xFF121212),
    textColor: Color(0xFFE0E0E0),
    menuColor: Color(0xFF1E1E1E),
  ),
  const ReaderTheme(
    name: 'Серый',
    backgroundColor: Color(0xFF5A5A5A),
    textColor: Color(0xFFFFFFFF),
    menuColor: Color(0xFF424242),
  ),
  const ReaderTheme(
    name: 'Белый',
    backgroundColor: Color(0xFFFFFFFF),
    textColor: Color(0xFF121212),
    menuColor: Color(0xFFF5F5F5),
  ),
];
