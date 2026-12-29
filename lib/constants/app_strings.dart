import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppStrings {
  static const _langKey = 'app_language';
  static final ValueNotifier<String> lang = ValueNotifier<String>('ru');

  static bool get isEn => lang.value == 'en';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    lang.value = prefs.getString(_langKey) ?? 'ru';
  }

  static Future<void> setLang(String code) async {
    lang.value = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, code);
  }

  static String t(String ru, String en) => isEn ? en : ru;
}
