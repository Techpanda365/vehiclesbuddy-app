import 'package:get_storage/get_storage.dart';

class StorageService {
  static final GetStorage _box = GetStorage();

  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';

  static Future<void> init() async {
    await GetStorage.init();
  }

  static String? get token => _box.read<String>(_tokenKey);

  static Future<void> saveToken(String token) async {
    await _box.write(_tokenKey, token);
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    await _box.write(_userKey, user);
  }

  static Map<String, dynamic>? get user {
    final data = _box.read(_userKey);
    if (data == null) return null;
    return Map<String, dynamic>.from(data);
  }

  static bool get isLoggedIn => token != null && token!.isNotEmpty;

  static Future<void> clear() async {
    await _box.remove(_tokenKey);
    await _box.remove(_userKey);
  }
}