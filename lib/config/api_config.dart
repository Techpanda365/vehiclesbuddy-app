class ApiConfig {
  static const String baseUrl = 'https://vehiclesbuddy.com/api';

  // Auth
  static const String requestOtp = '/auth/request-otp';
  static const String verifyOtp = '/auth/verify-otp';
  static const String logout = '/auth/logout';

  // Profile
  static const String profile = '/profile';

  // Vehicles
  static const String vehicles = '/vehicles';
  static String vehicleById(int id) => '/vehicles/$id';

  // QR
  static String vehicleQr(int id) => '/vehicles/$id/qr';
  static String vehicleQrPng(int id) => '/vehicles/$id/qr/png';
  static String vehicleQrPdf(int id) => '/vehicles/$id/qr/pdf';
  static String vehicleQrRegenerate(int id) => '/vehicles/$id/qr/regenerate';
  static String vehicleQrDeactivate(int id) => '/vehicles/$id/qr/deactivate';

  // Notifications
  static const String notifications = '/notifications';
  static const String unreadCount = '/notifications/unread-count';
  static String notificationRead(int id) => '/notifications/$id/read';
  static String notificationById(int id) => '/notifications/$id';

  // Device tokens
  static const String deviceTokens = '/device-tokens';
}