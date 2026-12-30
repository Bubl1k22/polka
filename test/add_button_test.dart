import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/widgets/add_button.dart';

// Android's document provider reports unrecognised FB2 files as binary data.
class AndroidDocuments extends FileSelectorPlatform {
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    final allowsFb2 = acceptedTypeGroups!.any((group) =>
        (group.mimeTypes?.contains('application/octet-stream') ?? false) ||
        (group.mimeTypes?.contains('*/*') ?? false));
    return allowsFb2 ? XFile('/downloads/story.fb2') : null;
  }
}

void main() {
  testWidgets('Android can import FB2 reported as binary data', (tester) async {
    final original = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = AndroidDocuments();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      FileSelectorPlatform.instance = original;
      debugDefaultTargetPlatformOverride = null;
    });
    final picked = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AddButton(onFilePicked: picked.add)),
    ));
    await tester.tap(find.byType(AddButton));
    await tester.pumpAndSettle();
    expect(picked, ['/downloads/story.fb2']);
  });
}
