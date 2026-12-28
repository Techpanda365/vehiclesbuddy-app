import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

class DocumentTile extends StatelessWidget {
  final Doc d;
  final bool showVehicle;
  final VoidCallback? onChanged;
  const DocumentTile(this.d, {super.key, this.showVehicle = true, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = hexColor(d.typeColor) ?? AppColors.sky;
    final statusColor = switch (d.status) {
      'expired' => AppColors.stop,
      'expiring_soon' => AppColors.warn,
      'valid' => AppColors.go,
      _ => p.muted,
    };

    return InkWell(
      onTap: () async {
        final r = await Get.toNamed(Routes.documentDetail, arguments: d.id);
        if (r == true) {
          onChanged?.call();
          AppCtrl.to.bumpData();
        }
      },
      child: Opacity(
        opacity: d.isSuperseded ? .55 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            IconTile(Icn.document(d.typeIcon), color: color, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(d.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  if (d.files.isNotEmpty) ...[const SizedBox(width: 6), Icon(Icons.attach_file_rounded, size: 15, color: p.muted)],
                ]),
                const SizedBox(height: 3),
                Text(
                  d.isSuperseded ? 'Renewed'.tr : (d.expiryDate == null ? (d.number ?? 'No expiry'.tr) : Fmt.daysLeft(d.daysLeft)),
                  style: TextStyle(color: d.isSuperseded ? p.muted : statusColor, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                if (d.addedBy != null && d.addedBy!.id != AppCtrl.to.user.value?.id)
                  Text('Added by @p0'.trParams({'p0': '${d.addedBy!.name}'}), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12)),
              ]),
            ),
            if (showVehicle && d.vehicleReg != null) ...[const SizedBox(width: 8), NumberPlate(d.vehicleReg!, size: PlateSize.sm)],
            if (!showVehicle || d.vehicleReg == null) Icon(Icons.chevron_right_rounded, color: p.muted),
          ]),
        ),
      ),
    );
  }
}
