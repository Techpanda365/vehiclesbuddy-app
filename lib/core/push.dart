import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../app/app_controller.dart';
import '../app/routes.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../firebase_options.dart';
import 'calls.dart';
import 'scan_alert.dart';
import 'storage.dart';

/// Background message handler — top-level hona zaroori hai.
/// App band / background mein ho tab internet call ki full-screen ringing yahin se.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final type = message.data['type'];
  // QR scan: notification Android khud dikhata hai, phir gaadi bolti hai (settings ke hisaab se)
  if (message.data['reason'] != null || message.data['alert'] != null) {
    await Store.init(); // background isolate: voice settings padhne ke liye
    await ScanAlert.playFor(message.data);
    return;
  }
  if (type != 'incoming_call' && type != 'call_ended') return;
  try {
    await CallNotifications.plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveBackgroundNotificationResponse: callNotificationBackgroundTap,
    );
    await CallNotifications.createChannel();
    if (type == 'incoming_call') {
      await CallNotifications.showIncoming(IncomingCall.fromData(message.data));
    } else {
      await CallNotifications.cancel('${message.data['call_id']}');
    }
  } catch (e) {
    debugPrint('Background call push failed: $e');
  }
}

/// FCM push. Purane project ka chalta hua code, bas tap par sahi screen khulti hai.
class PushService {
  PushService._();
  static final PushService I = PushService._();

  final _local = CallNotifications.plugin; // ek hi plugin instance
  static const _channelId = 'high_importance_channel'; // backend bhi yahi bhejta hai
  static const _channelName = 'Vehicle alerts';
  static const _channelDesc = 'QR scan alerts, document reminders and updates';

  String? _token;
  bool _ready = false;

  Future<void> init() async {
    if (!Store.isLoggedIn) return;
    try {
      if (!_ready) {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
        }
        await _setupLocal();

        FirebaseMessaging.onMessage.listen((m) {
          if (_handleCallData(m.data)) return;
          _showLocal(m);
          ScanAlert.playFor(m.data); // app khuli ho tab bhi gaadi bolti hai
          AppCtrl.to.refreshUnread();
          AppCtrl.to.bumpData();
        });
        FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
        FirebaseMessaging.instance.onTokenRefresh.listen((t) {
          _token = t;
          _register(t);
        });
        _ready = true;

        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) {
          AppCtrl.to.afterSplash().then((_) => _open(initial.data));
        }

        // App band thi aur call ki notification (ya Answer button) se khuli?
        final launch = await _local.getNotificationAppLaunchDetails();
        final resp = launch?.notificationResponse;
        if (launch?.didNotificationLaunchApp == true && resp != null) {
          AppCtrl.to.afterSplash().then((_) => _onLocalTap(resp));
        }
      }

      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      if (Platform.isAndroid) await Permission.notification.request();

      _token = await FirebaseMessaging.instance.getToken();
      if (_token != null) await _register(_token!);
    } catch (e) {
      debugPrint('Push init failed (non-fatal): $e');
    }
  }

  /// Is phone ka FCM token (logout-others mein yahi rakhte hain)
  String? get token => _token;

  Future<void> unregister() async {
    if (_token == null) return;
    try {
      await ProfileRepo.unregisterDevice(_token!);
    } catch (_) {}
  }

  Future<void> _register(String t) async {
    try {
      await ProfileRepo.registerDevice(t);
    } catch (e) {
      debugPrint('Register FCM token failed: $e');
    }
  }

  Future<void> _setupLocal() async {
    const android = AndroidInitializationSettings('@drawable/ic_stat_notify');
    const ios = DarwinInitializationSettings();
    await _local.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: _onLocalTap,
      onDidReceiveBackgroundNotificationResponse: callNotificationBackgroundTap,
    );
    await CallNotifications.createChannel();
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
        ));
    await createScanChannel(_local);
    unawaited(ScanAlert.warmUp()); // bolne wala engine pehle se taiyaar
  }

  /// QR scan alerts ka channel: system sound band, kyunki app khud reason bolta hai
  static const scanChannelId = 'scan_alerts';
  static Future<void> createScanChannel(FlutterLocalNotificationsPlugin p) async {
    await p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(
          const AndroidNotificationChannel(
            scanChannelId,
            'QR scan alerts',
            description: 'Someone scanned your vehicle QR. The app speaks the reason for 3 seconds.',
            importance: Importance.high,
            playSound: false,
          ),
        );
  }

  /// Local notification tap (normal ya call wali)
  void _onLocalTap(NotificationResponse r) {
    final d = _decode(r.payload);
    if (d['type'] == 'incoming_call') {
      if (r.actionId == 'decline') {
        CallRepo.decline('${d['call_id']}').catchError((_) {});
        return;
      }
      CallCenter.I.incoming(IncomingCall.fromData(d), answer: r.actionId == 'accept');
      return;
    }
    _open(d);
  }

  /// incoming_call / call_ended data push. true = handle ho gaya
  bool _handleCallData(Map<String, dynamic> data) {
    switch (data['type']) {
      case 'incoming_call':
        CallCenter.I.incoming(IncomingCall.fromData(data));
        return true;
      case 'call_ended':
        CallCenter.I.callEnded('${data['call_id']}', '${data['reason'] ?? ''}');
        AppCtrl.to.refreshUnread();
        return true;
    }
    return false;
  }

  void _showLocal(RemoteMessage m) {
    final n = m.notification;
    if (n == null) return;
    _local.show(
      id: n.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        // QR scan alert bhi sound wale channel par: pehle ting, phir app reason bolta hai
        android: const AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_stat_notify',
        ),
        iOS: const DarwinNotificationDetails(presentSound: true),
      ),
      payload: m.data.entries.map((e) => '${e.key}=${Uri.encodeComponent('${e.value}')}').join('&'),
    );
  }

  Map<String, dynamic> _decode(String? payload) {
    if (payload == null || payload.isEmpty) return {};
    return Uri.splitQueryString(payload);
  }

  /// Notification tap -> sahi screen
  void _open(Map<String, dynamic> data) {
    if (!Store.isLoggedIn) return;
    if (_handleCallData(data)) return; // iPhone: call alert tap
    final id = int.tryParse('${data['user_notification_id'] ?? ''}');
    if (id != null) NotificationRepo.markRead(id).then((_) => AppCtrl.to.refreshUnread()).catchError((_) {});

    final docId = int.tryParse('${data['document_id'] ?? ''}');
    final screen = '${data['screen'] ?? ''}';
    if (data['type'] == 'doc_expiry' && docId != null) {
      Get.toNamed(Routes.documentDetail, arguments: docId);
    } else if (screen == 'subscription') {
      Get.toNamed(Routes.subscription);
    } else if (screen.startsWith('/') && Routes.open(screen)) {
      // Routes.open ne screen khol di
    } else {
      Get.toNamed(Routes.notifications);
    }
  }
}
