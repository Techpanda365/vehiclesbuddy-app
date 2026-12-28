import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../models/vehicle_model.dart';
import '../services/vehicle_service.dart';
import '../utils/api_exception.dart';

class VehicleController extends GetxController {
  final _service = VehicleService();

  final RxList<VehicleModel> vehicles = <VehicleModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadVehicles();
  }

  Future<void> loadVehicles({bool showLoader = true}) async {
    if (showLoader) isLoading.value = true;
    try {
      final list = await _service.getVehicles();
      vehicles.assignAll(list);
    } on ApiException catch (e) {
      _snack('Error', e.message);
    } catch (e, st) {
      debugPrint('loadVehicles error: $e\n$st');
      _snack('Error', 'Failed to load vehicles.');
    } finally {
      if (showLoader) isLoading.value = false;
    }
  }

  /// Vehicle create karta hai. Success par `true` return karta hai.
  ///
  /// NOTE: yahan success snackbar JAAN-BOOJHKAR nahi dikhaya jaata.
  /// GetX 4.x mein agar snackbar khula ho to `Get.back()` page pop karne ki
  /// jagah sirf snackbar band kar deta hai. Isliye success message
  /// Dashboard par (page pop hone ke BAAD) dikhaya jaata hai.
  Future<bool> addVehicle({
    required String regNumber,
    required String vehicleType,
    String? brand,
    String? model,
    String? color,
    String? photoPath,
  }) async {
    isSubmitting.value = true;
    try {
      await _service.createVehicle(
        regNumber: regNumber,
        vehicleType: vehicleType,
        brand: brand,
        model: model,
        color: color,
        photoPath: photoPath,
      );
      // List refresh (loader ke bina, taaki dashboard flicker na kare)
      await loadVehicles(showLoader: false);
      return true;
    } on ApiException catch (e) {
      _snack('Error', e.message);
      return false;
    } catch (e, st) {
      debugPrint('addVehicle error: $e\n$st');
      _snack('Error', 'Unexpected error: $e');
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  /// Dashboard jaise screens se success message dikhane ke liye.
  void showSuccess(String message, {String title = 'Success'}) =>
      _snack(title, message, success: true);

  Future<void> deleteVehicle(int id) async {
    try {
      await _service.deleteVehicle(id);
      vehicles.removeWhere((v) => v.id == id);
      _snack('Deactivated', 'Vehicle deactivated.', success: true);
    } on ApiException catch (e) {
      _snack('Error', e.message);
    }
  }

  void _snack(String title, String message, {bool success = false}) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor:
      success ? Get.theme.colorScheme.primary : Get.theme.colorScheme.error,
      colorText: Get.theme.colorScheme.onPrimary,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
      duration: const Duration(seconds: 3),
    );
  }
}