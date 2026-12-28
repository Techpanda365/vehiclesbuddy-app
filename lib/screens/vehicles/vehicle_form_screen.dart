import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../subscription/subscription_screen.dart';
import '../../widgets/form.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Add / edit vehicle.
/// arguments: Vehicle (edit)  |  {'qr_code': '...', 'serial': 'VB..'} (sticker scan ke baad nayi gaadi)
/// Nayi gaadi: pehle shop/distributor wala khaali sticker scan hota hai, phir baaki form.
/// App khud QR nahi banata.
class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({super.key});
  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  Vehicle? _edit;
  String? _qrCode, _serial;

  static const _relations = ['Father', 'Mother', 'Spouse', 'Brother', 'Sister', 'Son', 'Daughter', 'Friend'];
  final _fName = TextEditingController();
  final _fMobile = TextEditingController();
  String? _fRelation;
  bool _fOnScan = true;

  final _reg = TextEditingController();
  final _nick = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _color = TextEditingController();
  final _year = TextEditingController();
  final _odo = TextEditingController();
  String _type = 'car';
  String? _fuel;
  DateTime? _purchase;
  String? _photo;
  bool _removePhoto = false;
  bool _busy = false;
  ApiException? _err;

  @override
  void initState() {
    super.initState();
    final a = Get.arguments;
    if (a is Vehicle) {
      _edit = a;
      _reg.text = a.regNumber;
      _nick.text = a.nickname ?? '';
      _brand.text = a.brand ?? '';
      _model.text = a.model ?? '';
      _color.text = a.color ?? '';
      _year.text = a.year?.toString() ?? '';
      _odo.text = a.odometer?.toString() ?? '';
      _type = a.vehicleType;
      _fuel = a.fuelType;
      _purchase = Fmt.parse(a.purchaseDate);
      final f = a.family;
      if (f != null) {
        _fName.text = f.name ?? '';
        _fMobile.text = f.mobile;
        _fRelation = f.relation;
        _fOnScan = f.showOnScan;
      }
    } else if (a is Map) {
      _qrCode = a['qr_code'] as String?;
      _serial = a['serial'] as String?;
    }
    // Nayi gaadi: profile mein emergency contact hai to wahi pehle se bhar do
    if (_edit == null) {
      final u = AppCtrl.to.user.value;
      if ((u?.emergencyMobile ?? '').isNotEmpty) {
        _fName.text = u!.emergencyName ?? '';
        _fMobile.text = u.emergencyMobile!.replaceAll(RegExp(r'^\+?91'), '');
      }
    }
    _reg.addListener(() => setState(() {}));
    _fMobile.addListener(() => setState(() {}));

    // Sticker zaroori hai aur abhi scan nahi hua -> seedha scanner kholo
    if (_edit == null && _qrCode == null && AppCtrl.to.config.value.stickerRequired) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scanSticker());
    }
  }

  bool get _isNew => _edit == null;

  Future<void> _scanSticker() async {
    final r = await Get.toNamed(Routes.scan, arguments: {'pick': true});
    if (!mounted || r is! Map) return;
    setState(() {
      _qrCode = r['code'] as String?;
      _serial = r['serial'] as String?;
      _err = null;
    });
  }

  @override
  void dispose() {
    for (final c in [_reg, _nick, _brand, _model, _color, _year, _odo, _fName, _fMobile]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_isNew && _qrCode == null && AppCtrl.to.config.value.stickerRequired) {
      toast('Scan your VehiclesBuddy sticker first', error: true);
      _scanSticker();
      return;
    }
    final fMobile = _fMobile.text.replaceAll(RegExp(r'\D'), '');
    if (fMobile.isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(fMobile)) {
      setState(() => _err = ApiException('', errors: {'emergency_mobile': ['Enter a valid 10-digit mobile number']}));
      return;
    }
    final reg = _reg.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (reg.length < 4) {
      setState(() => _err = ApiException('', errors: {'reg_number': ['Enter the vehicle number, like MP09AB1234']}));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final v = await VehicleRepo.save(
        id: _edit?.id,
        fields: {
          'reg_number': reg,
          'vehicle_type': _type,
          'nickname': _nick.text.trim(),
          'brand': _brand.text.trim(),
          'model': _model.text.trim(),
          'color': _color.text.trim(),
          'fuel_type': _fuel ?? '',
          'manufacturing_year': _year.text.trim(),
          'odometer': _odo.text.trim(),
          'purchase_date': _purchase == null ? '' : Fmt.apiDate(_purchase!),
          if (_qrCode != null) 'qr_code': _qrCode,
          'emergency_mobile': fMobile,
          'emergency_name': fMobile.isEmpty ? '' : _fName.text.trim(),
          'emergency_relation': fMobile.isEmpty ? '' : (_fRelation ?? ''),
          'emergency_on_scan': _fOnScan ? '1' : '0',
        },
        photoPath: _photo,
        removePhoto: _removePhoto,
      );
      AppCtrl.to.bumpData();
      if (_edit == null) {
        Get.offNamed(Routes.vehicleDetail, arguments: v.id);
        toast(_qrCode != null ? 'Vehicle added. Sticker ${_serial ?? ''} is now live.' : 'Vehicle added. Link a sticker when you get one.');
      } else {
        Get.back(result: v);
        toast('Vehicle updated');
      }
    } on ApiException catch (e) {
      if (handlePaywall(e)) return; // Free plan ki vehicle limit
      // Sticker kisi aur ne le liya / galat -> dobara scan karwao
      if (e.field('qr_code') != null) {
        setState(() {
          _qrCode = null;
          _serial = null;
        });
      }
      setState(() => _err = e);
      if (e.errors.isEmpty) toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final cfg = AppCtrl.to.config.value;
    final regText = _reg.text.trim();

    return Scaffold(
      appBar: AppBar(title: Text(_edit == null ? 'Add vehicle'.tr : (_edit!.needsDetails ? 'Complete details'.tr : 'Edit vehicle'.tr))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
        // Live plate preview
        HeroPanel(
          child: Column(children: [
            NumberPlate(regText.isEmpty ? '' : regText, size: PlateSize.lg, overrideText: regText.isEmpty ? 'MP 09 AB 1234' : null),
            const SizedBox(height: 12),
            Text(
                !_isNew
                    ? 'Changes apply to this vehicle only'.tr
                    : _qrCode != null
                        ? 'Sticker @p0 will be linked to this vehicle'.trParams({'p0': '${_serial ?? ''}'})
                        : 'Scan your sticker, then add the vehicle details'.tr,
                style: TextStyle(color: p.heroMuted, fontSize: 13),
                textAlign: TextAlign.center),
          ]),
        ),
        if (_isNew) ...[
          const SizedBox(height: 14),
          _StickerStep(
            serial: _serial,
            linked: _qrCode != null,
            mustScan: cfg.stickerRequired,
            error: _err?.field('qr_code'),
            onScan: _scanSticker,
          ),
        ],
        const SizedBox(height: 18),
        TextField(
          controller: _reg,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 \-]')), LengthLimitingTextInputFormatter(15)],
          style: AppTheme.number(context, size: 20, weight: FontWeight.w600).copyWith(letterSpacing: 1.5),
          decoration: InputDecoration(labelText: 'Vehicle number'.tr, hintText: 'MP09AB1234', errorText: _err?.field('reg_number')),
        ),
        const FormSection('Type'),
        ChipChoice<Option>(
          values: cfg.vehicleTypes,
          selected: cfg.vehicleTypes.firstWhereOrNull((o) => o.value == _type),
          label: (o) => o.label,
          icon: (o) => Icn.vehicle(o.value),
          onSelect: (o) => setState(() => _type = o.value),
        ),
        const FormSection('Fuel'),
        ChipChoice<Option>(
          values: cfg.fuelTypes,
          selected: cfg.fuelTypes.firstWhereOrNull((o) => o.value == _fuel),
          label: (o) => o.label,
          onSelect: (o) => setState(() => _fuel = _fuel == o.value ? null : o.value),
        ),
        FormSection('Details', subtitle: 'Optional, but helps you tell vehicles apart'.tr),
        TextField(controller: _nick, decoration: InputDecoration(labelText: 'Nickname'.tr, hintText: 'e.g. Papa ki car'.tr)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _brand, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Brand'.tr))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _model, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Model'.tr))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _color, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Colour'.tr))),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _year,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              decoration: InputDecoration(labelText: 'Year'.tr, errorText: _err?.field('manufacturing_year')),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _odo,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: 'Odometer'.tr, suffixText: 'km'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: DateField(label: 'Purchase date'.tr, value: _purchase, last: DateTime.now(), onChanged: (d) => setState(() => _purchase = d))),
        ]),
        FormSection('Family contact', subtitle: 'Optional. Someone to call if there is an accident or emergency'.tr),
        TextField(
          controller: _fMobile,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          decoration: InputDecoration(labelText: 'Mobile number'.tr, prefixText: '+91 ', errorText: _err?.field('emergency_mobile')),
        ),
        if (_fMobile.text.isNotEmpty) ...[
          const SizedBox(height: 12),
          TextField(controller: _fName, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Name'.tr)),
          const SizedBox(height: 12),
          ChipChoice<String>(
            values: _relations,
            selected: _fRelation,
            label: (r) => r,
            onSelect: (r) => setState(() => _fRelation = _fRelation == r ? null : r),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _fOnScan,
            onChanged: (v) => setState(() => _fOnScan = v),
            title: Text('Show on the scan page'.tr),
            subtitle: Text('People who scan your sticker can call this number in an emergency'.tr, style: TextStyle(color: p.muted, fontSize: 13)),
          ),
        ],
        const FormSection('Photo'),
        _PhotoPicker(
          path: _photo,
          url: _removePhoto ? null : _edit?.photoUrl,
          onPick: () async {
            final hasPhoto = _photo != null || (!_removePhoto && _edit?.photoUrl != null);
            final path = await pickImage(context, allowRemove: hasPhoto, onRemove: () => setState(() {
                  _photo = null;
                  _removePhoto = true;
                }));
            if (path != null) setState(() {
              _photo = path;
              _removePhoto = false;
            });
          },
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BusyButton(label: _edit == null ? 'Add vehicle'.tr : 'Save changes'.tr, busy: _busy, onPressed: _save),
        ),
      ),
    );
  }
}

/// Nayi gaadi ka pehla step: shop wala khaali sticker scan
class _StickerStep extends StatelessWidget {
  final String? serial, error;
  final bool linked, mustScan;
  final VoidCallback onScan;
  const _StickerStep({this.serial, this.error, required this.linked, required this.mustScan, required this.onScan});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (linked) {
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(color: AppColors.go.withValues(alpha: .1), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.go.withValues(alpha: .4))),
        child: Row(children: [
          const Icon(Icons.verified_rounded, color: AppColors.go),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sticker scanned'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
              if (serial != null) Text('Serial @serial'.trParams({'serial': '$serial'}), style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          TextButton(onPressed: onScan, child: Text('Change'.tr)),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.plate, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.ink, width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.qr_code_scanner_rounded, color: AppColors.ink, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(mustScan ? 'Step 1: scan your sticker'.tr : 'Have a sticker? Scan it now'.tr,
                style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 17, fontFamily: AppTheme.display)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          mustScan
              ? 'Get a blank VehiclesBuddy sticker from a shop or distributor, then scan it here. It will be linked to this vehicle.'.tr
              : 'You can also add the vehicle now and link a sticker later.'.tr,
          style: const TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.4),
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!, style: const TextStyle(color: AppColors.stop, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onScan,
          style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: Text('Scan sticker'.tr),
        ),
      ]),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  final String? path, url;
  final VoidCallback onPick;
  const _PhotoPicker({this.path, this.url, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget? img;
    if (path != null) img = Image.file(File(path!), fit: BoxFit.cover);
    if (img == null && url != null) img = CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover);
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 160,
        decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.line)),
        clipBehavior: Clip.antiAlias,
        child: img ??
            Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.add_a_photo_rounded, color: p.muted, size: 32),
              const SizedBox(height: 8),
              Text('Add a photo of your vehicle'.tr, style: TextStyle(color: p.muted)),
            ]),
      ),
    );
  }
}
