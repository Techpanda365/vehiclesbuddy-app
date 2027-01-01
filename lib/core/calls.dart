import 'dart:typed_data';
import 'dart:ui' show DartPluginRegistrant;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart' hide Response;

import '../app/config.dart';
import '../app/routes.dart';
import '../data/models.dart';
import 'api.dart';
import 'storage.dart';
import 'ios_audio.dart';

/// INTERNET CALL (owner ki taraf)
///
///   Server -> FCM data push {type: incoming_call, call_id, reg_number, expires_at}
///     app khula hai     -> PushService.onMessage -> CallCenter.incoming() -> ringing screen
///     app background/band -> firebaseBackgroundHandler -> CallNotifications.showIncoming()
///                            (full-screen ringing notification, Accept / Decline)
///   Accept -> /api/calls/{id}/accept -> Agora token -> ActiveCallScreen
///   Server -> {type: call_ended} (caller ne kaata / time khatam / doosre phone par utha) -> ringing band
class CallNotifications {
  static const channelId = 'incoming_calls_v1';
  static const _channelName = 'Incoming calls';
  static const _channelDesc = 'Rings when someone who scanned your vehicle QR calls you';

  static final plugin = FlutterLocalNotificationsPlugin();

  static int idFor(String callId) => callId.hashCode & 0x7fffffff;

  static Future<void> createChannel() async {
    await plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.max,
          playSound: true,
          sound: UriAndroidNotificationSound('content://settings/system/ringtone'),
          audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
          enableVibration: true,
        ));
  }

  /// Background isolate se bhi chalta hai (isliye Get / AppCtrl use nahi karta)
  static Future<void> showIncoming(IncomingCall c) async {
    final left = c.expiresAt.difference(DateTime.now());
    if (left.inSeconds <= 1) return;
    await plugin.show(
      id: idFor(c.callId),
      title: 'Incoming call · ${c.regNumber}',
      body: 'Someone near your vehicle wants to talk',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.call,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
          visibility: NotificationVisibility.public,
          timeoutAfter: left.inMilliseconds,
          audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
          additionalFlags: Int32List.fromList(<int>[4]), // FLAG_INSISTENT: utha na lo tab tak bajta rahe
          icon: '@drawable/ic_stat_notify',
          actions: const <AndroidNotificationAction>[
            AndroidNotificationAction('decline', 'Decline', cancelNotification: true),
            AndroidNotificationAction('accept', 'Answer', showsUserInterface: true, cancelNotification: true),
          ],
        ),
        iOS: const DarwinNotificationDetails(presentSound: true, interruptionLevel: InterruptionLevel.timeSensitive),
      ),
      payload: Uri(queryParameters: c.toData()).query,
    );
  }

  static Future<void> cancel(String callId) => plugin.cancel(id: idFor(callId));

  static Map<String, dynamic> decode(String? payload) =>
      (payload == null || payload.isEmpty) ? {} : Uri.splitQueryString(payload);
}

/// Notification ka "Decline" button app khole bina (background isolate)
@pragma('vm:entry-point')
Future<void> callNotificationBackgroundTap(NotificationResponse r) async {
  if (r.actionId != 'decline') return;
  final d = CallNotifications.decode(r.payload);
  if (d['type'] != 'incoming_call') return;
  try {
    DartPluginRegistrant.ensureInitialized();
    await Store.init();
    final token = Store.token;
    if (token == null || token.isEmpty) return;
    await Dio(BaseOptions(
      baseUrl: AppConfig.apiBase,
      connectTimeout: const Duration(seconds: 10),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    )).post('/calls/${d['call_id']}/decline');
  } catch (_) {/* server timeout par khud missed kar dega */}
}

/// Main isolate: ringing screen / active call ka hisaab
class CallCenter {
  CallCenter._();
  static final CallCenter I = CallCenter._();

  String? ringingId; // abhi kaunsi call ki ringing screen khuli hai
  String? activeId; // kaunsi call par baat chal rahi hai
  final _seen = <String>{};

  /// Push / notification tap / app launch — teeno yahin aate hain
  Future<void> incoming(IncomingCall c, {bool answer = false}) async {
    if (c.callId.isEmpty || activeId == c.callId) return;
    if (c.expired) {
      CallNotifications.cancel(c.callId);
      if (_seen.add(c.callId)) toast('You missed a call about ${c.regNumber}. Check notifications.');
      return;
    }
    if (activeId != null) return; // pehle se ek call par ho
    _seen.add(c.callId);

    if (ringingId == c.callId) {
      if (answer) _answerFromNotification?.call();
      return;
    }
    ringingId = c.callId;
    // App khula hai tab bhi ringtone ke liye notification (Android heads-up)
    if (!answer) await CallNotifications.showIncoming(c);
    Get.toNamed(Routes.incomingCall, arguments: {'call': c, 'answer': answer});
  }

  /// Ringing screen apne "answer" function ko yahan register karti hai
  VoidCallback? _answerFromNotification;
  void bindAnswer(VoidCallback? f) => _answerFromNotification = f;

  /// Server ne bola call khatam (caller ne kaata, timeout, ya doosre phone par uthayi)
  final ended = <String, String>{}.obs;
  void callEnded(String callId, String reason) {
    CallNotifications.cancel(callId);
    CallRinger.stop();
    if (activeId == callId && reason == 'answered') return; // isi phone par uthayi thi
    ended[callId] = reason;
  }

  void clearRinging(String callId) {
    if (ringingId == callId) ringingId = null;
    CallNotifications.cancel(callId);
  }
}
