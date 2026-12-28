import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'storage.dart';

/// Ek bhasha: code, English naam, apni lipi mein naam, TTS locale.
class AppLang {
  final String code;
  final String english;
  final String native;
  final String tts; // flutter_tts / Google TTS locale
  final bool rtl;
  const AppLang(this.code, this.english, this.native, this.tts, {this.rtl = false});

  Locale get locale => Locale(code);
}

/// App ki bhashayein. Text ki "key" English hai: 'Save'.tr -> hindi file mein "Save": "सेव करें".
/// Kisi bhasha mein koi line nahi mili to English hi dikhegi (app kabhi khaali text nahi dikhata).
class I18n {
  I18n._();

  static const langs = <AppLang>[
    AppLang('en', 'English', 'English', 'en-IN'),
    AppLang('hi', 'Hindi', 'हिन्दी', 'hi-IN'),
    AppLang('mr', 'Marathi', 'मराठी', 'mr-IN'),
    AppLang('gu', 'Gujarati', 'ગુજરાતી', 'gu-IN'),
    AppLang('bn', 'Bengali', 'বাংলা', 'bn-IN'),
    AppLang('pa', 'Punjabi', 'ਪੰਜਾਬੀ', 'pa-IN'),
    AppLang('ta', 'Tamil', 'தமிழ்', 'ta-IN'),
    AppLang('te', 'Telugu', 'తెలుగు', 'te-IN'),
    AppLang('kn', 'Kannada', 'ಕನ್ನಡ', 'kn-IN'),
    AppLang('ml', 'Malayalam', 'മലയാളം', 'ml-IN'),
    AppLang('or', 'Odia', 'ଓଡ଼ିଆ', 'or-IN'),
    AppLang('ur', 'Urdu', 'اردو', 'ur-IN', rtl: true),
  ];

  static List<Locale> get locales => langs.map((l) => l.locale).toList();

  static AppLang byCode(String? code) => langs.firstWhere((l) => l.code == code, orElse: () => langs.first);

  static AppLang get current => byCode(Store.appLang);

  static final _loaded = <String, Map<String, String>>{};

  static Future<Map<String, String>> _load(String code) async {
    if (code == 'en') return const {};
    if (_loaded.containsKey(code)) return _loaded[code]!;
    try {
      final raw = await rootBundle.loadString('assets/i18n/$code.json');
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map)..remove('@meta');
      _loaded[code] = map.map((k, v) => MapEntry(k, '$v'));
    } catch (e) {
      debugPrint('i18n: $code load failed $e');
      _loaded[code] = const {};
    }
    return _loaded[code]!;
  }

  /// main() mein runApp se pehle: saved bhasha ki file load
  static Future<void> init() async {
    final code = Store.appLang;
    AppTranslations.keysMap[code] = await _load(code);
  }

  /// Settings se bhasha badlo: file load, poori app turant nayi bhasha mein
  static Future<void> setLang(String code) async {
    final map = await _load(code);
    AppTranslations.keysMap[code] = map;
    Get.addTranslations({code: map});
    await Store.setAppLang(code);
    await Get.updateLocale(Locale(code));
  }
}

class AppTranslations extends Translations {
  static final Map<String, Map<String, String>> keysMap = {};
  @override
  Map<String, Map<String, String>> get keys => keysMap;
}

/// '@n vehicles'.trn({'n': '3'}) jaisa, par chhota
extension TrParams on String {
  String trn(Map<String, Object?> params) => trParams(params.map((k, v) => MapEntry(k, '$v')));
}
