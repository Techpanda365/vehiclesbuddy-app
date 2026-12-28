import '../config/api_config.dart';
import '../models/user_model.dart';
import '../utils/storage_service.dart';
import 'dio_client.dart';

class AuthService {
  final _client = DioClient.instance;

  Future<void> requestOtp({
    required String mobile,
    String purpose = 'login',
  }) async {
    await _client.post(
      ApiConfig.requestOtp,
      data: {'mobile': mobile, 'purpose': purpose},
    );
  }

  Future<({String token, UserModel user})> verifyOtp({
    required String mobile,
    required String otp,
    String? name,
    String? fcmToken,
    String platform = 'android',
  }) async {
    final res = await _client.post(
      ApiConfig.verifyOtp,
      data: {
        'mobile': mobile,
        'otp': otp,
        if (name != null && name.isNotEmpty) 'name': name,
        if (fcmToken != null) 'fcm_token': fcmToken,
        'platform': platform,
      },
    );

    final data = res.data as Map<String, dynamic>;
    final token = data['token']?.toString() ?? '';
    final userJson = Map<String, dynamic>.from(data['user'] ?? {});

    await StorageService.saveToken(token);
    await StorageService.saveUser(userJson);

    return (token: token, user: UserModel.fromJson(userJson));
  }

  Future<void> logout() async {
    try {
      await _client.post(ApiConfig.logout);
    } catch (_) {
      // Even if logout API fails, clear local
    } finally {
      await StorageService.clear();
    }
  }
}