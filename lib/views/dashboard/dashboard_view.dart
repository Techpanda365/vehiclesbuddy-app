import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../config/app_theme.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/notification_controller.dart';
import '../../controllers/vehicle_controller.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/vehicle_card.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final vehicleCtrl = Get.put(VehicleController());
    final notifCtrl = Get.put(NotificationController());
    final authCtrl = Get.find<AuthController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Vehicles',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          Obx(() => Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded),
                onPressed: () async {
                  await Get.toNamed('/notifications');
                  notifCtrl.refreshCount();
                },
              ),
              if (notifCtrl.unreadCount.value > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${notifCtrl.unreadCount.value}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          )),
          IconButton(
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () => Get.toNamed('/profile'),
          ),
          IconButton(
            icon: const Icon(Icons.logout, size: 22),
            onPressed: () => _confirmLogout(authCtrl),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await vehicleCtrl.loadVehicles(showLoader: false);
          await notifCtrl.refreshCount();
        },
        child: Obx(() {
          if (vehicleCtrl.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          if (vehicleCtrl.vehicles.isEmpty) {
            return ListView(
              children: [
                SizedBox(
                    height: MediaQuery.of(context).size.height * 0.25),
                EmptyState(
                  icon: Icons.directions_car_outlined,
                  title: 'No vehicles yet',
                  subtitle: 'Add your first vehicle to get a QR code.',
                  action: ElevatedButton.icon(
                    onPressed: () => _openAddVehicle(vehicleCtrl),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Vehicle'),
                  ),
                ),
              ],
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: vehicleCtrl.vehicles.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final v = vehicleCtrl.vehicles[i];
              return VehicleCard(
                vehicle: v,
                onTap: () => Get.toNamed('/vehicle-details', arguments: v.id),
              );
            },
          );
        }),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddVehicle(vehicleCtrl),
        icon: const Icon(Icons.add),
        label: const Text('Add Vehicle'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  /// Add Vehicle screen kholta hai. Wapas aane par (success hone par)
  /// list controller ne pehle hi refresh kar di hoti hai, bas message dikhana hai.
  Future<void> _openAddVehicle(VehicleController vehicleCtrl) async {
    final added = await Get.toNamed('/add-vehicle');
    if (added == true) {
      vehicleCtrl.showSuccess('Vehicle added successfully.');
    }
  }

  void _confirmLogout(AuthController auth) {
    Get.defaultDialog(
      title: 'Logout',
      middleText: 'Are you sure you want to logout?',
      textConfirm: 'Logout',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: Colors.red,
      onConfirm: () {
        Get.back();
        auth.logout();
      },
    );
  }
}