import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import '../../config/app_theme.dart';
import '../../controllers/vehicle_controller.dart';
import '../../models/vehicle_model.dart';
import '../../services/vehicle_service.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart'; // for Uint8List on some setups (usually dart:typed_data enough)

class VehicleDetailsView extends StatefulWidget {
  const VehicleDetailsView({super.key});

  @override
  State<VehicleDetailsView> createState() => _VehicleDetailsViewState();
}

class _VehicleDetailsViewState extends State<VehicleDetailsView> {
  final _service = VehicleService();
  final _vehicleCtrl = Get.find<VehicleController>();
  late final int vehicleId;

  final Rx<Uint8List?> qrImageBytes = Rx<Uint8List?>(null);

  final Rx<VehicleModel?> vehicle = Rx<VehicleModel?>(null);
  final Rx<QrInfo?> qr = Rx<QrInfo?>(null);
  final RxBool loading = true.obs;
  final RxBool downloading = false.obs;

  @override
  void initState() {
    super.initState();
    vehicleId = Get.arguments as int;
    _load();
  }

  Future<void> _load() async {
    loading.value = true;
    try {
      final v = await _service.getVehicle(vehicleId);
      vehicle.value = v;

      try {
        final q = await _service.getQr(vehicleId);
        qr.value = q;

        // 👇 fetch QR image bytes via authenticated Dio call
        if (q.pngUrl != null && q.pngUrl!.isNotEmpty) {
          try {
            final bytes = await _service.downloadQrPng(vehicleId);
            qrImageBytes.value = Uint8List.fromList(bytes);
          } catch (e) {
            debugPrint('QR image fetch failed: $e');
            qrImageBytes.value = null;
          }
        }
      } catch (_) {
        qr.value = v.activeQr;
      }
    } catch (e) {
      Get.snackbar('Error', e.toString(),
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    } finally {
      loading.value = false;
    }
  }

  Future<void> _download({required bool pdf}) async {
    downloading.value = true;
    try {
      final bytes = pdf
          ? await _service.downloadQrPdf(vehicleId)
          : await _service.downloadQrPng(vehicleId);
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/qr_${vehicleId}_${DateTime.now().millisecondsSinceEpoch}.${pdf ? 'pdf' : 'png'}';
      final file = File(path);
      await file.writeAsBytes(bytes);
      await OpenFilex.open(path);
      Get.snackbar('Downloaded', 'File saved and opened.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppTheme.primary,
          colorText: Colors.white,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    } catch (e) {
      Get.snackbar('Download failed', e.toString(),
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    } finally {
      downloading.value = false;
    }
  }

  Future<void> _regenerate() async {
    try {
      await _service.regenerateQr(vehicleId);
      await _load();
      _vehicleCtrl.loadVehicles(showLoader: false);
      Get.snackbar('Success', 'QR regenerated.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppTheme.primary,
          colorText: Colors.white,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    } catch (e) {
      Get.snackbar('Error', e.toString(),
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    }
  }

  Future<void> _deactivateQr() async {
    final ok = await Get.dialog<bool>(AlertDialog(
      title: const Text('Deactivate QR?'),
      content: const Text(
          'The current QR will stop working. You can regenerate it later.'),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
        TextButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Deactivate', style: TextStyle(color: Colors.red))),
      ],
    ));
    if (ok != true) return;
    try {
      await _service.deactivateQr(vehicleId);
      await _load();
      _vehicleCtrl.loadVehicles(showLoader: false);
      Get.snackbar('Deactivated', 'QR deactivated.',
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    } catch (e) {
      Get.snackbar('Error', e.toString(),
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16),
          borderRadius: 12);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vehicle Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: Obx(() {
        if (loading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        final v = vehicle.value;
        if (v == null) {
          return const Center(child: Text('Vehicle not found'));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.directions_car_filled,
                          color: AppTheme.primary, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v.regNumber.toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700)),
                          Text(v.displayName,
                              style: TextStyle(color: Colors.grey.shade700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('QR Code',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 16),
                    Obx(() {
                      final bytes = qrImageBytes.value;
                      if (qr.value?.pngUrl == null) {
                        return Container(
                          height: 220,
                          alignment: Alignment.center,
                          child: Text('No active QR',
                              style: TextStyle(color: Colors.grey.shade600)),
                        );
                      }
                      if (bytes == null) {
                        return const SizedBox(
                          height: 240,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          bytes,
                          height: 240,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        ),
                      );
                    }),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: downloading.value
                                ? null
                                : () => _download(pdf: false),
                            icon: const Icon(Icons.image_outlined),
                            label: const Text('PNG'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: downloading.value
                                ? null
                                : () => _download(pdf: true),
                            icon: const Icon(Icons.picture_as_pdf_outlined),
                            label: const Text('PDF'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _regenerate,
              icon: const Icon(Icons.refresh),
              label: const Text('Regenerate QR'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _deactivateQr,
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red)),
              icon: const Icon(Icons.block),
              label: const Text('Deactivate QR'),
            ),
          ],
        );
      }),
    );
  }
}