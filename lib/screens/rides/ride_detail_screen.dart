import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';

import '../../app/app_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/polyline.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import 'rides_screen.dart';

/// Ek ride: map par raasta, roz wala raasta (alag gaya ho to), stats, note
class RideDetailScreen extends StatefulWidget {
  const RideDetailScreen({super.key});
  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  final int id = Get.arguments as int;
  Trip? _trip;
  Object? _error;
  GoogleMapController? _map;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final tr = await TripRepo.detail(id);
      if (mounted) setState(() => _trip = tr);
      _fit();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _fit() {
    final pts = [...PolylineCodec.decode(_trip?.polyline), ...PolylineCodec.decode(_trip?.usualPolyline)];
    final b = PolylineCodec.bounds(pts);
    if (b != null) Future.delayed(const Duration(milliseconds: 300), () => _map?.animateCamera(CameraUpdate.newLatLngBounds(b, 48)));
  }

  Future<void> _rename() async {
    final tr = _trip!;
    if (tr.routeId == null) return;
    final c = TextEditingController(text: tr.routeName?.contains('→') == true ? '' : tr.routeName);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Name this route'.tr),
        content: TextField(controller: c, autofocus: true, maxLength: 80, decoration: InputDecoration(hintText: 'e.g. Office, School, Gym'.tr)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text('Cancel'.tr)),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text('Save'.tr)),
        ],
      ),
    );
    if (name == null) return;
    try {
      await TripRepo.renameRoute(tr.routeId!, name.isEmpty ? null : name);
      toast('Route renamed');
      _load();
      AppCtrl.to.bumpData();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _note() async {
    final c = TextEditingController(text: _trip!.note);
    final note = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Add a note'.tr),
        content: TextField(controller: c, autofocus: true, maxLength: 255, maxLines: 3, decoration: InputDecoration(hintText: 'e.g. Picked up parcel on the way'.tr)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text('Cancel'.tr)),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text('Save'.tr)),
        ],
      ),
    );
    if (note == null) return;
    try {
      final tr = await TripRepo.update(id, {'note': note.isEmpty ? null : note});
      setState(() => _trip = tr);
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, title: 'Delete this ride?'.tr, message: 'Its route and numbers are removed from your reports.'.tr, confirm: 'Delete'.tr, danger: true)) return;
    try {
      await TripRepo.remove(id);
      AppCtrl.to.bumpData();
      Get.back();
      toast('Ride deleted');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = _trip;
    return Scaffold(
      appBar: AppBar(
        title: Text('Ride'.tr),
        actions: [
          if (tr != null) IconButton(tooltip: 'Delete ride'.tr, icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
        ],
      ),
      body: _error != null
          ? ErrorView(error: _error!, onRetry: _load)
          : tr == null
              ? const SkeletonList(count: 3, itemHeight: 120)
              : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(height: 300, child: _mapView(tr)),
                  ),
                  if (tr.isUnusual) ...[
                    const SizedBox(height: 12),
                    Panel(
                      color: context.pal.warnSoft,
                      child: Row(children: [
                        const Icon(Icons.alt_route_rounded, color: AppColors.warn),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'You took a different road than usual@p0. The grey dashed line is your usual route.'.trParams({
                              'p0': tr.overlapPct != null ? ' (only @pct% matched)'.trParams({'pct': '${tr.overlapPct}'}) : '',
                            }),
                          ),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(tr.routeName ?? tr.title, style: context.text.headlineSmall),
                  const SizedBox(height: 2),
                  Text(
                    '${DateFormat('EEE, d MMM · h:mm a').format(tr.startedAt)} – ${DateFormat('h:mm a').format(tr.endedAt)}',
                    style: TextStyle(color: context.pal.muted),
                  ),
                  if (tr.destLabel != null) Text('Heading to @destLabel'.trParams({'destLabel': '${tr.destLabel}'}), style: TextStyle(color: context.pal.muted)),
                  const SizedBox(height: 14),
                  Panel(
                    child: Column(children: [
                      Row(children: [
                        _Kpi(tr.distanceKm.toStringAsFixed(1), 'km'),
                        _Kpi(fmtDuration(tr.durationS), 'total time'),
                        _Kpi(fmtDuration(tr.movingS), 'moving'),
                      ]),
                      const SizedBox(height: 14),
                      Row(children: [
                        _Kpi('${tr.avgSpeed}', 'avg km/h'),
                        _Kpi('${tr.maxSpeed}', 'top km/h'),
                        _Kpi(tr.source == 'auto' ? 'Auto' : 'Manual', 'recorded'),
                      ]),
                    ]),
                  ),
                  const SectionHead('Details'),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      if (tr.vehicleReg != null)
                        ListTile(leading: const Icon(Icons.directions_car_rounded), title: Text('Vehicle'.tr), trailing: NumberPlate(tr.vehicleReg!, size: PlateSize.sm)),
                      if (tr.routeId != null)
                        ListTile(
                          leading: const Icon(Icons.route_rounded),
                          title: Text(tr.routeIsDaily ? 'Daily route'.tr : 'Route'.tr),
                          subtitle: Text(tr.routeName ?? ''),
                          trailing: Text('Rename'.tr),
                          onTap: _rename,
                        ),
                      ListTile(
                        leading: const Icon(Icons.sticky_note_2_outlined),
                        title: Text(tr.note ?? 'Add a note'.tr),
                        trailing: const Icon(Icons.edit_outlined, size: 20),
                        onTap: _note,
                      ),
                    ]),
                  ),
                ]),
    );
  }

  Widget _mapView(Trip tr) {
    final path = PolylineCodec.decode(tr.polyline);
    final usual = PolylineCodec.decode(tr.usualPolyline);
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: path.isNotEmpty ? path.first : const LatLng(22.72, 75.86), zoom: 13),
      onMapCreated: (c) {
        _map = c;
        _fit();
      },
      zoomControlsEnabled: false,
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      polylines: {
        if (usual.length > 1)
          Polyline(polylineId: const PolylineId('usual'), points: usual, color: Colors.grey, width: 5, patterns: [PatternItem.dash(16), PatternItem.gap(10)]),
        if (path.length > 1)
          Polyline(
            polylineId: const PolylineId('ride'),
            points: path,
            color: tr.isUnusual ? AppColors.warn : AppColors.sky,
            width: 6,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
      },
      markers: {
        if (path.isNotEmpty)
          Marker(
            markerId: const MarkerId('start'),
            position: path.first,
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            infoWindow: InfoWindow(title: tr.start.label ?? 'Start'.tr),
          ),
        if (path.length > 1)
          Marker(markerId: const MarkerId('end'), position: path.last, infoWindow: InfoWindow(title: tr.end.label ?? 'End'.tr)),
      },
    );
  }
}

class _Kpi extends StatelessWidget {
  final String value, label;
  const _Kpi(this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: AppTheme.number(context, size: 22)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
        ]),
      );
}
