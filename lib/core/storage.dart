import 'dart:ui' show PlatformDispatcher;

import 'package:get_storage/get_storage.dart';

/// Local storage (token, user, theme, cached config)
class Store {
  static final GetStorage _box = GetStorage();

  static const _token = 'auth_token';
  static const _user = 'auth_user';
  static const _themeMode = 'theme_mode'; // system | light | dark
  static const _accent = 'theme_accent';
  static const _config = 'app_config';
  static const _hideAmounts = 'hide_amounts';
  static const _appLang = 'app_lang';
  static const _voiceLang = 'voice_lang';
  static const _alertSound = 'alert_sound'; // voice | beep | off

  static Future<void> init() => GetStorage.init();

  static String? get token => _box.read<String>(_token);
  static Future<void> setToken(String t) => _box.write(_token, t);
  static bool get isLoggedIn => (token ?? '').isNotEmpty;

  static Map<String, dynamic>? get user {
    final d = _box.read(_user);
    return d == null ? null : Map<String, dynamic>.from(d);
  }

  static Future<void> setUser(Map<String, dynamic> u) => _box.write(_user, u);

  static String get themeMode => _box.read<String>(_themeMode) ?? 'system';
  static Future<void> setThemeMode(String m) => _box.write(_themeMode, m);
  static String get accent => _box.read<String>(_accent) ?? 'plate';
  static Future<void> setAccent(String a) => _box.write(_accent, a);

  static bool get hideAmounts => _box.read<bool>(_hideAmounts) ?? false;
  static Future<void> setHideAmounts(bool v) => _box.write(_hideAmounts, v);

  /// App ki bhasha (en, hi, mr ...). Pehli baar: phone ki bhasha agar list mein ho, warna English.
  static String get appLang => _box.read<String>(_appLang) ?? _deviceLang();
  static Future<void> setAppLang(String c) => _box.write(_appLang, c);

  /// Gaadi kis bhasha mein bole. App ki bhasha se alag ho sakti hai.
  static String get voiceLang => _box.read<String>(_voiceLang) ?? appLang;
  static Future<void> setVoiceLang(String c) => _box.write(_voiceLang, c);

  /// Scan alert par: voice = gaadi bolti hai, beep = sirf beep, off = sirf notification ki ting
  static String get alertSound => _box.read<String>(_alertSound) ?? 'voice';
  static Future<void> setAlertSound(String s) => _box.write(_alertSound, s);

  static String _deviceLang() {
    const ok = {'en', 'hi', 'mr', 'gu', 'bn', 'pa', 'ta', 'te', 'kn', 'ml', 'or', 'ur'};
    final l = PlatformDispatcher.instance.locale.languageCode;
    return ok.contains(l) ? l : 'en';
  }

  static Map<String, dynamic>? get config {
    final d = _box.read(_config);
    return d == null ? null : Map<String, dynamic>.from(d);
  }

  static Future<void> setConfig(Map<String, dynamic> c) => _box.write(_config, c);

  /// Logout: sirf login data hatao, theme/config rehne do
  static Future<void> clearSession() async {
    await _box.remove(_token);
    await _box.remove(_user);
  }
}
