import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Shared image rendering for book covers and content, including EPUB SVGs.
class BookImage extends StatelessWidget {
  final Uint8List data;
  final BoxFit fit;
  final double? width;
  final double? height;
  const BookImage(
      {super.key,
      required this.data,
      this.fit = BoxFit.contain,
      this.width,
      this.height});
  @override
  Widget build(BuildContext context) {
    Widget fallback() => const Center(child: Icon(Icons.broken_image_outlined));
    final prefix = utf8.decode(data.take(1024).toList(), allowMalformed: true);
    if (RegExp(r'<(?:\w+:)?svg[\s>]').hasMatch(prefix)) {
      return SvgPicture.memory(data,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => fallback());
    }
    return Image.memory(data,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback());
  }
}
