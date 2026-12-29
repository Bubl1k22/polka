import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polka/constants/app_strings.dart';
import 'package:polka/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.lang.value = 'en';
  });
  testWidgets(
      'settings persist fullscreen, startup behavior and interface language',
      (tester) async {
    final modes = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setEnabledSystemUIMode')
        modes.add(call.arguments as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(const PolkaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('settings_full_screen'), isTrue);
    expect(prefs.getBool('settings_open_last_book'), isTrue);
    expect(modes, contains('SystemUiMode.immersiveSticky'));
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(modes.last, 'SystemUiMode.edgeToEdge');
    await tester.tap(find.text('Interface language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(find.text('Полноэкранный режим'), findsOneWidget);
    expect(prefs.getString('app_language'), 'ru');
    await AppStrings.load();
    expect(AppStrings.isEn, isFalse);
    await tester.tap(find.text('Язык интерфейса'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Full-screen mode'), findsOneWidget);
  });
}
