import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../documents/documents_tab.dart';
import '../expenses/expenses_tab.dart';
import '../home/home_tab.dart';
import '../vehicles/vehicles_tab.dart';

class ShellCtrl extends GetxController {
  static ShellCtrl get to => Get.find<ShellCtrl>();
  final tab = 0.obs;
}

/// Bottom navigation: Home | Vehicles | (+) | Expenses | Documents
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});
  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  late final ShellCtrl c = Get.put(ShellCtrl());

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is int) c.tab.value = arg;
  }

  @override
  void dispose() {
    Get.delete<ShellCtrl>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Obx(() {
      final i = c.tab.value;
      return PopScope(
        canPop: i == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) c.tab.value = 0; // back dabane par pehle Home tab
        },
        child: Scaffold(
          body: IndexedStack(
            index: i == 2 ? 0 : i,
            children: const [HomeTab(), VehiclesTab(), SizedBox.shrink(), ExpensesTab(), DocumentsTab()],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
            child: NavigationBar(
              selectedIndex: i,
              onDestinationSelected: (n) {
                if (n == 2) {
                  showQuickAdd(context);
                } else {
                  c.tab.value = n;
                }
              },
              destinations: [
                NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard_rounded), label: 'Home'.tr),
                NavigationDestination(icon: Icon(Icons.directions_car_outlined), selectedIcon: Icon(Icons.directions_car_rounded), label: 'Vehicles'.tr),
                NavigationDestination(
                  icon: Container(
                    width: 52,
                    height: 40,
                    decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.add_rounded, color: p.onAccent, size: 28),
                  ),
                  label: 'Add'.tr,
                ),
                NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet_rounded), label: 'Expenses'.tr),
                NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder_rounded), label: 'Documents'.tr),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// "+" -> quick actions
Future<void> showQuickAdd(BuildContext context) {
  final p = context.pal;
  Widget item(IconData icon, String title, String sub, Color color, VoidCallback onTap) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: color.withValues(alpha: context.isDark ? .22 : .12), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: color),
        ),
        title: Text(title.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(sub.tr, style: TextStyle(color: p.muted, fontSize: 13)),
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
      );

  return showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Add something'.tr, style: context.text.titleLarge)),
        item(Icons.navigation_rounded, 'Start a ride', 'Directions and an automatic trip record', AppColors.go,
            () => Get.toNamed(Routes.rideMap)),
        item(Icons.local_gas_station_rounded, 'Fuel fill-up', 'Litres, rate and odometer for mileage', const Color(0xFFF97316),
            () => Get.toNamed(Routes.expenseForm, arguments: {'fuel': true})),
        item(Icons.receipt_long_rounded, 'Expense', 'Service, repair, parking, toll and more', AppColors.sky,
            () => Get.toNamed(Routes.expenseForm)),
        item(Icons.description_rounded, 'Document', 'RC, insurance, PUC, license', const Color(0xFF7C3AED),
            () => Get.toNamed(Routes.documentForm)),
        item(Icons.directions_car_filled_rounded, 'Vehicle', 'Scan your sticker, then add the vehicle', AppColors.go,
            () => Get.toNamed(Routes.vehicleForm)),
        item(Icons.qr_code_scanner_rounded, 'Scan a QR sticker', 'Link a sticker from a shop or distributor', AppColors.warn,
            () => Get.toNamed(Routes.scan)),
        const SizedBox(height: 8),
      ]),
    ),
  ).then((_) => AppCtrl.to.refreshUnread());
}
