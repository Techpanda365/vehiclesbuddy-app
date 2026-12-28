import 'package:get/get.dart';

import '../screens/auth/complete_profile_screen.dart';
import '../screens/call/active_call_screen.dart';
import '../screens/call/incoming_call_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/otp_screen.dart';
import '../screens/documents/document_detail_screen.dart';
import '../screens/documents/document_form_screen.dart';
import '../screens/expenses/expense_form_screen.dart';
import '../screens/expenses/expense_stats_screen.dart';
import '../screens/family/family_screen.dart';
import '../screens/profile/alerts_settings_screen.dart';
import '../screens/profile/language_screen.dart';
import '../screens/profile/sessions_screen.dart';
import '../screens/stickers/buy_stickers_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/profile/profile_edit_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/profile/settings_screen.dart';
import '../screens/scan/scan_screen.dart';
import '../screens/rides/ride_detail_screen.dart';
import '../screens/rides/ride_insights_screen.dart';
import '../screens/rides/ride_map_screen.dart';
import '../screens/rides/rides_screen.dart';
import '../screens/shell/shell_screen.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/subscription/subscription_screen.dart';
import '../screens/vehicles/vehicle_detail_screen.dart';
import '../screens/vehicles/vehicle_form_screen.dart';
import '../screens/vehicles/vehicle_qr_screen.dart';

class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const otp = '/otp';
  static const completeProfile = '/complete-profile';

  // Bottom-nav tabs (sab shell ke andar)
  static const home = '/home';
  static const vehicles = '/vehicles';
  static const expenses = '/expenses';
  static const documents = '/documents';

  static const vehicleDetail = '/vehicle';
  static const vehicleForm = '/vehicle/form';
  static const vehicleQr = '/vehicle/qr';
  static const scan = '/scan';
  static const expenseForm = '/expenses/add';
  static const expenseStats = '/expenses/stats';
  static const documentForm = '/documents/add';
  static const documentDetail = '/document';
  static const notifications = '/notifications';
  static const profile = '/profile';
  static const profileEdit = '/profile/edit';
  static const settings = '/settings';
  static const subscription = '/subscription';
  static const rides = '/rides';
  static const rideMap = '/ride/map';
  static const rideDetail = '/ride/detail';
  static const rideInsights = '/ride/insights';
  static const incomingCall = '/call/incoming';
  static const activeCall = '/call/active';
  static const family = '/family';
  static const buyStickers = '/stickers/buy';
  static const sessions = '/sessions';
  static const language = '/settings/language';
  static const alertsSettings = '/settings/alerts';

  static const _tabs = {home: 0, vehicles: 1, expenses: 3, documents: 4};

  static final pages = <GetPage>[
    GetPage(name: splash, page: () => const SplashScreen(), transition: Transition.noTransition),
    GetPage(name: login, page: () => const LoginScreen(), transition: Transition.fadeIn),
    GetPage(name: otp, page: () => const OtpScreen()),
    GetPage(name: completeProfile, page: () => const CompleteProfileScreen()),
    GetPage(name: home, page: () => const ShellScreen()),
    GetPage(name: vehicleDetail, page: () => const VehicleDetailScreen()),
    GetPage(name: vehicleForm, page: () => const VehicleFormScreen()),
    GetPage(name: vehicleQr, page: () => const VehicleQrScreen()),
    GetPage(name: scan, page: () => const ScanScreen()),
    GetPage(name: expenseForm, page: () => const ExpenseFormScreen()),
    GetPage(name: expenseStats, page: () => const ExpenseStatsScreen()),
    GetPage(name: documentForm, page: () => const DocumentFormScreen()),
    GetPage(name: documentDetail, page: () => const DocumentDetailScreen()),
    GetPage(name: notifications, page: () => const NotificationsScreen()),
    GetPage(name: profile, page: () => const ProfileScreen()),
    GetPage(name: profileEdit, page: () => const ProfileEditScreen()),
    GetPage(name: settings, page: () => const SettingsScreen()),
    GetPage(name: subscription, page: () => const SubscriptionScreen()),
    GetPage(name: family, page: () => const FamilyScreen()),
    GetPage(name: buyStickers, page: () => const BuyStickersScreen()),
    GetPage(name: sessions, page: () => const SessionsScreen()),
    GetPage(name: language, page: () => const LanguageScreen()),
    GetPage(name: alertsSettings, page: () => const AlertsSettingsScreen()),
    GetPage(name: rides, page: () => const RidesScreen()),
    GetPage(name: rideMap, page: () => const RideMapScreen()),
    GetPage(name: rideDetail, page: () => const RideDetailScreen()),
    GetPage(name: rideInsights, page: () => const RideInsightsScreen()),
    GetPage(name: incomingCall, page: () => const IncomingCallScreen(), transition: Transition.fadeIn, fullscreenDialog: true),
    GetPage(name: activeCall, page: () => const ActiveCallScreen(), transition: Transition.fadeIn),
  ];

  /// Banner / admin notification ka "screen" kholna. true = khul gayi.
  static bool open(String screen) {
    final path = screen.split('?').first;
    if (_tabs.containsKey(path)) {
      final tab = _tabs[path]!;
      if (Get.isRegistered<ShellCtrl>()) {
        Get.until((r) => r.settings.name == home || r.isFirst);
        ShellCtrl.to.tab.value = tab;
      } else {
        Get.offAllNamed(home, arguments: tab);
      }
      return true;
    }
    const blocked = {login, otp, incomingCall, activeCall};
    if (pages.any((p) => p.name == path) && !blocked.contains(path)) {
      Get.toNamed(path);
      return true;
    }
    return false;
  }
}
