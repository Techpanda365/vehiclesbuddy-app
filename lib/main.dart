import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import 'app/app_controller.dart';
import 'app/routes.dart';
import 'app/theme/app_theme.dart';
import 'core/i18n.dart';
import 'core/push.dart';
import 'core/ride_tracker.dart';
import 'core/storage.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init();
  await I18n.init(); // chuni hui bhasha ki file

  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
  } catch (e) {
    debugPrint('Firebase init failed (non-fatal): $e');
  }

  Get.put(AppCtrl(), permanent: true);
  runApp(const VehicleApp());

  if (Store.isLoggedIn) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PushService.I.init();
      AppCtrl.to.refreshUser();
      AppCtrl.to.refreshUnread();
      AppCtrl.to.refreshSubscription();
      RideTracker.I.init(); // adhoori / pending rides upload, auto-detect
    });
  }
}

class VehicleApp extends StatelessWidget {
  const VehicleApp({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppCtrl.to;
    return Obx(() {
      final accent = c.accent;
      return GetMaterialApp(
        title: c.config.value.brandName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light, accent),
        darkTheme: AppTheme.build(Brightness.dark, accent),
        themeMode: c.themeMode.value,
        initialRoute: Routes.splash, // splash khud Home/Login par bhejta hai
        getPages: Routes.pages,
        defaultTransition: Transition.cupertino,
        // Bhasha: 'Save'.tr -> chuni bhasha; line na mile to English
        translations: AppTranslations(),
        locale: Locale(c.appLang.value),
        fallbackLocale: const Locale('en'),
        supportedLocales: I18n.locales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          // Status bar icons theme ke hisaab se + bahut bada system font layout na tode
          final dark = Theme.of(context).brightness == Brightness.dark;
          final mq = MediaQuery.of(context);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
            child: MediaQuery(
              data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: .9, maxScaleFactor: 1.25)),
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
      );
    });
  }
}
