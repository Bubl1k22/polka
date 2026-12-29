import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.lang.value = 'ru';
  });

  testWidgets('empty library opens and navigates to settings', (tester) async {
    await tester.pumpWidget(const app.PolkaApp());
    await tester.pumpAndSettle();
    expect(find.text('Моя библиотека'), findsOneWidget);
    expect(find.text('Добавить книги'), findsOneWidget);
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Настройки').last);
    await tester.pumpAndSettle();
    expect(find.text('Полноэкранный режим'), findsOneWidget);
  });

  testWidgets('startup applies saved full-screen mode', (tester) async {
    SharedPreferences.setMockInitialValues({'settings_full_screen': true});
    final modes = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
          modes.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await app.main();
    await tester.pumpAndSettle();
    expect(modes, contains('SystemUiMode.immersiveSticky'));
  });
}
