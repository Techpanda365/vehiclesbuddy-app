import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

import '../core/api.dart';
import 'models.dart';

/// Saari API calls ek jagah. Endpoints: backend ka API_DOCS.md
class AuthRepo {
  /// debugOtp: sirf jab server par test mode ON ho (Admin > Settings).
  /// channel: whatsapp | sms (kahan gaya). channels: server par kaun se raste chalu hain.
  static Future<({int expires, String? debugOtp, String channel, List<String> channels})> requestOtp(String mobile, {String? channel}) async {
    final r = await Api.I.post('/auth/request-otp', data: {'mobile': mobile, if (channel != null) 'channel': channel});
    final d = asMap(r.data);
    return (
      expires: asInt(d['expires_in'], 300),
      debugOtp: asStr(d['debug_otp']),
      channel: asStr(d['channel']) ?? 'sms',
      channels: (d['channels'] is List ? (d['channels'] as List).map((e) => '$e').toList() : <String>['sms']),
    );
  }

  /// returns (token, user, isNew, profileComplete)
  /// Firebase Phone Auth ka ID token -> hamara login
  static Future<({String token, AppUser user, bool isNew, bool profileComplete})> firebaseLogin(String idToken) async {
    final r = await Api.I.post('/auth/firebase', data: {'id_token': idToken, 'platform': Platform.isIOS ? 'ios' : 'android', 'device_name': await deviceName()});
    final d = asMap(r.data);
    return (
      token: '${d['token']}',
      user: AppUser.fromJson(asMap(d['user'])),
      isNew: asBool(d['is_new']),
      profileComplete: asBool(d['profile_complete'], true),
    );
  }

  static Future<({String token, AppUser user, bool isNew, bool profileComplete})> verifyOtp(
      String mobile, String otp, {String? fcmToken}) async {
    final r = await Api.I.post('/auth/verify-otp', data: {
      'mobile': mobile,
      'otp': otp,
      if (fcmToken != null) 'fcm_token': fcmToken,
      'platform': Platform.isIOS ? 'ios' : 'android',
      'device_name': await deviceName(),
    });
    final d = asMap(r.data);
    return (
      token: '${d['token']}',
      user: AppUser.fromJson(asMap(d['user'])),
      isNew: asBool(d['is_new']),
      profileComplete: asBool(d['profile_complete'], true),
    );
  }

  static Future<void> logout({String? fcmToken}) async {
    await Api.I.post('/auth/logout', data: {if (fcmToken != null) 'fcm_token': fcmToken});
  }
}

class MetaRepo {
  static Future<Map<String, dynamic>> config() async => asMap((await Api.I.get('/config')).data);
  static Future<HomeData> home() async => HomeData.fromJson(asMap((await Api.I.get('/home')).data));
  static Future<void> bannerClick(int id) async {
    try {
      await Api.I.post('/banners/$id/click');
    } catch (_) {}
  }
}

class ProfileRepo {
  static Future<AppUser> get() async => AppUser.fromJson(asMap((await Api.I.get('/profile')).data));

  static Future<AppUser> update(Map<String, dynamic> data) async =>
      AppUser.fromJson(asMap((await Api.I.put('/profile', data: data)).data));

  static Future<AppUser> uploadAvatar(String path) async =>
      AppUser.fromJson(asMap((await Api.I.multipart('/profile/avatar', files: {'avatar': path})).data));

  static Future<AppUser> removeAvatar() async => AppUser.fromJson(asMap((await Api.I.delete('/profile/avatar')).data));

  static Future<void> deleteAccount() => Api.I.delete('/profile', data: {'confirm': 'DELETE'});

  static Future<void> registerDevice(String token) =>
      Api.I.post('/device-tokens', data: {'fcm_token': token, 'platform': Platform.isIOS ? 'ios' : 'android'});

  static Future<void> unregisterDevice(String token) => Api.I.delete('/device-tokens', data: {'fcm_token': token});
}

class VehicleRepo {
  static Future<List<Vehicle>> list() async =>
      asList((await Api.I.get('/vehicles')).data).map(Vehicle.fromJson).toList();

  static Future<VehicleDetail> detail(int id) async => VehicleDetail.fromJson(asMap((await Api.I.get('/vehicles/$id')).data));

  /// Create ya update. `photoPath` diya to multipart jaayega.
  static Future<Vehicle> save({int? id, required Map<String, dynamic> fields, String? photoPath, bool removePhoto = false}) async {
    final r = await Api.I.multipart(
      id == null ? '/vehicles' : '/vehicles/$id',
      fields: {...fields, if (removePhoto) 'remove_photo': true},
      files: {if (photoPath != null) 'photo': photoPath},
    );
    return Vehicle.fromJson(asMap(r.data));
  }

  static Future<void> remove(int id) => Api.I.delete('/vehicles/$id');

  static Future<QrInfo> qr(int id) async => QrInfo.fromJson(asMap((await Api.I.get('/vehicles/$id/qr')).data));
  static Future<List<int>> qrPng(int id) => Api.I.bytes('/vehicles/$id/qr/png');
  static Future<List<int>> qrPdf(int id) => Api.I.bytes('/vehicles/$id/qr/pdf');
  static Future<void> deactivateQr(int id) => Api.I.post('/vehicles/$id/qr/deactivate');

  // Stock sticker
  static Future<QrCheck> checkSticker(String code) async =>
      QrCheck.fromJson(asMap((await Api.I.post('/qr/check', data: {'code': code})).data));

  static Future<String> linkSticker(String code, {int? vehicleId, String? reg, String? type}) async {
    final r = await Api.I.post('/qr/link', data: {
      'code': code,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (reg != null) 'reg_number': reg,
      if (type != null) 'vehicle_type': type,
    });
    return r.message;
  }
}

class ExpenseRepo {
  static List<ExpenseCategory>? _cats;

  static Future<List<ExpenseCategory>> categories({bool refresh = false}) async {
    if (_cats != null && !refresh) return _cats!;
    _cats = asList((await Api.I.get('/expense-categories')).data).map(ExpenseCategory.fromJson).toList();
    return _cats!;
  }

  static Future<ExpenseCategory> addCategory(String name, {String? color, bool isFuel = false}) async {
    final r = await Api.I.post('/expense-categories', data: {'name': name, 'color': color, 'is_fuel': isFuel});
    _cats = null;
    return ExpenseCategory.fromJson(asMap(r.data));
  }

  static Future<void> deleteCategory(int id) async {
    await Api.I.delete('/expense-categories/$id');
    _cats = null;
  }

  static Future<ApiResult<dynamic>> list(Map<String, dynamic> filters, {int page = 1}) =>
      Api.I.get('/expenses', query: {...filters, 'page': page, 'per_page': 20});

  static Future<ExpenseSummary> summary(Map<String, dynamic> filters) async =>
      ExpenseSummary.fromJson(asMap((await Api.I.get('/expenses/summary', query: filters)).data));

  static Future<Expense> save({int? id, required Map<String, dynamic> fields, String? receiptPath, bool removeReceipt = false}) async {
    final r = await Api.I.multipart(
      id == null ? '/expenses' : '/expenses/$id',
      fields: {...fields, if (removeReceipt) 'remove_receipt': true},
      files: {if (receiptPath != null) 'receipt': receiptPath},
    );
    return Expense.fromJson(asMap(r.data));
  }

  static Future<void> remove(int id) => Api.I.delete('/expenses/$id');
}

class DocRepo {
  static Future<List<DocType>> types({int? vehicleId, String? scope}) async {
    final r = await Api.I.get('/document-types', query: {'vehicle_id': vehicleId, 'scope': scope});
    return asList(r.data).map(DocType.fromJson).toList();
  }

  static Future<ApiResult<dynamic>> list(Map<String, dynamic> filters) => Api.I.get('/documents', query: filters);

  static Future<(Doc, DocType?)> detail(int id) async {
    final d = asMap((await Api.I.get('/documents/$id')).data);
    return (Doc.fromJson(d), d['type_definition'] is Map ? DocType.fromJson(asMap(d['type_definition'])) : null);
  }

  static Future<Doc> save({
    int? id,
    required Map<String, dynamic> fields,
    List<String> files = const [],
    List<String?> sides = const [],
    List<int> removeFileIds = const [],
  }) async {
    final r = await Api.I.multipart(
      id == null ? '/documents' : '/documents/$id',
      fields: {
        ...fields,
        if (sides.isNotEmpty) 'file_sides': sides.map((e) => e ?? '').toList(),
        if (removeFileIds.isNotEmpty) 'remove_file_ids': removeFileIds,
      },
      files: {if (files.isNotEmpty) 'files': files},
    );
    return Doc.fromJson(asMap(r.data));
  }

  static Future<void> remove(int id) => Api.I.delete('/documents/$id');
  static Future<List<int>> fileBytes(String url) => Api.I.bytes(url);
}

class NotificationRepo {
  static Future<ApiResult<dynamic>> list({String? type, bool unreadOnly = false, int page = 1}) =>
      Api.I.get('/notifications', query: {'type': type, 'unread': unreadOnly ? 1 : null, 'page': page});

  static Future<int> unreadCount() async => asInt(asMap((await Api.I.get('/notifications/unread-count')).data)['count']);
  static Future<void> markRead(int id) => Api.I.post('/notifications/$id/read');
  static Future<void> markAllRead() => Api.I.post('/notifications/read-all');
  static Future<void> remove(int id) => Api.I.delete('/notifications/$id');
  static Future<void> clear({String? type}) => Api.I.delete('/notifications', query: {'type': type});
}

class CallRepo {
  static Future<String> status(String id) async => '${asMap((await Api.I.get('/calls/$id')).data)['status']}';
  static Future<CallJoin> accept(String id) async => CallJoin.fromJson(asMap((await Api.I.post('/calls/$id/accept')).data));
  static Future<void> decline(String id) => Api.I.post('/calls/$id/decline');
  static Future<void> end(String id) => Api.I.post('/calls/$id/end');
}

class SubscriptionRepo {
  static Future<SubscriptionInfo> get() async => SubscriptionInfo.fromJson(asMap((await Api.I.get('/subscription')).data));

  /// Google Play purchase token server ko — server Google se check karta hai
  static Future<(SubscriptionInfo, String)> verifyPlay(String productId, String purchaseToken) async {
    final r = await Api.I.post('/subscription/play', data: {'product_id': productId, 'purchase_token': purchaseToken});
    return (SubscriptionInfo.fromJson(asMap(r.data)), r.message);
  }

  /// iPhone: App Store transaction ID server ko, server Apple se check karta hai
  static Future<(SubscriptionInfo, String)> verifyApple(String transactionId) async {
    final r = await Api.I.post('/subscription/apple', data: {'transaction_id': transactionId});
    return (SubscriptionInfo.fromJson(asMap(r.data)), r.message);
  }

  static Future<(SubscriptionInfo, String)> restoreApple(List<String> transactionIds) async {
    final r = await Api.I.post('/subscription/apple/restore', data: {'transaction_ids': transactionIds});
    return (SubscriptionInfo.fromJson(asMap(r.data)), r.message);
  }

  static Future<(SubscriptionInfo, String)> restore(List<Map<String, String>> purchases) async {
    final r = await Api.I.post('/subscription/restore', data: {'purchases': purchases});
    return (SubscriptionInfo.fromJson(asMap(r.data)), r.message);
  }
}

class TripRepo {
  static Future<List<Trip>> list({String? month, int? vehicleId}) async {
    final r = await Api.I.get('/trips', query: {if (month != null) 'month': month, if (vehicleId != null) 'vehicle_id': vehicleId});
    return asList(r.data).map(Trip.fromJson).toList();
  }

  static Future<Trip> detail(int id) async => Trip.fromJson(asMap((await Api.I.get('/trips/$id')).data));

  /// Poori ride ek saath. Network na ho to ApiException(isNetwork) — RideTracker queue mein rakhta hai
  static Future<(Trip, String)> save(Map<String, dynamic> payload) async {
    final r = await Api.I.post('/trips', data: payload);
    return (Trip.fromJson(asMap(r.data)), r.message);
  }

  static Future<Trip> update(int id, Map<String, dynamic> data) async =>
      Trip.fromJson(asMap((await Api.I.patch('/trips/$id', data: data)).data));
  static Future<void> remove(int id) => Api.I.delete('/trips/$id');
  static Future<RideStats> stats(String month, {int? vehicleId}) async =>
      RideStats.fromJson(asMap((await Api.I.get('/trips/stats', query: {'month': month, if (vehicleId != null) 'vehicle_id': vehicleId})).data));
  static Future<void> renameRoute(int id, String? name) => Api.I.patch('/routes/$id', data: {'name': name});
}

class MapsRepo {
  static Future<List<PlaceHit>> search(String q, {double? lat, double? lng, String? session}) async {
    final r = await Api.I.get('/maps/search', query: {'q': q, if (lat != null) 'lat': lat, if (lng != null) 'lng': lng, if (session != null) 'session': session});
    return asList(r.data).map(PlaceHit.fromJson).toList();
  }

  static Future<GeoPoint> place(String id, {String? session}) async {
    final d = asMap((await Api.I.get('/maps/place/$id', query: {if (session != null) 'session': session})).data);
    return GeoPoint(asDouble(d['lat']), asDouble(d['lng']), asStr(d['name']));
  }

  static Future<RoutePlan> route(GeoPoint from, GeoPoint to, {bool bike = false}) async => RoutePlan.fromJson(asMap((await Api.I.post('/maps/route', data: {
        'from': {'lat': from.lat, 'lng': from.lng},
        'to': {'lat': to.lat, 'lng': to.lng},
        'mode': bike ? 'bike' : 'car',
      }))
          .data));
}

/// Family sharing. vehicles: [{id, access}] (access: full | view)
class FamilyRepo {
  static Future<FamilyData> load() async => FamilyData.fromJson(asMap((await Api.I.get('/family')).data));

  static Future<String> add({required String name, required String mobile, String? relation, List<Map<String, dynamic>> vehicles = const []}) async {
    final r = await Api.I.post('/family/members', data: {'name': name, 'mobile': mobile, if (relation != null) 'relation': relation, 'vehicles': vehicles});
    return r.message.isEmpty ? 'Added' : r.message;
  }

  static Future<void> update(int id, {String? name, String? relation}) =>
      Api.I.put('/family/members/$id', data: {if (name != null) 'name': name, 'relation': relation});

  static Future<void> setVehicles(int id, List<Map<String, dynamic>> vehicles) => Api.I.put('/family/members/$id/vehicles', data: {'vehicles': vehicles});

  static Future<void> remove(int id) => Api.I.delete('/family/members/$id');

  static Future<void> leave(int memberId) => Api.I.post('/family/leave/$memberId');
}

/// Razorpay: sticker order aur (alternative billing) plan
class PaymentRepo {
  static Future<PayConfig> config() async => PayConfig.fromJson(asMap((await Api.I.get('/payments/config')).data));

  /// returns checkout options
  static Future<Map<String, dynamic>> planOrder(String planCode, {String? externalToken}) async =>
      asMap((await Api.I.post('/payments/razorpay/plan', data: {'plan_code': planCode, if (externalToken != null) 'external_token': externalToken})).data);

  static Future<Map<String, dynamic>> stickerOrder({required int quantity, required String name, required String address, required String city, String? state, required String pincode}) async =>
      asMap((await Api.I.post('/payments/razorpay/sticker', data: {
        'quantity': quantity, 'name': name, 'address': address, 'city': city, if (state != null && state.isNotEmpty) 'state': state, 'pincode': pincode,
      })).data);

  /// returns (data, message)
  static Future<(Map<String, dynamic>, String)> verify(Map<String, String> r) async {
    final res = await Api.I.post('/payments/razorpay/verify', data: r);
    return (asMap(res.data), res.message.isEmpty ? 'Payment received' : res.message);
  }
}

/// Logged-in devices
class SessionRepo {
  static Future<List<LoginSession>> list() async => asList((await Api.I.get('/auth/sessions')).data).map(LoginSession.fromJson).toList();
  static Future<void> end(int id) => Api.I.delete('/auth/sessions/$id');
  static Future<String> logoutOthers({String? fcmToken}) async {
    final r = await Api.I.post('/auth/logout-others', data: {if (fcmToken != null) 'fcm_token': fcmToken});
    return r.message;
  }
}

/// "Samsung SM-A515F" jaisa naam (Settings > Logged-in devices)
Future<String> deviceName() async {
  try {
    final info = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final a = await info.androidInfo;
      final brand = a.manufacturer.isEmpty ? '' : a.manufacturer[0].toUpperCase() + a.manufacturer.substring(1);
      return '$brand ${a.model}'.trim();
    }
    if (Platform.isIOS) return (await info.iosInfo).model;
  } catch (_) {}
  return 'Phone';
}
