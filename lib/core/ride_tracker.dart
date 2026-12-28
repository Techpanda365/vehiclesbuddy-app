import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../app/app_controller.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'api.dart';
import 'calls.dart';

/// RIDE RECORD karna (GPS)
///
///  Manual: "Start ride" -> high accuracy GPS (foreground service, notification dikhta hai) -> "End ride"
///  Auto (Settings > Auto-detect rides): halki GPS chalti rehti hai. 16 km/h se tez 2 baar -> ride apne aap shuru,
///        4 minute ruke -> apne aap khatam aur save.
///
///  Points phone mein save hote rehte hain (app band ho jaaye to bhi ride nahi khoti).
///  Ride khatam -> server ko ek saath. Internet nahi -> "pending", agli baar app khulte hi upload.
class RideTracker {
  RideTracker._();
  static final RideTracker I = RideTracker._();

  static const _kDraft = 'ride_draft';
  static const _kPending = 'ride_pending';
  static const _kAuto = 'ride_auto';
  static const _kVehicle = 'ride_vehicle';

  final _box = GetStorage();

  final recording = false.obs;
  final autoOn = false.obs;
  final distanceM = 0.0.obs;
  final elapsed = Duration.zero.obs;
  final speedKmh = 0.0.obs;
  final path = <LatLng>[].obs;
  final pending = 0.obs;
  final lastPosition = Rxn<Position>();

  StreamSubscription<Position>? _sub;
  Timer? _ticker;
  bool _highAccuracy = false;

  // ride ka data
  String? _clientId;
  DateTime? _startedAt;
  int? _vehicleId;
  String? _destLabel;
  String _source = 'manual';
  final List<List<num>> _points = [];
  DateTime _lastMoveAt = DateTime.now();
  LatLng? _anchor; // ruke hue hone ka check
  int _fastCount = 0;

  int? get defaultVehicleId => _box.read<int>(_kVehicle);
  set defaultVehicleId(int? v) => v == null ? _box.remove(_kVehicle) : _box.write(_kVehicle, v);
  String? get destLabel => _destLabel;
  int? get vehicleId => _vehicleId;

  /// Login ke baad ek baar
  Future<void> init() async {
    autoOn.value = _box.read<bool>(_kAuto) ?? false;
    pending.value = _pendingList().length;
    _restoreDraft();
    unawaited(flushPending());
    if (autoOn.value && !recording.value && await _hasPermission()) _listen(high: false);
  }

  // ------------------------------------------------------------------ permissions

  Future<bool> _hasPermission() async {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.whileInUse || p == LocationPermission.always;
  }

  /// true = GPS chalu + permission mili
  Future<bool> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      toast('Turn on Location (GPS) to record rides.', error: true);
      await Geolocator.openLocationSettings();
      return false;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.deniedForever) {
      toast('Location is blocked for this app. Allow it in Settings.', error: true);
      await Geolocator.openAppSettings();
      return false;
    }
    return p == LocationPermission.whileInUse || p == LocationPermission.always;
  }

  Future<Position?> currentPosition() async {
    if (!await ensurePermission()) return null;
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
      );
      lastPosition.value = p;
      return p;
    } catch (_) {
      return Geolocator.getLastKnownPosition();
    }
  }

  // ------------------------------------------------------------------ auto mode

  Future<void> setAuto(bool on) async {
    if (on && !await ensurePermission()) return;
    autoOn.value = on;
    _box.write(_kAuto, on);
    if (recording.value) return;
    if (on) {
      _listen(high: false);
    } else {
      await _stopListening();
    }
  }

  // ------------------------------------------------------------------ manual

  Future<bool> start({int? vehicleId, String? destLabel, String source = 'manual'}) async {
    if (recording.value) return true;
    if (!await ensurePermission()) return false;

    _clientId = _uuid();
    _startedAt = DateTime.now();
    _vehicleId = vehicleId ?? defaultVehicleId;
    _destLabel = destLabel;
    _source = source;
    _points.clear();
    path.clear();
    distanceM.value = 0;
    elapsed.value = Duration.zero;
    _lastMoveAt = DateTime.now();
    _anchor = null;
    recording.value = true;
    if (vehicleId != null) defaultVehicleId = vehicleId;

    _saveDraft();
    _startTicker();
    _listen(high: true);
    return true;
  }

  /// Ride khatam. save=false -> phenk do
  Future<Trip?> stop({bool save = true}) async {
    if (!recording.value) return null;
    recording.value = false;
    _ticker?.cancel();
    final points = List<List<num>>.from(_points);
    final payload = _payload(points);
    _box.remove(_kDraft);

    // Auto mode ho to halki GPS wapas, warna GPS band
    if (autoOn.value) {
      _listen(high: false);
    } else {
      await _stopListening();
    }

    if (!save) return null;
    if (points.length < 2) {
      toast('Ride was too short to save.');
      return null;
    }
    await _addLabels(payload, points);
    return _upload(payload, announce: true);
  }

  Map<String, dynamic> _payload(List<List<num>> points) => {
        'client_id': _clientId,
        'source': _source,
        if (_vehicleId != null) 'vehicle_id': _vehicleId,
        if (_destLabel != null) 'dest_label': _destLabel,
        'points': points,
      };

  Future<void> _addLabels(Map<String, dynamic> payload, List<List<num>> points) async {
    Future<String?> label(List<num> p) async {
      try {
        final pm = await placemarkFromCoordinates(p[0].toDouble(), p[1].toDouble()).timeout(const Duration(seconds: 6));
        if (pm.isEmpty) return null;
        final m = pm.first;
        final name = [m.subLocality, m.locality, m.name].firstWhere((e) => e != null && e.trim().isNotEmpty, orElse: () => null);
        return name?.trim();
      } catch (_) {
        return null;
      }
    }

    payload['start_label'] = await label(points.first);
    payload['end_label'] = await label(points.last);
    payload.removeWhere((k, v) => v == null);
  }

  Future<Trip?> _upload(Map<String, dynamic> payload, {bool announce = false}) async {
    try {
      final (trip, msg) = await TripRepo.save(payload);
      AppCtrl.to.bumpData();
      if (announce) {
        toast('$msg · ${trip.distanceKm.toStringAsFixed(1)} km');
        if (_source == 'auto') _notify('Ride saved', '${trip.title} · ${trip.distanceKm.toStringAsFixed(1)} km');
      }
      return trip;
    } on ApiException catch (e) {
      if (e.isNetwork || (e.status ?? 0) >= 500) {
        _addPending(payload);
        if (announce) toast('No internet. Ride saved on the phone and will upload later.');
      } else if (announce) {
        toast(e.message, error: true);
      }
      return null;
    }
  }

  // ------------------------------------------------------------------ GPS stream

  void _listen({required bool high}) {
    if (_sub != null && _highAccuracy == high) return;
    _sub?.cancel();
    _highAccuracy = high;

    final LocationSettings settings;
    if (Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: high ? LocationAccuracy.bestForNavigation : LocationAccuracy.medium,
        distanceFilter: high ? 8 : 60,
        intervalDuration: Duration(seconds: high ? 3 : 20),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: high ? 'Recording your ride' : 'Auto ride detection is on',
          notificationText: high ? 'Open the app to end the ride.' : 'A ride starts on its own when you drive.',
          enableWakeLock: high,
          setOngoing: true,
          notificationIcon: const AndroidResource(name: 'ic_stat_notify', defType: 'drawable'),
        ),
      );
    } else if (Platform.isIOS) {
      settings = AppleSettings(
        accuracy: high ? LocationAccuracy.bestForNavigation : LocationAccuracy.reduced,
        distanceFilter: high ? 8 : 60,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: !high,
        showBackgroundLocationIndicator: high,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      settings = const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 8);
    }

    _sub = Geolocator.getPositionStream(locationSettings: settings).listen(_onPosition, onError: (e) {
      debugPrint('GPS stream error: $e');
    });
  }

  Future<void> _stopListening() async {
    await _sub?.cancel();
    _sub = null;
  }

  void _onPosition(Position p) {
    lastPosition.value = p;
    final kmh = max(0.0, p.speed) * 3.6;
    speedKmh.value = kmh;

    if (!recording.value) {
      // Auto: do baar lagatar 16 km/h se tez -> ride shuru
      if (autoOn.value) {
        _fastCount = kmh > 16 ? _fastCount + 1 : 0;
        if (_fastCount >= 2) {
          _fastCount = 0;
          start(source: 'auto').then((ok) {
            if (ok) _notify('Ride started', 'We are recording this drive. It stops on its own when you park.');
          });
        }
      }
      return;
    }

    if (p.accuracy > 60) return; // kharab GPS
    final here = LatLng(p.latitude, p.longitude);
    final last = path.isNotEmpty ? path.last : null;
    final moved = last == null ? 999.0 : Geolocator.distanceBetween(last.latitude, last.longitude, here.latitude, here.longitude);
    final since = _points.isEmpty ? 999 : (p.timestamp.millisecondsSinceEpoch - _points.last[2].toInt()) / 1000;

    if (moved >= 8 || since >= 20) {
      if (last != null && moved < 2000) distanceM.value += moved;
      _points.add([
        double.parse(p.latitude.toStringAsFixed(6)),
        double.parse(p.longitude.toStringAsFixed(6)),
        p.timestamp.millisecondsSinceEpoch,
        double.parse(max(0.0, p.speed).toStringAsFixed(1)),
        p.accuracy.round(),
      ]);
      path.add(here);
      if (_points.length % 10 == 0) _saveDraft();
    }

    // Ruka hua hai? 30 m se zyada hila ya 5 km/h se tez = chal raha hai
    if (_anchor == null || kmh > 5 || Geolocator.distanceBetween(_anchor!.latitude, _anchor!.longitude, here.latitude, here.longitude) > 30) {
      _anchor = here;
      _lastMoveAt = DateTime.now();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!recording.value || _startedAt == null) return;
      elapsed.value = DateTime.now().difference(_startedAt!);
      final still = DateTime.now().difference(_lastMoveAt);
      // Auto ride: 4 min ruke = khatam. Manual: 20 min ruke = bhool gaye honge, khatam
      if ((_source == 'auto' && still.inMinutes >= 4) || still.inMinutes >= 20) {
        if (_source != 'auto') _notify('Ride ended', 'You were stopped for 20 minutes, so we saved the ride.');
        stop();
      }
    });
  }

  // ------------------------------------------------------------------ storage

  void _saveDraft() {
    if (!recording.value) return;
    _box.write(_kDraft, {
      'client_id': _clientId,
      'started_at': _startedAt?.millisecondsSinceEpoch,
      'vehicle_id': _vehicleId,
      'dest_label': _destLabel,
      'source': _source,
      'points': _points,
    });
  }

  /// App beech mein band ho gayi thi: adhoori ride ko save kar do
  void _restoreDraft() {
    final d = _box.read<Map>(_kDraft);
    if (d == null) return;
    _box.remove(_kDraft);
    final pts = (d['points'] as List? ?? []).map((e) => (e as List).cast<num>()).toList();
    if (pts.length < 2) return;
    _clientId = '${d['client_id']}';
    _vehicleId = d['vehicle_id'] as int?;
    _destLabel = d['dest_label'] as String?;
    _source = '${d['source'] ?? 'manual'}';
    final payload = _payload(pts);
    _addLabels(payload, pts).then((_) => _upload(payload, announce: true));
  }

  List<Map<String, dynamic>> _pendingList() =>
      (_box.read<List>(_kPending) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  void _addPending(Map<String, dynamic> payload) {
    final list = _pendingList()..add(payload);
    _box.write(_kPending, list);
    pending.value = list.length;
  }

  Future<void> flushPending() async {
    final list = _pendingList();
    if (list.isEmpty) return;
    final left = <Map<String, dynamic>>[];
    for (final p in list) {
      try {
        await TripRepo.save(p);
      } on ApiException catch (e) {
        if (e.isNetwork || (e.status ?? 0) >= 500) left.add(p); // 422 (bahut chhoti) -> chhod do
      }
    }
    _box.write(_kPending, left);
    pending.value = left.length;
    if (left.length < list.length) AppCtrl.to.bumpData();
  }

  /// Logout par sab saaf
  Future<void> reset() async {
    recording.value = false;
    _ticker?.cancel();
    await _stopListening();
    _box.remove(_kDraft);
    _box.remove(_kPending);
    _box.remove(_kAuto);
    _box.remove(_kVehicle);
    autoOn.value = false;
    pending.value = 0;
  }

  // ------------------------------------------------------------------ helpers

  Future<void> _notify(String title, String body) async {
    try {
      await CallNotifications.plugin.show(
        id: 7001,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('rides', 'Rides', channelDescription: 'Ride started and saved'),
          iOS: DarwinNotificationDetails(),
        ),
        payload: 'screen=/rides',
      );
    } catch (_) {}
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    final s = List.generate(16, h).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
  }
}
