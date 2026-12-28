import '../config/api_config.dart';
import '../models/user_model.dart';
import '../utils/storage_service.dart';
import 'dio_client.dart';

class ProfileService {
  final _client = DioClient.instance;

  Future<UserModel> getProfile() async {
    final res = await _client.get(ApiConfig.profile);
    final data = res.data is Map && res.data['data'] != null
        ? res.data['data']
        : res.data;
    return UserModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<UserModel> updateProfile({
    required String name,
    String? email,
  }) async {
    final res = await _client.put(
      ApiConfig.profile,
      data: {'name': name, if (email != null) 'email': email},
    );
    final data = res.data is Map && res.data['data'] != null
        ? res.data['data']
        : res.data;
    final user = UserModel.fromJson(Map<String, dynamic>.from(data));
    await StorageService.saveUser(user.toJson());
    return user;
  }
}