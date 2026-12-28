import '../config/api_config.dart';
import '../models/notification_model.dart';
import 'dio_client.dart';

class NotificationService {
  final _client = DioClient.instance;

  Future<List<NotificationModel>> getNotifications({int page = 1}) async {
    final res = await _client.get(
      ApiConfig.notifications,
      query: {'page': page},
    );
    final data = res.data;
    List list = [];
    if (data is Map && data['data'] is Map && data['data']['data'] is List) {
      list = data['data']['data'];
    } else if (data is Map && data['data'] is List) {
      list = data['data'];
    } else if (data is List) {
      list = data;
    }
    return list
        .map((e) => NotificationModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<int> getUnreadCount() async {
    final res = await _client.get(ApiConfig.unreadCount);
    final data = res.data;
    if (data is Map) {
      final c = data['count'] ?? data['unread_count'] ?? data['data'];
      if (c is int) return c;
      if (c is Map && c['count'] is int) return c['count'];
    }
    if (data is int) return data;
    return 0;
  }

  Future<void> markRead(int id) async {
    await _client.post(ApiConfig.notificationRead(id));
  }
}