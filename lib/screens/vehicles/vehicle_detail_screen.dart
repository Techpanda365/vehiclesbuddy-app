import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/charts.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import '../documents/document_tile.dart';
import '../expenses/expense_tile.dart';

class VehicleDetailScreen extends StatefulWidget {
  const VehicleDetailScreen({super.key});
  @override
  State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  late final int id = Get.arguments as int;
  VehicleDetail? _d;
  Object? _error;
  late final StreamSubscription _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = AppCtrl.to.dataVersion.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await VehicleRepo.detail(id);
      if (mounted) setState(() {
        _d = d;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _go(String route, Object? args) async {
    final r = await Get.toNamed(route, arguments: args);
    if (r != null) {
      _load();
      AppCtrl.to.bumpData();
    }
  }

  Future<void> _remove() async {
    final ok = await confirmDialog(context,
        title: 'Remove this vehicle?'.tr,
        message: 'Its QR sticker will stop working. Expenses and documents stay saved. You can add the same number again later.'.tr,
        confirm: 'Remove'.tr);
    if (!ok) return;
    try {
      await VehicleRepo.remove(id);
      AppCtrl.to.bumpData();
      Get.back();
      toast('Vehicle removed');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(
        title: Text(d?.vehicle.displayName ?? 'Vehicle'.tr),
        actions: [
          if (d != null && d.vehicle.canEdit)
            PopupMenuButton<String>(
              onSelected: (v) => switch (v) {
                'edit' => _go(Routes.vehicleForm, d.vehicle),
                'family' => _go(Routes.family, null),
                _ => _remove(),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text('Edit details'.tr)),
                // Gaadi hatana / family manage sirf malik
                if (d.vehicle.isOwner) PopupMenuItem(value: 'family', child: Text('Share with family'.tr)),
                if (d.vehicle.isOwner) PopupMenuItem(value: 'remove', child: Text('Remove vehicle'.tr, style: TextStyle(color: AppColors.stop))),
              ],
            ),
        ],
      ),
      body: d == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const SkeletonList(count: 4, itemHeight: 120))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                _Header(d.vehicle),
                if (d.vehicle.isShared) ...[const SizedBox(height: 10), _SharedNote(d.vehicle)],
                const SizedBox(height: 12),
                Row(children: [
                  _Action(Icons.qr_code_2_rounded, 'QR code', () => _go(Routes.vehicleQr, {'id': d.vehicle.id, 'owner': d.vehicle.isOwner})),
                  if (d.vehicle.canEdit) ...[
                    _Action(Icons.local_gas_station_rounded, 'Fuel', () => _go(Routes.expenseForm, {'vehicleId': id, 'fuel': true})),
                    _Action(Icons.receipt_long_rounded, 'Expense', () => _go(Routes.expenseForm, {'vehicleId': id})),
                    _Action(Icons.note_add_rounded, 'Document', () => _go(Routes.documentForm, {'vehicleId': id})),
                  ],
                ]),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.1,
                  children: [
                    _Stat('This month', Fmt.money(d.thisMonthExpense)),
                    _Stat('This year', Fmt.money(d.thisYearExpense)),
                    _Stat('Mileage', d.fuel.averageMileage == null ? 'Not enough data' : '${d.fuel.averageMileage!.toStringAsFixed(1)} ${d.fuel.unit}',
                        small: d.fuel.averageMileage == null),
                    _Stat('Odometer', d.vehicle.odometer == null ? '—' : '${Fmt.number(d.vehicle.odometer!)} km'),
                  ],
                ),
                if (d.trend.any((m) => m.total > 0)) ...[
                  const SectionHead('Last 6 months'),
                  Panel(child: TrendBars(points: d.trend, height: 150)),
                ],
                if (d.vehicle.isOwner) ...[
                  SectionHead('Family', action: 'Manage', onAction: () => _go(Routes.family, null)),
                  _MembersPanel(d.members, onTap: () => _go(Routes.family, null)),
                ],
                SectionHead('Documents', action: d.vehicle.canEdit ? 'Add' : null, onAction: () => _go(Routes.documentForm, {'vehicleId': id})),
                if (d.documents.isEmpty && !d.vehicle.canEdit)
                  Panel(child: Text('No documents added yet.'.tr, style: TextStyle(color: p.muted)))
                else if (d.documents.isEmpty)
                  Panel(
                    onTap: () => _go(Routes.documentForm, {'vehicleId': id}),
                    child: Row(children: [
                      IconTile(Icons.upload_file_rounded, color: p.muted),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Add RC, insurance and PUC. We\'ll remind you before they expire.'.tr)),
                    ]),
                  )
                else
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < d.documents.length; i++) ...[
                        if (i > 0) const Divider(indent: 70),
                        DocumentTile(d.documents[i], showVehicle: false, onChanged: _load),
                      ],
                    ]),
                  ),
                SectionHead('Recent expenses', action: d.recentExpenses.isEmpty ? null : 'Total ${Fmt.compact(d.totalExpense)}'),
                if (d.recentExpenses.isEmpty && !d.vehicle.canEdit)
                  Panel(child: Text('No expenses yet.'.tr, style: TextStyle(color: p.muted)))
                else if (d.recentExpenses.isEmpty)
                  Panel(
                    onTap: () => _go(Routes.expenseForm, {'vehicleId': id}),
                    child: Row(children: [
                      IconTile(Icons.add_card_rounded, color: p.muted),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Log your first fuel fill-up or service to see where the money goes.'.tr)),
                    ]),
                  )
                else
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < d.recentExpenses.length; i++) ...[
                        if (i > 0) const Divider(indent: 70),
                        ExpenseTile(d.recentExpenses[i], showVehicle: false, onChanged: _load),
                      ],
                    ]),
                  ),
              ]),
            ),
    );
  }
}

class _Header extends StatelessWidget {
  final Vehicle v;
  const _Header(this.v);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return HeroPanel(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (v.photoUrl != null)
          AspectRatio(aspectRatio: 16 / 8, child: CachedNetworkImage(imageUrl: v.photoUrl!, fit: BoxFit.cover)),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NumberPlate(v.regNumber, size: PlateSize.lg),
            const SizedBox(height: 12),
            Text(v.subtitle, style: TextStyle(color: p.heroMuted)),
            const SizedBox(height: 10),
            Row(children: [
              Icon(v.qr != null ? Icons.verified_rounded : Icons.qr_code_rounded, size: 18, color: v.qr != null ? const Color(0xFF86EFAC) : p.heroMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  v.qr == null ? 'No active QR'.tr : 'QR live@p0 · @p1 scans'.trParams({'p0': '${v.qr!.serial != null ? ' · ${v.qr!.serial}' : ''}', 'p1': '${v.qr!.scanCount}'}),
                  style: TextStyle(color: p.heroMuted, fontSize: 13),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Action(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Panel(
          padding: const EdgeInsets.symmetric(vertical: 14),
          onTap: onTap,
          child: Column(children: [
            Icon(icon, color: context.isDark ? p.accent : AppColors.ink),
            const SizedBox(height: 6),
            Text(label.tr, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final bool small;
  const _Stat(this.label, this.value, {this.small = false});
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label.tr, style: TextStyle(color: context.pal.muted, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: small ? TextStyle(color: context.pal.muted, fontWeight: FontWeight.w600) : AppTheme.number(context, size: 22)),
          ),
        ]),
      );
}

/// Member ko: kisne share ki, kitna access
class _SharedNote extends StatelessWidget {
  final Vehicle v;
  const _SharedNote(this.v);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      child: Row(children: [
        IconTile(Icons.family_restroom_rounded, color: AppColors.sky),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Shared by @p0'.trParams({'p0': '${v.sharedByName ?? 'family'}'}), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              v.canEdit
                  ? 'You get its alerts and calls, and can add expenses and documents.'.tr
                  : 'You get its alerts and calls. Only the owner can make changes.'.tr,
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Pill(accessLabel(v.access), tone: v.canEdit ? Tone.go : Tone.mute, dot: false),
      ]),
    );
  }
}

/// Malik ko: is gaadi par kaun-kaun hai
class _MembersPanel extends StatelessWidget {
  final List<VehicleMemberLink> members;
  final VoidCallback onTap;
  const _MembersPanel(this.members, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (members.isEmpty) {
      return Panel(
        onTap: onTap,
        child: Row(children: [
          IconTile(Icons.group_add_rounded, color: p.muted),
          const SizedBox(width: 12),
          Expanded(child: Text('Share this vehicle with family. They get its alerts and calls on their own phone.'.tr)),
        ]),
      );
    }
    return Panel(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(children: [
        for (var i = 0; i < members.length; i++) ...[
          if (i > 0) const Divider(indent: 70),
          ListTile(
            leading: Avatar(initials: members[i].name.isEmpty ? '?' : members[i].name[0].toUpperCase(), size: 40),
            title: Text(members[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text([if (members[i].relation != null) members[i].relation!, if (!members[i].joined) 'Not on the app yet'].join(' · ')),
            trailing: Pill(accessLabel(members[i].access), tone: members[i].access == 'view' ? Tone.mute : Tone.go, dot: false),
          ),
        ],
      ]),
    );
  }
}
