import 'package:flutter/material.dart';
import '../../models/parsed_book.dart';

/// Shared metrics for pagination and rendering, so measurement matches display.
class ReaderTypography {
  final String fontFamily;
  final double fontSize;
  final double lineHeight;
  final Color textColor;
  const ReaderTypography(
      {required this.fontFamily,
      required this.fontSize,
      required this.lineHeight,
      required this.textColor});
  TextStyle get body => TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: lineHeight,
      letterSpacing: 0.15,
      color: textColor);
  TextStyle get title => TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize * 1.5,
      height: 1.35,
      fontWeight: FontWeight.w700,
      color: textColor);
  TextStyle get bookTitle => TextStyle(
      fontFamily: fontFamily,
      fontSize: 34,
      height: 1.2,
      fontWeight: FontWeight.w700,
      color: textColor);
  TextStyle paragraph(ParagraphType type) => switch (type) {
        ParagraphType.normal => body,
        ParagraphType.subtitle =>
          body.copyWith(fontSize: fontSize * 1.15, fontWeight: FontWeight.w700),
        ParagraphType.epigraph || ParagraphType.cite => body.copyWith(
            fontStyle: FontStyle.italic,
            color: textColor.withValues(alpha: 0.85)),
        ParagraphType.textAuthor => body.copyWith(
            fontStyle: FontStyle.italic,
            fontSize: fontSize * 0.9,
            color: textColor.withValues(alpha: 0.75)),
        ParagraphType.poem => body.copyWith(
            fontStyle: FontStyle.italic,
            height: (lineHeight - 0.15).clamp(1.1, 2.2)),
      };
  TextAlign align(ParagraphType type) => switch (type) {
        ParagraphType.subtitle => TextAlign.center,
        ParagraphType.epigraph || ParagraphType.textAuthor => TextAlign.right,
        ParagraphType.poem => TextAlign.left,
        _ => TextAlign.justify,
      };
  double spacing(ParagraphType type) => switch (type) {
        ParagraphType.normal => 4,
        ParagraphType.poem => 6,
        ParagraphType.subtitle => 20,
        _ => 10,
      };
  double inset(ParagraphType type) => switch (type) {
        ParagraphType.poem ||
        ParagraphType.cite ||
        ParagraphType.epigraph =>
          24,
        _ => 0,
      };
  String paragraphText(ParagraphElement element) =>
      element.type == ParagraphType.normal && !element.isContinuation
          ? '\u00A0\u00A0\u00A0\u00A0${element.text}'
          : element.text;
}
