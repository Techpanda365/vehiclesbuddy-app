import 'package:get/get.dart';
import '../views/auth/login_view.dart';
import '../views/auth/otp_view.dart';
import '../views/dashboard/dashboard_view.dart';
import '../views/vehicles/add_vehicle_view.dart';
import '../views/vehicles/vehicle_details_view.dart';
import '../views/notifications/notifications_view.dart';
import '../views/profile/profile_view.dart';

class AppRoutes {
  static final pages = [
    GetPage(name: '/login', page: () => const LoginView()),
    GetPage(name: '/otp', page: () => const OtpView()),
    GetPage(name: '/dashboard', page: () => const DashboardView()),
    GetPage(name: '/add-vehicle', page: () => const AddVehicleView()),
    GetPage(name: '/vehicle-details', page: () => const VehicleDetailsView()),

    GetPage(name: '/notifications', page: () => const NotificationsView()),
    GetPage(name: '/profile', page: () => const ProfileView()),
  ];
}