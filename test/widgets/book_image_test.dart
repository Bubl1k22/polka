import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/widgets/book_image.dart';
import '../support/book_fixtures.dart';

void main() {
  testWidgets('raster cover renders and corrupt bytes have a visible fallback',
      (tester) async {
    await tester
        .pumpWidget(MaterialApp(home: BookImage(data: base64Decode(pixelPng))));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
    await tester.pumpWidget(
        MaterialApp(home: BookImage(data: Uint8List.fromList([1, 2, 3]))));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('SVG covers use the shared vector renderer', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: BookImage(
            data: Uint8List.fromList(utf8.encode(
                '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="red"/></svg>')))));
    await tester.pumpAndSettle();
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
