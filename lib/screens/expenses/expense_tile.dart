import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';

/// Ek expense row — home, list, vehicle detail sab jagah
class ExpenseTile extends StatelessWidget {
  final Expense e;
  final bool showVehicle;
  final VoidCallback? onChanged;
  const ExpenseTile(this.e, {super.key, this.showVehicle = true, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = hexColor(e.category?.color) ?? const Color(0xFF64748B);
    final sub = <String>[
      if (e.fuelQuantity != null) '${e.fuelQuantity!.toStringAsFixed(e.fuelQuantity! % 1 == 0 ? 0 : 2)} L',
      if ((e.vendor ?? '').isNotEmpty) e.vendor!,
      if (showVehicle && e.vehicleReg != null) Fmt.plate(e.vehicleReg!),
      if (!showVehicle || e.vehicleReg == null) Fmt.dateShort(e.date),
      // Family: kisi aur member ne joda ho to naam
      if (e.addedBy != null && e.addedBy!.id != AppCtrl.to.user.value?.id) 'Added by ${e.addedBy!.name}',
    ];

    return InkWell(
      onTap: () async {
        final r = await Get.toNamed(Routes.expenseForm, arguments: {'expense': e});
        if (r == true) {
          onChanged?.call();
          AppCtrl.to.bumpData();
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withValues(alpha: context.isDark ? .22 : .13), borderRadius: BorderRadius.circular(13)),
            child: Icon(Icn.expense(e.category?.icon), color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.label.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(sub.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(Fmt.money(e.amount), style: AppTheme.number(context, size: 18)),
        ]),
      ),
    );
  }
}
