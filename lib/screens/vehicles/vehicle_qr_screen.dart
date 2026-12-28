import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/brand.dart';
import '../../widgets/ui.dart';

class VehicleQrScreen extends StatefulWidget {
  const VehicleQrScreen({super.key});
  @override
  State<VehicleQrScreen> createState() => _VehicleQrScreenState();
}

class _VehicleQrScreenState extends State<VehicleQrScreen> {
  // arguments: id, ya {'id', 'owner'} (family member ko sticker badalne / band karne ka option nahi)
  late final int id = Get.arguments is Map ? asInt((Get.arguments as Map)['id']) : Get.arguments as int;
  late final bool owner = Get.arguments is Map ? (Get.arguments as Map)['owner'] != false : true;
  QrInfo? _qr;
  Uint8List? _png;
  bool _loading = true;
  bool _noQr = false;
  String? _busy; // 'png'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final q = await VehicleRepo.qr(id);
      final b = await VehicleRepo.qrPng(id);
      if (!mounted) return;
      setState(() {
        _qr = q;
        _png = Uint8List.fromList(b);
        _noQr = false;
      });
    } on ApiException catch (e) {
      if (e.status == 404) {
        setState(() => _noQr = true);
      } else {
        toast(e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveImage() async {
    setState(() => _busy = 'png');
    try {
      final bytes = await VehicleRepo.qrPng(id);
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/qr-${_qr?.serial ?? id}.png');
      await f.writeAsBytes(bytes);
      final r = await OpenFilex.open(f.path);
      if (r.type != ResultType.done) toast('Saved to ${f.path}');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Sticker kho gaya / kharab: shop se naya khaali sticker lo aur scan karo
  Future<void> _replace() async {
    await Get.toNamed(Routes.scan, arguments: {'vehicleId': id});
    AppCtrl.to.bumpData();
    _load();
  }

  Future<void> _deactivate() async {
    final ok = await confirmDialog(context,
        title: 'Switch off this QR?'.tr, message: 'People scanning your sticker will see that it\'s no longer active.'.tr, confirm: 'Switch off'.tr);
    if (!ok) return;
    try {
      await VehicleRepo.deactivateQr(id);
      AppCtrl.to.bumpData();
      toast('QR switched off');
      _load();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(title: Text('QR sticker'.tr)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _noQr
              ? EmptyView(
                  icon: Icons.qr_code_scanner_rounded,
                  title: 'No sticker linked'.tr,
                  message: owner
                      ? 'Get a blank VehiclesBuddy sticker from a shop or distributor and scan it to link it to this vehicle.'.tr
                      : 'The vehicle owner can link a sticker to this vehicle.'.tr,
                  actionLabel: owner ? 'Scan sticker'.tr : null,
                  onAction: owner ? _replace : null,
                )
              : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
                  // Sticker preview: wahi design jo chhapa hua sticker hai
                  _StickerCard(png: _png, serial: _qr?.serial),
                  const SizedBox(height: 14),
                  Row(children: [
                    Icon(Icons.visibility_rounded, size: 18, color: p.muted),
                    const SizedBox(width: 6),
                    Text('Scanned @p0 times'.trParams({'p0': '${_qr?.scanCount ?? 0}'}), style: TextStyle(color: p.muted)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        final u = _qr?.url;
                        if (u == null) return;
                        Clipboard.setData(ClipboardData(text: u));
                        toast('Link copied');
                      },
                      icon: const Icon(Icons.link_rounded, size: 18),
                      label: Text('Copy link'.tr),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy == null ? _saveImage : null,
                    icon: const Icon(Icons.image_rounded),
                    label: Text('Save QR image'.tr),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final u = _qr?.url;
                      if (u != null) await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text('See what people see when they scan'.tr),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                  if (owner) const SectionHead('Sticker lost or damaged?'),
                  if (owner) Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      ListTile(
                        leading: const Icon(Icons.qr_code_scanner_rounded),
                        title: Text('Replace with a new sticker'.tr),
                        subtitle: Text('Get one from a shop and scan it. The old sticker stops working.'.tr),
                        onTap: _replace,
                      ),
                      const Divider(indent: 56),
                      ListTile(
                        leading: const Icon(Icons.block_rounded, color: AppColors.stop),
                        title: Text('Switch off QR'.tr, style: TextStyle(color: AppColors.stop)),
                        onTap: _deactivate,
                      ),
                    ]),
                  ),
                ]),
    );
  }
}

/// App mein sticker ka preview: bilkul chhape hue sticker jaisa (sab peela, koi safed nahi)
class _StickerCard extends StatelessWidget {
  final Uint8List? png;
  final String? serial;
  const _StickerCard({this.png, this.serial});

  @override
  Widget build(BuildContext context) {
    final cfg = AppCtrl.to.config.value;
    const ink = AppColors.ink;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          decoration: BoxDecoration(color: AppColors.plate, borderRadius: BorderRadius.circular(26), border: Border.all(color: ink, width: 4)),
          child: Column(children: [
            const Row(children: [PlateMark(width: 44), SizedBox(width: 10), BrandWordmark(size: 24)]),
            Padding(
              // QR ka background server se hi peela aata hai
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: png == null ? const AspectRatio(aspectRatio: 1) : Image.memory(png!, filterQuality: FilterQuality.none),
            ),
            Text('Scan to reach the owner'.tr, style: TextStyle(color: ink, fontFamily: AppTheme.display, fontWeight: FontWeight.w800, fontSize: 22)),
            if ((cfg.tagline ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(cfg.tagline!, style: const TextStyle(color: ink, fontFamily: AppTheme.display, fontWeight: FontWeight.w500, fontSize: 14)),
              ),
            const SizedBox(height: 10),
            Container(height: 1.5, color: ink),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(children: [TextSpan(text: 'Powered by '.tr), TextSpan(text: 'Techpanda IT Services'.tr, style: TextStyle(fontWeight: FontWeight.w800))]),
              style: TextStyle(color: ink, fontFamily: AppTheme.display, fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ]),
        ),
      ),
    );
  }
}
