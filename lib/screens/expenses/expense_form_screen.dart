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
import '../../widgets/form.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Add / edit expense.
/// arguments: {'expense': Expense} | {'vehicleId': 3, 'fuel': true}
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key});
  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  Expense? _edit;
  int? _presetVehicle;
  bool _presetFuel = false;

  List<Vehicle>? _vehicles;
  List<ExpenseCategory> _cats = [];
  Vehicle? _vehicle;
  ExpenseCategory? _cat;
  DateTime _date = DateTime.now();
  String? _payment;
  bool _fullTank = true;
  String? _receipt;
  bool _removeReceipt = false;

  final _amount = TextEditingController();
  final _litres = TextEditingController();
  final _rate = TextEditingController();
  final _odo = TextEditingController();
  final _title = TextEditingController();
  final _vendor = TextEditingController();
  final _notes = TextEditingController();

  bool _busy = false;
  ApiException? _err;

  @override
  void initState() {
    super.initState();
    final a = Get.arguments;
    if (a is Map) {
      _edit = a['expense'] as Expense?;
      _presetVehicle = a['vehicleId'] as int?;
      _presetFuel = a['fuel'] == true;
    }
    final e = _edit;
    if (e != null) {
      _amount.text = _num(e.amount);
      _litres.text = e.fuelQuantity == null ? '' : _num(e.fuelQuantity!);
      _rate.text = e.fuelPrice == null ? '' : _num(e.fuelPrice!);
      _odo.text = e.odometer?.toString() ?? '';
      _title.text = e.title ?? '';
      _vendor.text = e.vendor ?? '';
      _notes.text = e.notes ?? '';
      _date = e.date;
      _payment = e.paymentMode;
      _fullTank = e.fullTank ?? true;
    }
    _litres.addListener(_autoAmount);
    _rate.addListener(_autoAmount);
    _load();
  }

  String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// Litre x rate -> amount (sirf jab amount khaali ho ya pehle auto-fill hua tha)
  bool _amountAuto = false;
  void _autoAmount() {
    final l = double.tryParse(_litres.text), r = double.tryParse(_rate.text);
    if (l != null && r != null && (_amount.text.isEmpty || _amountAuto)) {
      _amountAuto = true;
      _amount.text = _num(l * r);
    }
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([VehicleRepo.list(), ExpenseRepo.categories()]);
      // View-only shared gaadi par kharcha nahi jud sakta
      final vs = (res[0] as List<Vehicle>).where((v) => v.canEdit).toList();
      final cs = res[1] as List<ExpenseCategory>;
      if (!mounted) return;
      setState(() {
        _vehicles = vs;
        _cats = cs;
        final vid = _edit?.vehicleId ?? _presetVehicle;
        _vehicle = vs.firstWhereOrNull((v) => v.id == vid) ?? (vs.length == 1 ? vs.first : null);
        if (_edit != null) {
          _cat = cs.firstWhereOrNull((c) => c.id == _edit!.categoryId) ?? _edit!.category;
        } else if (_presetFuel) {
          _cat = cs.firstWhereOrNull((c) => c.isFuel);
        }
      });
    } catch (e) {
      toast(e.toString(), error: true);
    }
  }

  @override
  void dispose() {
    for (final c in [_amount, _litres, _rate, _odo, _title, _vendor, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final errs = <String, List<String>>{};
    if (_vehicle == null) errs['vehicle_id'] = ['Choose a vehicle'];
    if (_cat == null) errs['category_id'] = ['Choose a category'];
    if ((double.tryParse(_amount.text) ?? 0) <= 0) errs['amount'] = ['Enter the amount'];
    if (errs.isNotEmpty) {
      setState(() => _err = ApiException('', errors: errs));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final fuel = _cat!.isFuel;
    try {
      await ExpenseRepo.save(
        id: _edit?.id,
        fields: {
          'vehicle_id': _vehicle!.id,
          'category_id': _cat!.id,
          'amount': _amount.text.trim(),
          'expense_date': Fmt.apiDate(_date),
          'title': _title.text.trim(),
          'odometer': _odo.text.trim(),
          'payment_mode': _payment ?? '',
          'vendor': _vendor.text.trim(),
          'notes': _notes.text.trim(),
          if (fuel) 'fuel_quantity': _litres.text.trim(),
          if (fuel) 'fuel_price': _rate.text.trim(),
          if (fuel) 'is_full_tank': _fullTank,
        },
        receiptPath: _receipt,
        removeReceipt: _removeReceipt,
      );
      AppCtrl.to.bumpData();
      Get.back(result: true);
      toast(_edit == null ? 'Expense added' : 'Expense updated');
    } on ApiException catch (e) {
      setState(() => _err = e);
      if (e.errors.isEmpty) toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, title: 'Delete this expense?'.tr, message: 'It will be removed from all your totals.'.tr)) return;
    try {
      await ExpenseRepo.remove(_edit!.id);
      AppCtrl.to.bumpData();
      Get.back(result: true);
      toast('Expense deleted');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _newCategory() async {
    final name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('New category'.tr),
        content: TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: InputDecoration(hintText: 'e.g. Decoration'.tr)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel'.tr)),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(minimumSize: const Size(90, 44)), child: Text('Add'.tr)),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    try {
      final cat = await ExpenseRepo.addCategory(name.text.trim());
      final cs = await ExpenseRepo.categories(refresh: true);
      setState(() {
        _cats = cs;
        _cat = cs.firstWhereOrNull((c) => c.id == cat.id) ?? cat;
      });
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final cfg = AppCtrl.to.config.value;
    final fuel = _cat?.isFuel ?? false;

    if (_vehicles != null && _vehicles!.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('Add expense'.tr)),
        body: EmptyView(
          icon: Icons.directions_car_filled_rounded,
          title: 'Add a vehicle first'.tr,
          message: 'Expenses are saved against a vehicle so you can see costs per vehicle and all together.'.tr,
          actionLabel: 'Add vehicle'.tr,
          onAction: () => Get.offNamed(Routes.vehicleForm),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_edit == null ? (fuel ? 'Fuel fill-up'.tr : 'Add expense'.tr) : 'Edit expense'.tr),
        actions: [
          if (_edit != null) IconButton(tooltip: 'Delete'.tr, onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      body: _vehicles == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
              // Amount — sabse bada
              Panel(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Amount'.tr, style: TextStyle(color: p.muted, fontSize: 13)),
                  TextField(
                    controller: _amount,
                    onChanged: (_) => _amountAuto = false,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(10)],
                    style: AppTheme.number(context, size: 40),
                    decoration: InputDecoration(
                      prefixText: '₹ ',
                      prefixStyle: AppTheme.number(context, size: 40, color: p.muted),
                      hintText: '0',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      errorText: _err?.field('amount'),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              PickerField(
                label: 'Vehicle'.tr,
                error: _err?.field('vehicle_id'),
                value: _vehicle == null
                    ? null
                    : Row(children: [NumberPlate(_vehicle!.regNumber, size: PlateSize.sm), const SizedBox(width: 10), Expanded(child: Text(_vehicle!.displayName, overflow: TextOverflow.ellipsis))]),
                onTap: () async {
                  final v = await pickFromSheet<Vehicle>(context,
                      title: 'Which vehicle?',
                      items: _vehicles!,
                      selected: _vehicle,
                      tile: (v) => Row(children: [NumberPlate(v.regNumber, size: PlateSize.sm), const SizedBox(width: 12), Expanded(child: Text(v.displayName))]));
                  if (v != null) setState(() => _vehicle = v);
                },
              ),
              FormSection('Category', subtitle: _err?.field('category_id')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in _cats) _CatChip(c, selected: _cat?.id == c.id, onTap: () => setState(() => _cat = c)),
                ActionChip(avatar: Icon(Icons.add_rounded, size: 18, color: p.muted), label: Text('New'.tr), onPressed: _newCategory),
              ]),
              if (fuel) ...[
                FormSection('Fuel', subtitle: 'Add litres and odometer at every full tank to track mileage'.tr),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _litres,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: 'Quantity'.tr, suffixText: _vehicle?.fuelType == 'cng' ? 'kg' : (_vehicle?.fuelType == 'electric' ? 'kWh'.tr : 'L')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _rate,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: 'Rate'.tr, prefixText: '₹ '),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text('Filled the tank full'.tr),
                  subtitle: Text('Needed to calculate mileage'.tr, style: TextStyle(color: p.muted, fontSize: 12.5)),
                  value: _fullTank,
                  onChanged: (v) => setState(() => _fullTank = v),
                ),
              ],
              const FormSection('Details'),
              Row(children: [
                Expanded(child: DateField(label: 'Date'.tr, value: _date, clearable: false, last: DateTime.now(), onChanged: (d) => setState(() => _date = d ?? _date))),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _odo,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(labelText: 'Odometer'.tr, suffixText: 'km', hintText: _vehicle?.odometer?.toString()),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: fuel ? 'Note (optional)'.tr : 'What was it for? (optional)'.tr, hintText: fuel ? null : 'e.g. Brake pads, 10,000 km service'.tr)),
              const SizedBox(height: 12),
              TextField(controller: _vendor, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: fuel ? 'Petrol pump (optional)'.tr : 'Shop / garage (optional)'.tr)),
              const FormSection('Paid by'),
              ChipChoice<Option>(
                values: cfg.paymentModes,
                selected: cfg.paymentModes.firstWhereOrNull((o) => o.value == _payment),
                label: (o) => o.label,
                onSelect: (o) => setState(() => _payment = _payment == o.value ? null : o.value),
              ),
              const FormSection('Bill photo'),
              _ReceiptBox(
                path: _receipt,
                url: _removeReceipt ? null : _edit?.receiptUrl,
                onTap: () async {
                  final has = _receipt != null || (!_removeReceipt && _edit?.receiptUrl != null);
                  final path = await pickImage(context, allowRemove: has, onRemove: () => setState(() {
                        _receipt = null;
                        _removeReceipt = true;
                      }));
                  if (path != null) setState(() {
                    _receipt = path;
                    _removeReceipt = false;
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(controller: _notes, maxLines: 3, minLines: 2, decoration: InputDecoration(labelText: 'Notes (optional)'.tr)),
            ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BusyButton(label: _edit == null ? 'Save expense'.tr : 'Save changes'.tr, busy: _busy, onPressed: _vehicles == null ? null : _save),
        ),
      ),
    );
  }
}

class _CatChip extends StatelessWidget {
  final ExpenseCategory c;
  final bool selected;
  final VoidCallback onTap;
  const _CatChip(this.c, {required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = hexColor(c.color) ?? p.muted;
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: context.isDark ? .3 : .15) : p.card,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? color : p.line, width: selected ? 1.6 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icn.expense(c.icon), size: 18, color: color),
          const SizedBox(width: 6),
          Text(c.name.tr, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: p.text)),
        ]),
      ),
    );
  }
}

class _ReceiptBox extends StatelessWidget {
  final String? path, url;
  final VoidCallback onTap;
  const _ReceiptBox({this.path, this.url, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final isPdf = (url ?? '').toLowerCase().endsWith('.pdf');
    Widget? img;
    if (path != null) img = Image.file(File(path!), fit: BoxFit.cover);
    if (img == null && url != null && !isPdf) img = CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: img == null ? 76 : 170,
        decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line)),
        clipBehavior: Clip.antiAlias,
        child: img ??
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(isPdf ? Icons.picture_as_pdf_rounded : Icons.receipt_rounded, color: p.muted),
              const SizedBox(width: 10),
              Text(isPdf ? 'PDF bill attached. Tap to replace'.tr : 'Add a photo of the bill'.tr, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            ]),
      ),
    );
  }
}
