import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

class VehiclesTab extends StatefulWidget {
  const VehiclesTab({super.key});
  @override
  State<VehiclesTab> createState() => _VehiclesTabState();
}

class _VehiclesTabState extends State<VehiclesTab> {
  List<Vehicle>? _items;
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
      final l = await VehicleRepo.list();
      if (mounted) setState(() {
        _items = l;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _add() async {
    final r = await Get.toNamed(Routes.vehicleForm);
    if (r != null) AppCtrl.to.bumpData();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: Text('My vehicles'.tr),
        actions: [
          IconButton(tooltip: 'Scan a QR sticker'.tr, onPressed: () => Get.toNamed(Routes.scan), icon: const Icon(Icons.qr_code_scanner_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: (items?.isNotEmpty ?? false)
          ? FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add_rounded), label: Text('Add vehicle'.tr))
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: items == null
            ? (_error != null ? ListView(children: [ErrorView(error: _error!, onRetry: _load)]) : const SkeletonList(count: 3, itemHeight: 150))
            : items.isEmpty
                ? ListView(children: [
                    const SizedBox(height: 40),
                    EmptyView(
                      icon: Icons.directions_car_filled_rounded,
                      title: 'No vehicles yet'.tr,
                      message: 'Add your vehicle to get its QR sticker and start tracking expenses and documents.'.tr,
                      actionLabel: 'Add vehicle'.tr,
                      onAction: _add,
                    ),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => Get.toNamed(Routes.scan),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: Text('I already have a QR sticker'.tr),
                      ),
                    ),
                  ])
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => VehicleCard(items[i]),
                  ),
      ),
    );
  }
}

class VehicleCard extends StatelessWidget {
  final Vehicle v;
  const VehicleCard(this.v, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => Get.toNamed(Routes.vehicleDetail, arguments: v.id),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NumberPlate(v.regNumber),
                const SizedBox(height: 10),
                Text(v.displayName, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(v.subtitle, style: TextStyle(color: p.muted, fontSize: 13)),
                // Family: kisne share ki / kitno ke saath share hai
                if (v.isShared || v.membersCount > 0) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(Icons.family_restroom_rounded, size: 15, color: AppColors.sky),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        v.isShared
                            ? 'Shared by @p0 · @p1'.trParams({'p0': '${v.sharedByName ?? 'family'}', 'p1': '${accessLabel(v.access)}'})
                            : 'Shared with @membersCount member@p1'.trParams({'membersCount': '${v.membersCount}', 'p1': '${v.membersCount == 1 ? '' : 's'}'}),
                        style: const TextStyle(color: AppColors.sky, fontSize: 12.5, fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ]),
                ],
              ]),
            ),
            const SizedBox(width: 12),
            _Thumb(v),
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
          child: Row(children: [
            _mini(context, 'This month', Fmt.money(v.thisMonthExpense)),
            _mini(context, 'Documents', '${v.documentsCount}'),
            const Spacer(),
            if (v.documentAlerts > 0)
              Pill('${v.documentAlerts} alert${v.documentAlerts == 1 ? '' : 's'}', tone: Tone.warn)
            else if (v.qr == null)
              const Pill('No QR', tone: Tone.stop)
            else
              const Pill('QR live', tone: Tone.go),
          ]),
        ),
      ]),
    );
  }

  Widget _mini(BuildContext context, String l, String v) => Padding(
        padding: const EdgeInsets.only(right: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.tr, style: TextStyle(color: context.pal.muted, fontSize: 11.5)),
          Text(v.tr, style: AppTheme.number(context, size: 17)),
        ]),
      );
}

class _Thumb extends StatelessWidget {
  final Vehicle v;
  const _Thumb(this.v);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 74,
        height: 74,
        color: p.cardAlt,
        child: v.photoUrl != null
            ? CachedNetworkImage(imageUrl: v.photoUrl!, fit: BoxFit.cover, errorWidget: (_, __, ___) => Icon(Icn.vehicle(v.vehicleType), color: p.muted, size: 34))
            : Icon(Icn.vehicle(v.vehicleType), color: p.muted, size: 34),
      ),
    );
  }
}
