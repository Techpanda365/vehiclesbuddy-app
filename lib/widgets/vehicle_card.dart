import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/vehicle_model.dart';

class VehicleCard extends StatelessWidget {
  final VehicleModel vehicle;
  final VoidCallback onTap;

  const VehicleCard({super.key, required this.vehicle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 64,
                  height: 64,
                  color: cs.primary.withOpacity(0.08),
                  child: vehicle.photoUrl != null
                      ? CachedNetworkImage(
                    imageUrl: vehicle.photoUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Icon(
                        Icons.directions_car_filled,
                        color: cs.primary,
                        size: 32),
                  )
                      : Icon(
                    _iconFor(vehicle.vehicleType),
                    color: cs.primary,
                    size: 32,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vehicle.regNumber.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      vehicle.displayName,
                      style: TextStyle(
                          color: Colors.grey.shade700, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: vehicle.activeQr != null
                            ? cs.primary.withOpacity(0.1)
                            : Colors.orange.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        vehicle.activeQr != null ? 'QR Active' : 'No QR',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: vehicle.activeQr != null
                              ? cs.primary
                              : Colors.orange.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String type) {
    switch (type.toLowerCase()) {
      case 'bike':
        return Icons.two_wheeler;
      case 'scooter':
        return Icons.electric_scooter;
      case 'car':
        return Icons.directions_car_filled;
      default:
        return Icons.commute;
    }
  }
}