/// ---------------------------------------------------------------------------
/// Server ka address. Sirf yahi ek jagah badalni hai.
///
/// Default: live server https://vehiclesbuddy.com/api
///
/// PC wale local server se test karna ho to (code badle bina):
///   flutter run --dart-define=API_BASE=http://192.168.29.157:8000/api
/// ---------------------------------------------------------------------------
class AppConfig {
  static const String apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://vehiclesbuddy.com/api');

  /// "https://x.com/api" -> "https://x.com"
  static String get host => apiBase.replaceAll(RegExp(r'/api/?$'), '');

  static const String appFallbackName = 'VehiclesBuddy';

  /// API debug log: har request/response console mein (URL, headers, token, body, status, time).
  /// true = chalu, false = band. Release build (Play Store) mein ye kabhi nahi chalta, taaki token log mein na jaaye.
  static const bool apiDebugLog = true;

  /// Bahut lambi body (jaise badi list) kitne akshar tak dikhe
  static const int apiDebugMaxChars = 4000;
  static const Duration timeout = Duration(seconds: 30);
}
