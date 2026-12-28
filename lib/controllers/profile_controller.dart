import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import '../models/user_model.dart';
import '../services/profile_service.dart';
import '../utils/api_exception.dart';

class ProfileController extends GetxController {
  final _service = ProfileService();

  final Rxn<UserModel> user = Rxn<UserModel>();
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;

  Future<void> loadProfile() async {
    isLoading.value = true;
    try {
      user.value = await _service.getProfile();
    } on ApiException catch (e) {
      Get.snackbar('Error', e.message,
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> updateProfile({required String name, String? email}) async {
    isSaving.value = true;
    try {
      user.value = await _service.updateProfile(name: name, email: email);
      Get.snackbar('Saved', 'Profile updated.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Get.theme.colorScheme.primary,
          colorText: Get.theme.colorScheme.onPrimary,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
      return true;
    } on ApiException catch (e) {
      Get.snackbar('Error', e.message,
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}