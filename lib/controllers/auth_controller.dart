import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';
import '../utils/api_exception.dart';
import '../utils/storage_service.dart';
import 'vehicle_controller.dart';
import 'notification_controller.dart';
import 'profile_controller.dart';

class AuthController extends GetxController {
  final _authService = AuthService();

  // ---------- Login (request OTP) ----------
  final mobileController = TextEditingController();
  final RxBool isRequestingOtp = false.obs;

  // ---------- Verify OTP ----------
  final otpController = TextEditingController();
  final nameController = TextEditingController();
  final RxBool isVerifyingOtp = false.obs;
  final RxString registeredMobile = ''.obs;

  @override
  void onClose() {
    mobileController.dispose();
    otpController.dispose();
    nameController.dispose();
    super.onClose();
  }

  // ---------- Actions ----------

  Future<void> requestOtp() async {
    final mobile = mobileController.text.trim();

    if (mobile.length < 10) {
      _snack('Invalid mobile', 'Please enter a valid mobile number.');
      return;
    }

    isRequestingOtp.value = true;
    try {
      await _authService.requestOtp(mobile: mobile);
      registeredMobile.value = mobile;
      _snack('OTP Sent', 'Please check your messages.', success: true);
      Get.toNamed('/otp');
    } on ApiException catch (e) {
      _snack('Error', e.message);
    } catch (_) {
      _snack('Error', 'Something went wrong. Please try again.');
    } finally {
      isRequestingOtp.value = false;
    }
  }

  Future<void> verifyOtp() async {
    final otp = otpController.text.trim();
    final name = nameController.text.trim();

    if (otp.length < 4) {
      _snack('Invalid OTP', 'Please enter the OTP sent to your mobile.');
      return;
    }

    isVerifyingOtp.value = true;
    try {
      await _authService.verifyOtp(
        mobile: registeredMobile.value,
        otp: otp,
        name: name.isEmpty ? null : name,
        platform: 'android',
      );
      _snack('Welcome!', 'Logged in successfully.', success: true);
      try {
        await FcmService().init();
      } catch (e) {
        debugPrint('FCM init after login failed: $e');
      }
      Get.offAllNamed('/dashboard');
    } on ApiException catch (e) {
      _snack('Verification failed', e.message);
    } catch (_) {
      _snack('Error', 'Something went wrong. Please try again.');
    } finally {
      isVerifyingOtp.value = false;
    }
  }

  Future<void> logout() async {
    // Unregister FCM token first
    try {
      await FcmService().unregisterToken();
    } catch (_) {}

    await _authService.logout();

    if (Get.isRegistered<VehicleController>()) {
      Get.delete<VehicleController>(force: true);
    }
    if (Get.isRegistered<NotificationController>()) {
      Get.delete<NotificationController>(force: true);
    }
    if (Get.isRegistered<ProfileController>()) {
      Get.delete<ProfileController>(force: true);
    }

    Get.offAllNamed('/login');
  }


  bool get isLoggedIn => StorageService.isLoggedIn;

  // ---------- Helpers ----------
  void _snack(String title, String message, {bool success = false}) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor:
      success ? Colors.green.shade600 : Colors.red.shade600,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
      duration: const Duration(seconds: 3),
    );
  }
}