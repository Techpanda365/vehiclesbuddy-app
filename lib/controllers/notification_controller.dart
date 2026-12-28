import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../utils/api_exception.dart';

class NotificationController extends GetxController {
  final _service = NotificationService();

  final RxList<NotificationModel> items = <NotificationModel>[].obs;
  final RxInt unreadCount = 0.obs;
  final RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    refreshCount();
    loadNotifications(); // 👈 yeh line honi chahiye
  }

  Future<void> refreshCount() async {
    try {
      unreadCount.value = await _service.getUnreadCount();
    } catch (_) {}
  }

  Future<void> loadNotifications() async {
    isLoading.value = true;
    try {
      final list = await _service.getNotifications();
      debugPrint('Notifications loaded: ${list.length}'); // 👈 add karo
      items.assignAll(list);
    } catch (e) {
      debugPrint('loadNotifications error: $e'); // 👈 add karo
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> markRead(NotificationModel n) async {
    if (n.isRead) return;
    try {
      await _service.markRead(n.id);
      final idx = items.indexWhere((e) => e.id == n.id);
      if (idx >= 0) {
        items[idx] = NotificationModel(
          id: n.id,
          title: n.title,
          message: n.message,
          type: n.type,
          isRead: true,
          createdAt: n.createdAt,
        );
        if (unreadCount.value > 0) unreadCount.value--;
      }
    } catch (_) {}
  }
}