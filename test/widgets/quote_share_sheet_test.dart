import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/widgets/quote_share_sheet.dart';
import '../support/test_path_provider.dart';

class QuotePaths extends TestPathProvider {
  QuotePaths(super.directory);
  @override
  Future<String?> getTemporaryPath() async => directory;
}

void main() {
  late Directory directory;
  late PathProviderPlatform originalPaths;
  final galleryImages = <Uint8List>[];
  final sharedImages = <Uint8List>[];
  Completer<void>? galleryGate;
  bool failGallery = false;
  bool failShare = false;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('polka-quotes-');
    originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = QuotePaths(directory.path);
    galleryImages.clear();
    sharedImages.clear();
    galleryGate = null;
    failGallery = false;
    failShare = false;
    AppStrings.lang.value = 'ru';
  });
  tearDown(() {
    PathProviderPlatform.instance = originalPaths;
    directory.deleteSync(recursive: true);
  });

  Future<void> open(WidgetTester tester,
      {Size size = const Size(400, 900), bool long = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('gal'),
        (call) async {
      if (call.method == 'requestPermission') return true;
      if (call.method == 'putImageBytes') {
        if (failGallery) throw PlatformException(code: 'PERMISSION_DENIED');
        galleryImages.add((call.arguments as Map)['bytes'] as Uint8List);
        await galleryGate?.future;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      if (failShare) throw PlatformException(code: 'unavailable');
      final path = ((call.arguments as Map)['paths'] as List).single as String;
      sharedImages.add(File(path).readAsBytesSync());
      return '';
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(const MethodChannel('gal'), null);
      messenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'), null);
    });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => QuoteShareSheet(
                          quoteText: long
                              ? List.filled(80, 'Original test quote.')
                                  .join(' ')
                              : 'Ori\u00ADginal test quote.',
                          bookTitle: 'Original story',
                          author: long ? null : 'Test author',
                        ),
                      ),
                      child: const Text('Open quote'),
                    )))));
    await tester.tap(find.text('Open quote'));
    await tester.pumpAndSettle();
  }

  Future<void> finishExport(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  void expectPng(Uint8List bytes) {
    expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final data = ByteData.sublistView(bytes);
    expect(data.getUint32(16), greaterThan(0));
    expect(data.getUint32(20), greaterThan(0));
  }

  testWidgets('all four styles, including paper, load and clean soft hyphens',
      (tester) async {
    await open(tester);
    expect(find.text('Original test quote.'), findsOneWidget);
    expect(find.text('Test author'), findsOneWidget);
    for (final style in ['Тёмная', 'Светлая', 'Бумага', 'Полка']) {
      await tester.tap(find.byTooltip(style));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('long quotes remain scrollable in landscape', (tester) async {
    await open(tester, size: const Size(800, 320), long: true);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Поделиться цитатой'));
    expect(find.text('Поделиться цитатой').hitTestable(), findsOneWidget);
  });

  testWidgets('gallery receives an actual PNG and duplicate taps stay disabled',
      (tester) async {
    await open(tester);
    galleryGate = Completer<void>();
    await tester.tap(find.byIcon(Icons.download_rounded));
    await tester.tap(find.byIcon(Icons.download_rounded), warnIfMissed: false);
    for (var i = 0; i < 100 && galleryImages.isEmpty; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    expect(galleryImages, hasLength(1));
    expectPng(galleryImages.single);
    galleryGate!.complete();
    await finishExport(tester);
    expect(find.text('Сохранено в галерею'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('share receives a PNG file and native errors allow retry',
      (tester) async {
    await open(tester);
    failShare = true;
    await tester.tap(find.text('Поделиться цитатой'));
    await finishExport(tester);
    expect(find.text('Не удалось поделиться цитатой'), findsOneWidget);
    expect(tester.takeException(), isNull);
    failShare = false;
    await tester.tap(find.text('Поделиться цитатой'));
    await finishExport(tester);
    expect(sharedImages, hasLength(1));
    expectPng(sharedImages.single);
  });

  testWidgets('gallery errors are visible and do not leave export busy',
      (tester) async {
    await open(tester);
    failGallery = true;
    await tester.tap(find.byIcon(Icons.download_rounded));
    await finishExport(tester);
    expect(find.text('Не удалось сохранить картинку'), findsOneWidget);
    failGallery = false;
    await tester.tap(find.byIcon(Icons.download_rounded));
    await finishExport(tester);
    expect(galleryImages, hasLength(1));
    expectPng(galleryImages.single);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the sheet while capture starts is harmless',
      (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.download_rounded));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
