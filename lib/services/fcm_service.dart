import 'dart:developer' as developer;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../firebase_options.dart';
import '../config/api_config.dart';
import '../utils/storage_service.dart';
import 'dio_client.dart';

/// Background FCM handler — must be top-level function
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('BG notification: ${message.notification?.title}');
}

class FcmService {
  static final FcmService _instance = FcmService._();
  factory FcmService() => _instance;
  FcmService._();

  final _client = DioClient.instance;

  final FlutterLocalNotificationsPlugin _localNotif =
  FlutterLocalNotificationsPlugin();

  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'High Importance Notifications';
  static const String _channelDesc = 'Important alerts from Smart Vehicle QR';

  String? _currentToken;

  /// Call this once after user logs in.
  Future<void> init() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // Request permission
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('User denied notification permission');
      }

      // Android 13+ runtime permission
      if (GetPlatform.isAndroid) {
        await Permission.notification.request();
      }

      // Setup local channel
      await _setupLocalNotifications();

      // Get token
      await _getAndRegisterToken();

      // Listen for token refresh
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        _currentToken = newToken;
        await _registerTokenWithBackend(newToken);
      });

      // Foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        debugPrint('FG notification: ${msg.notification?.title}');
        _showLocalNotification(msg);
      });

      // Notification tapped (app in background)
      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        debugPrint('Notification tapped: ${msg.data}');
        // Optional: navigate to /notifications
        Get.toNamed('/notifications');
      });

      // App killed → tapped notification
      final initialMsg =
      await FirebaseMessaging.instance.getInitialMessage();
      if (initialMsg != null) {
        debugPrint('Launched via notification: ${initialMsg.data}');
        // Optional: navigate after frame
      }

      // Background handler
      FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
    } catch (e, st) {
      debugPrint('FcmService.init error: $e\n$st');
    }
  }

  Future<void> _setupLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();

    await _localNotif.initialize(
      settings: const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (response) {
        Get.toNamed('/notifications');
      },
    );

    // Android channel
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
    );

    await _localNotif
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  Future<void> _getAndRegisterToken() async {
    try {
      _currentToken = await FirebaseMessaging.instance.getToken();
      if (_currentToken != null && _currentToken!.isNotEmpty) {
        await _registerTokenWithBackend(_currentToken!);
      }
    } catch (e) {
      debugPrint('Get FCM token error: $e');
    }
  }

  Future<void> _registerTokenWithBackend(String token) async {
    // Only if logged in
    if (!StorageService.isLoggedIn) return;

    try {
      await _client.post(
        ApiConfig.deviceTokens,
        data: {
          'fcm_token': token,
          'platform': GetPlatform.isIOS ? 'ios' : 'android',
        },
      );
      debugPrint('FCM token registered with backend');
    } catch (e) {
      debugPrint('Register FCM token failed: $e');
    }
  }

  /// Call before logout.
  Future<void> unregisterToken() async {
    if (_currentToken == null) return;
    try {
      await _client.delete(
        ApiConfig.deviceTokens,
        data: {'fcm_token': _currentToken},
      );
      debugPrint('FCM token unregistered');
    } catch (e) {
      debugPrint('Unregister FCM token failed: $e');
    }
  }

  void _showLocalNotification(RemoteMessage msg) {
    final notification = msg.notification;
    if (notification == null) return;

    _localNotif.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}