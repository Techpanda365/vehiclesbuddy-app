import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../controllers/notification_controller.dart';
import '../../models/notification_model.dart';
import '../../widgets/empty_state.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final ctrl = Get.put(NotificationController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ctrl.loadNotifications();
      ctrl.refreshCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Obx(() {
        if (ctrl.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (ctrl.items.isEmpty) {
          return const EmptyState(
            icon: Icons.notifications_none_rounded,
            title: 'No notifications',
            subtitle: 'You are all caught up!',
          );
        }
        return RefreshIndicator(
          onRefresh: ctrl.loadNotifications,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: ctrl.items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final n = ctrl.items[i];
              return _NotificationCard(
                notification: n,
                onTap: () => ctrl.markRead(n),
              );
            },
          ),
        );
      }),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const _NotificationCard({
    required this.notification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = notification;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------- Top row: icon + title + time ----------
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: n.isRead
                        ? Colors.grey.shade200
                        : cs.primary.withOpacity(0.15),
                    child: Icon(
                      n.isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                      size: 20,
                      color: n.isRead ? Colors.grey.shade600 : cs.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n.title,
                          style: TextStyle(
                            fontWeight:
                            n.isRead ? FontWeight.w500 : FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        if (n.createdAt != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('dd MMM yyyy, hh:mm a')
                                .format(n.createdAt!),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!n.isRead)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // ---------- Row: Status + Category ----------
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (n.status != null && n.status!.isNotEmpty)
                    _InfoChip(
                      icon: Icons.info_outline,
                      label: n.status!,
                      color: _statusColor(n.status!),
                    ),
                  if (n.category != null && n.category!.isNotEmpty)
                    _InfoChip(
                      icon: Icons.category_outlined,
                      label: n.category!,
                      color: Colors.purple.shade600,
                    ),
                ],
              ),

              // ---------- Vehicle ----------
              if (n.vehicleDisplay != null) ...[
                const SizedBox(height: 12),
                _InfoRow(
                  icon: Icons.directions_car_filled,
                  label: 'Vehicle',
                  value: n.vehicleDisplay!,
                  valueColor: cs.primary,
                  bold: true,
                ),
              ],

              // ---------- Reporter Contact ----------
              if (n.hasContact) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person_outline,
                              size: 16, color: Colors.grey.shade700),
                          const SizedBox(width: 6),
                          Text(
                            'Reporter Contact',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (n.contactMobile != null &&
                          n.contactMobile!.isNotEmpty)
                        _ContactLine(
                          icon: Icons.phone,
                          value: n.contactMobile!,
                          color: Colors.green.shade700,
                        ),
                      if (n.contactEmail != null &&
                          n.contactEmail!.isNotEmpty) ...[
                        if (n.contactMobile != null &&
                            n.contactMobile!.isNotEmpty)
                          const SizedBox(height: 8),
                        _ContactLine(
                          icon: Icons.email_outlined,
                          value: n.contactEmail!,
                          color: Colors.blue.shade700,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
      case 'open':
      case 'new':
        return Colors.orange.shade700;
      case 'in_progress':
      case 'processing':
      case 'in progress':
        return Colors.blue.shade700;
      case 'resolved':
      case 'closed':
      case 'completed':
      case 'done':
        return Colors.green.shade700;
      case 'rejected':
      case 'cancelled':
      case 'failed':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade700;
    }
  }
}

// ---------------------------------------------------------
// Small reusable widgets
// ---------------------------------------------------------

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 10),
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: valueColor ?? Colors.black87,
              fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _ContactLine extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color color;

  const _ContactLine({
    required this.icon,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade800,
            ),
          ),
        ),
      ],
    );
  }
}