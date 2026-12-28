import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/api.dart';
import '../core/billing.dart';
import '../core/ride_tracker.dart';
import '../core/push.dart';
import '../core/i18n.dart';
import '../core/storage.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'routes.dart';
import 'theme/app_theme.dart';

/// Poore app ki shared state: login user, server config, theme, unread badge.
/// main.dart mein permanent register hota hai -> `AppCtrl.to`
class AppCtrl extends GetxController {
  static AppCtrl get to => Get.find<AppCtrl>();

  final user = Rxn<AppUser>();

  /// Splash khatam hua? Notification se app khule to us screen ko splash ke baad kholo.
  final splashDone = false.obs;
  Future<void> afterSplash() async {
    if (!splashDone.value) await splashDone.stream.firstWhere((v) => v);
    await Future.delayed(const Duration(milliseconds: 250));
  }
  final config = AppConfigData.fallback().obs;
  final themeMode = ThemeMode.system.obs;
  final accentKey = 'plate'.obs;
  final unread = 0.obs;
  final hideAmounts = false.obs;
  final appLang = Store.appLang.obs;
  final voiceLang = Store.voiceLang.obs;
  final alertSound = Store.alertSound.obs; // voice | beep | off

  /// Plan / trial / features. Paywall OFF ho to sab allowed (default).
  final subscription = const SubscriptionInfo().obs;

  /// Jab bhi koi expense/document/vehicle badle -> home aur lists refresh ho jaayein
  final dataVersion = 0.obs;
  void bumpData() => dataVersion.value++;

  AccentOption get accent => accentByKey(accentKey.value);

  @override
  void onInit() {
    super.onInit();
    themeMode.value = _modeFrom(Store.themeMode);
    accentKey.value = 'plate'; // sirf yellow theme
    hideAmounts.value = Store.hideAmounts;
    if (Store.config != null) config.value = AppConfigData.fromJson(Store.config!);
    if (Store.user != null) user.value = AppUser.fromJson(Store.user!);

    Api.onUnauthorized = () => logout(silent: true, message: 'Your session has ended. Please log in again.');
    loadConfig();
  }

  Future<void> loadConfig() async {
    try {
      final c = await MetaRepo.config();
      await Store.setConfig(c);
      config.value = AppConfigData.fromJson(c);
    } catch (_) {/* offline: cached / fallback config chalega */}
  }

  // ------------------------------------------------------------------ session

  Future<void> onLoggedIn(String token, AppUser u) async {
    await Store.setToken(token);
    setUser(u);
    _adoptServerTheme(u);
    _adoptServerLanguage(u);
    PushService.I.init(); // permission + token register (background)
    refreshSubscription();
    RideTracker.I.init();
  }

  Future<void> refreshSubscription() async {
    try {
      final s = await SubscriptionRepo.get();
      subscription.value = s;
      await Billing.I.init();
      Billing.I.loadProducts(s.plans, razorpay: s.razorpayInApp);
    } catch (_) {}
  }

  void setUser(AppUser u) {
    user.value = u;
    Store.setUser({
      'id': u.id,
      'name': u.name,
      'mobile': u.mobile,
      'avatar_url': u.avatarUrl,
      'preferences': u.preferences,
    });
  }

  Future<void> refreshUser() async {
    try {
      setUser(await ProfileRepo.get());
    } catch (_) {}
  }

  Future<void> refreshUnread() async {
    try {
      unread.value = await NotificationRepo.unreadCount();
    } catch (_) {}
  }

  Future<void> logout({bool silent = false, String? message}) async {
    if (!silent) {
      try {
        await PushService.I.unregister();
        await AuthRepo.logout();
      } catch (_) {}
    }
    await RideTracker.I.reset();
    await Store.clearSession();
    user.value = null;
    unread.value = 0;
    subscription.value = const SubscriptionInfo();
    Get.offAllNamed(Routes.login);
    if (message != null) toast(message, error: true);
  }

  // ------------------------------------------------------------------ theme

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode.value = m;
    await Store.setThemeMode(m.name);
    _syncTheme();
  }

  Future<void> setAccent(String key) async {
    // Theme colour fixed (yellow). Purane calls ke liye khaali rakha.
    _syncTheme();
  }

  Future<void> setHideAmounts(bool v) async {
    hideAmounts.value = v;
    await Store.setHideAmounts(v);
    bumpData();
  }

  /// Theme server par bhi save -> naye phone par login karte hi wahi theme
  void _syncTheme() {
    if (!Store.isLoggedIn) return;
    ProfileRepo.update({
      'preferences': {'theme': themeMode.value.name, 'accent': accentKey.value},
    }).then(setUser).catchError((_) {});
  }

  void _adoptServerTheme(AppUser u) {
    final t = u.preferences['theme'];
    final a = u.preferences['accent'];
    if (t is String) {
      themeMode.value = _modeFrom(t);
      Store.setThemeMode(t);
    }
    // accent ab hamesha 'plate' (yellow); purani saved value ignore
  }

  // ------------------------------------------------------------------ language + alert sound

  /// App ki bhasha. Server ko bhi batate hain taaki notification bhi isi bhasha mein aaye.
  Future<void> setAppLang(String code) async {
    final followVoice = voiceLang.value == appLang.value && Store.alertSound == 'voice';
    appLang.value = code;
    await I18n.setLang(code);
    // Pehle awaaz bhi app wali bhasha mein thi to saath badlo; alag chuni thi to waisi hi rehne do
    if (followVoice) await setVoiceLang(code, sync: false);
    _syncLanguage();
  }

  Future<void> setVoiceLang(String code, {bool sync = true}) async {
    voiceLang.value = code;
    await Store.setVoiceLang(code);
    if (sync) _syncLanguage();
  }

  Future<void> setAlertSound(String mode) async {
    alertSound.value = mode;
    await Store.setAlertSound(mode);
    _syncLanguage();
  }

  void _syncLanguage() {
    if (!Store.isLoggedIn) return;
    ProfileRepo.update({
      'preferences': {'lang': appLang.value, 'voice_lang': voiceLang.value, 'alert_sound': alertSound.value},
    }).then(setUser).catchError((_) {});
  }

  /// Naye phone par login: account mein saved bhasha / awaaz le lo
  void _adoptServerLanguage(AppUser u) {
    final l = u.preferences['lang'];
    final v = u.preferences['voice_lang'];
    final a = u.preferences['alert_sound'];
    if (l is String && l != appLang.value && I18n.langs.any((x) => x.code == l)) {
      appLang.value = l;
      I18n.setLang(l);
    }
    if (v is String && I18n.langs.any((x) => x.code == v)) {
      voiceLang.value = v;
      Store.setVoiceLang(v);
    }
    if (a is String && const {'voice', 'beep', 'off'}.contains(a)) {
      alertSound.value = a;
      Store.setAlertSound(a);
    }
  }

  ThemeMode _modeFrom(String s) => switch (s) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
}
