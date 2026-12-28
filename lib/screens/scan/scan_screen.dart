import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Shop / distributor se mila sticker scan karke gaadi se jodo.
/// arguments: {'vehicleId': 5}  -> seedha isi gaadi se jodna hai
///            {'pick': true}    -> naya khaali sticker scan karke code wapas do (Add vehicle form)
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _ctrl = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, formats: const [BarcodeFormat.qrCode]);
  late final int? _forVehicle = (Get.arguments is Map) ? (Get.arguments as Map)['vehicleId'] as int? : null;
  late final bool _pick = (Get.arguments is Map) && (Get.arguments as Map)['pick'] == true;
  bool _handling = false;
  bool _torch = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    if (_handling || cap.barcodes.isEmpty) return;
    final code = cap.barcodes.first.rawValue;
    if (code == null || code.isEmpty) return;
    _handling = true;
    await _ctrl.stop();

    try {
      final check = await VehicleRepo.checkSticker(code);
      if (!mounted) return;
      await _showResult(code, check);
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
    if (!mounted) return;
    _handling = false;
    await _ctrl.start();
  }

  Future<void> _showResult(String code, QrCheck c) async {
    if (c.state != 'unassigned') {
      await showModalBottomSheet(
        context: context,
        builder: (s) => _ResultSheet(
          icon: c.state == 'yours' ? Icons.verified_rounded : Icons.error_outline_rounded,
          color: c.state == 'yours' ? AppColors.go : AppColors.stop,
          title: switch (c.state) {
            'yours' => 'Already linked',
            'taken' => 'Sticker in use',
            'inactive' => 'Sticker switched off',
            _ => 'Not our sticker',
          },
          message: c.message,
          actions: [
            if (c.state == 'yours' && c.vehicleId != null)
              FilledButton(
                onPressed: () {
                  Navigator.pop(s);
                  Get.offNamed(Routes.vehicleDetail, arguments: c.vehicleId);
                },
                child: Text('Open vehicle'.tr),
              ),
            OutlinedButton(onPressed: () => Navigator.pop(s), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)), child: Text('Scan again'.tr)),
          ],
        ),
      );
      return;
    }

    // Naya sticker
    if (_pick) {
      Get.back(result: {'code': code, 'serial': c.serial});
      return;
    }
    if (_forVehicle != null) {
      final ok = await confirmDialog(context,
          title: 'Link sticker @p0?'.trParams({'p0': '${c.serial ?? ''}'}), message: 'If this vehicle has an old sticker, it will stop working. This sticker will be used instead.'.tr, confirm: 'Link'.tr, danger: false);
      if (ok) await _link(code, vehicleId: _forVehicle);
      return;
    }

    List<Vehicle> vehicles = [];
    try {
      // Sticker sirf apni gaadi par lagta hai
      vehicles = (await VehicleRepo.list()).where((v) => v.isOwner).toList();
    } catch (_) {}
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(s).size.height * .75),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
            Row(children: [
              const IconTile(Icons.qr_code_2_rounded, color: AppColors.go),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('New sticker'.tr, style: s.text.titleLarge),
                  Text('Serial @p0'.trParams({'p0': '${c.serial ?? ''}'}), style: TextStyle(color: s.pal.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            Text('Which vehicle is it stuck on?'.tr, style: s.text.titleMedium),
            const SizedBox(height: 10),
            for (final v in vehicles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  padding: const EdgeInsets.all(12),
                  onTap: () async {
                    Navigator.pop(s);
                    await _link(code, vehicleId: v.id);
                  },
                  child: Row(children: [
                    NumberPlate(v.regNumber, size: PlateSize.sm),
                    const SizedBox(width: 12),
                    Expanded(child: Text(v.displayName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    if (v.qr != null) Text('replaces old sticker'.tr, style: TextStyle(color: s.pal.muted, fontSize: 12)),
                  ]),
                ),
              ),
            Panel(
              padding: const EdgeInsets.all(12),
              onTap: () {
                Navigator.pop(s);
                Get.offNamed(Routes.vehicleForm, arguments: {'qr_code': code, 'serial': c.serial});
              },
              child: Row(children: [
                Icon(Icons.add_circle_rounded, color: s.isDark ? s.pal.accent : AppColors.ink),
                const SizedBox(width: 12),
                Text('A new vehicle'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _link(String code, {required int vehicleId}) async {
    try {
      final msg = await VehicleRepo.linkSticker(code, vehicleId: vehicleId);
      AppCtrl.to.bumpData();
      toast(msg.isEmpty ? 'Sticker linked' : msg);
      Get.back(result: true);
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_pick ? 'Scan your sticker'.tr : 'Scan QR sticker'.tr, style: const TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Torch'.tr,
            icon: Icon(_torch ? Icons.flash_on_rounded : Icons.flash_off_rounded),
            onPressed: () {
              _ctrl.toggleTorch();
              setState(() => _torch = !_torch);
            },
          ),
        ],
      ),
      body: Stack(children: [
        MobileScanner(controller: _ctrl, onDetect: _onDetect),
        // Viewfinder
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(border: Border.all(color: AppColors.plate, width: 3), borderRadius: BorderRadius.circular(24)),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 40,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .65), borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                _pick
                    ? 'Point at the blank VehiclesBuddy sticker you got from the shop. It will be linked to the vehicle you add next.'.tr
                    : _forVehicle != null
                        ? 'Point at the new sticker to link it to this vehicle.'.tr
                        : 'Point at the QR sticker on your vehicle. We\'ll link it to your account.'.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4),
              ),
              TextButton.icon(
                onPressed: () => Get.toNamed(Routes.buyStickers),
                style: TextButton.styleFrom(foregroundColor: AppColors.plate),
                icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                label: Text('No sticker yet? Buy one'.tr),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ResultSheet extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, message;
  final List<Widget> actions;
  const _ResultSheet({required this.icon, required this.color, required this.title, required this.message, required this.actions});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [IconTile(icon, color: color), const SizedBox(width: 12), Expanded(child: Text(title.tr, style: context.text.titleLarge))]),
            const SizedBox(height: 12),
            Text(Fmt.cap(message), style: TextStyle(color: context.pal.muted, height: 1.45)),
            const SizedBox(height: 18),
            for (final a in actions) Padding(padding: const EdgeInsets.only(bottom: 8), child: a),
          ]),
        ),
      );
}
