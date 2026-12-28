import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/polyline.dart';
import '../../core/ride_tracker.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';
import 'rides_screen.dart';

/// Map: jagah chuno -> raasta + doori -> "Navigate" (Google Maps bolta hai) + hamari app ride record karti hai
class RideMapScreen extends StatefulWidget {
  const RideMapScreen({super.key});
  @override
  State<RideMapScreen> createState() => _RideMapScreenState();
}

class _RideMapScreenState extends State<RideMapScreen> {
  final t = RideTracker.I;
  final _q = TextEditingController();
  final _focus = FocusNode();
  GoogleMapController? _map;
  LatLng? _me;
  GeoPoint? _dest;
  RoutePlan? _plan;
  bool _planning = false;
  List<PlaceHit> _hits = const [];
  Timer? _debounce;
  String _session = _token();
  List<Vehicle> _vehicles = const [];
  Worker? _follow;

  bool get _searchOn => AppCtrl.to.config.value.mapsSearch;

  static String _token() => List.generate(24, (_) => Random.secure().nextInt(36).toRadixString(36)).join();

  @override
  void initState() {
    super.initState();
    _locate();
    VehicleRepo.list().then((v) => mounted ? setState(() => _vehicles = v) : null).catchError((_) {});
    // Ride chalu hai to camera saath chale
    _follow = ever(t.path, (List<LatLng> pts) {
      if (pts.isNotEmpty && t.recording.value) _map?.animateCamera(CameraUpdate.newLatLng(pts.last));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _follow?.dispose();
    _q.dispose();
    _focus.dispose();
    _map?.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final p = await t.currentPosition();
    if (p == null || !mounted) return;
    setState(() => _me = LatLng(p.latitude, p.longitude));
    _map?.animateCamera(CameraUpdate.newLatLngZoom(_me!, 15));
  }

  // ------------------------------------------------------------------ search

  void _onType(String v) {
    _debounce?.cancel();
    if (v.trim().length < 2) {
      setState(() => _hits = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final hits = await MapsRepo.search(v.trim(), lat: _me?.latitude, lng: _me?.longitude, session: _session);
        if (mounted) setState(() => _hits = hits);
      } catch (_) {}
    });
  }

  Future<void> _pickHit(PlaceHit h) async {
    _focus.unfocus();
    setState(() => _hits = const []);
    try {
      final g = await MapsRepo.place(h.placeId, session: _session);
      _session = _token(); // ek search session khatam
      _q.text = h.title;
      await _setDest(GeoPoint(g.lat, g.lng, g.label ?? h.title));
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _onLongPress(LatLng at) async {
    if (t.recording.value) return;
    String? name;
    try {
      final pm = await placemarkFromCoordinates(at.latitude, at.longitude).timeout(const Duration(seconds: 5));
      if (pm.isNotEmpty) name = pm.first.subLocality?.isNotEmpty == true ? pm.first.subLocality : (pm.first.name ?? pm.first.locality);
    } catch (_) {}
    _q.text = name ?? 'Dropped pin';
    await _setDest(GeoPoint(at.latitude, at.longitude, name ?? 'Dropped pin'));
  }

  bool get _bike {
    final id = t.defaultVehicleId;
    final v = _vehicles.where((x) => x.id == id).firstOrNull ?? _vehicles.firstOrNull;
    return v != null && ['bike', 'scooter'].contains(v.vehicleType);
  }

  Future<void> _setDest(GeoPoint d) async {
    setState(() {
      _dest = d;
      _plan = null;
      _planning = true;
    });
    final from = _me;
    if (from != null) {
      try {
        final plan = await MapsRepo.route(GeoPoint(from.latitude, from.longitude), d, bike: _bike);
        if (mounted) setState(() => _plan = plan);
      } catch (_) {}
    }
    if (mounted) setState(() => _planning = false);
    final pts = [if (from != null) from, LatLng(d.lat, d.lng), ...PolylineCodec.decode(_plan?.polyline)];
    final b = PolylineCodec.bounds(pts);
    if (b != null) _map?.animateCamera(CameraUpdate.newLatLngBounds(b, 70));
  }

  void _clearDest() {
    _q.clear();
    setState(() {
      _dest = null;
      _plan = null;
      _hits = const [];
    });
  }

  // ------------------------------------------------------------------ actions

  Future<int?> _askVehicle() async {
    if (_vehicles.length <= 1) return _vehicles.firstOrNull?.id;
    final current = t.defaultVehicleId ?? _vehicles.first.id;
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Which vehicle?'.tr, style: c.text.titleLarge)),
          for (final v in _vehicles)
            ListTile(
              leading: Icon(v.id == current ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: c.pal.accent),
              title: Text(v.regNumber, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(v.subtitle),
              onTap: () => Navigator.pop(c, v.id),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _start({required bool navigate}) async {
    if (!t.recording.value) {
      final vid = await _askVehicle();
      if (_vehicles.length > 1 && vid == null) return; // sheet band kar di
      final ok = await t.start(vehicleId: vid, destLabel: _dest?.label);
      if (!ok) return;
    }
    if (navigate && _dest != null) await openNavigation(_dest!, bike: _bike);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      body: Stack(children: [
        Obx(() {
          final live = t.path.toList();
          final planned = PolylineCodec.decode(_plan?.polyline);
          return GoogleMap(
            initialCameraPosition: CameraPosition(target: _me ?? const LatLng(22.7196, 75.8577), zoom: _me == null ? 5 : 15),
            onMapCreated: (c) {
              _map = c;
              if (_me != null) c.moveCamera(CameraUpdate.newLatLngZoom(_me!, 15));
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: true,
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 70, bottom: 220),
            onLongPress: _onLongPress,
            markers: {
              if (_dest != null)
                Marker(markerId: const MarkerId('dest'), position: LatLng(_dest!.lat, _dest!.lng), infoWindow: InfoWindow(title: _dest!.label)),
            },
            polylines: {
              if (planned.length > 1)
                Polyline(
                  polylineId: const PolylineId('plan'),
                  points: planned,
                  color: AppColors.sky.withValues(alpha: .8),
                  width: 6,
                  patterns: _plan!.isEstimate ? [PatternItem.dash(18), PatternItem.gap(10)] : const [],
                ),
              if (live.length > 1)
                Polyline(polylineId: const PolylineId('live'), points: live, color: AppColors.go, width: 7, startCap: Cap.roundCap, endCap: Cap.roundCap),
            },
          );
        }),

        // Upar: back + search
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(children: [
              Row(children: [
                _RoundBtn(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Get.back()),
                const SizedBox(width: 8),
                Expanded(
                  child: Material(
                    elevation: 3,
                    borderRadius: BorderRadius.circular(16),
                    color: p.card,
                    child: _searchOn
                        ? TextField(
                            controller: _q,
                            focusNode: _focus,
                            onChanged: _onType,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Where are you going?'.tr,
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _dest != null || _q.text.isNotEmpty
                                  ? IconButton(tooltip: 'Clear'.tr, icon: const Icon(Icons.close_rounded), onPressed: _clearDest)
                                  : null,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            child: Row(children: [
                              Icon(Icons.touch_app_rounded, color: p.muted, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_dest?.label ?? 'Press and hold the map to pick where you are going'.tr,
                                    style: TextStyle(color: _dest == null ? p.muted : p.text), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                              if (_dest != null) InkWell(onTap: _clearDest, child: const Icon(Icons.close_rounded, size: 20)),
                            ]),
                          ),
                  ),
                ),
              ]),
              if (_hits.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6, left: 52),
                  constraints: const BoxConstraints(maxHeight: 320),
                  decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(blurRadius: 12, color: Color(0x22000000))]),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _hits.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: p.line),
                    itemBuilder: (_, i) => ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(_hits[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: _hits[i].subtitle == null ? null : Text(_hits[i].subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _pickHit(_hits[i]),
                    ),
                  ),
                ),
            ]),
          ),
        ),

        Positioned(
          right: 14,
          bottom: 236,
          child: _RoundBtn(icon: Icons.my_location_rounded, tooltip: 'My location', onTap: _locate),
        ),

        // Neeche ka card
        Align(alignment: Alignment.bottomCenter, child: SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: _bottomCard(context)))),
      ]),
    );
  }

  Widget _bottomCard(BuildContext context) {
    final p = context.pal;
    return Obx(() {
      if (t.recording.value) {
        final e = t.elapsed.value;
        return Panel(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _Stat('${(t.distanceM.value / 1000).toStringAsFixed(2)}', 'km'),
              _Stat('${e.inMinutes}:${(e.inSeconds % 60).toString().padLeft(2, '0')}', 'time'),
              _Stat(t.speedKmh.value.toStringAsFixed(0), 'km/h'),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              if (_dest != null) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openNavigation(_dest!, bike: _bike),
                    icon: const Icon(Icons.navigation_rounded, size: 18),
                    label: Text('Directions'.tr),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => confirmEndRide(context),
                  icon: const Icon(Icons.stop_rounded),
                  label: Text('End ride'.tr),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.stop, minimumSize: const Size.fromHeight(50)),
                ),
              ),
            ]),
          ]),
        );
      }

      if (_dest == null) {
        return Panel(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Ready when you are'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              _searchOn ? 'Search a place for directions, or just start and we will record the ride.'.tr : 'Pick a place on the map for directions, or just start recording.'.tr,
              style: TextStyle(color: p.muted, fontSize: 13.5),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _start(navigate: false),
              icon: const Icon(Icons.fiber_manual_record_rounded),
              label: Text('Start ride'.tr),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ]),
        );
      }

      final plan = _plan;
      return Panel(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_dest!.label ?? 'Destination'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
          const SizedBox(height: 4),
          _planning
              ? Text('Finding the best route…'.tr, style: TextStyle(color: p.muted))
              : Text(
                  plan == null
                      ? 'Turn on location to see the route'.tr
                      : plan.isEstimate
                          ? 'About @p0 km away (straight line)'.trParams({'p0': '${plan.distanceKm.toStringAsFixed(1)}'})
                          : '@p0 km · about @minutes min@p2 with current traffic'.trParams({'p0': '${plan.distanceKm.toStringAsFixed(1)}', 'minutes': '${plan.minutes}', 'p2': '${_bike ? ' by bike' : ''}'}),
                  style: TextStyle(color: p.muted),
                ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _start(navigate: true),
            icon: const Icon(Icons.navigation_rounded),
            label: Text('Start ride and navigate'.tr),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: 6),
          TextButton(onPressed: () => _start(navigate: false), child: Text('Only record, no directions'.tr)),
        ]),
      );
    });
  }
}

/// Google Maps app mein turn-by-turn (awaaz ke saath). Na mile to browser.
Future<void> openNavigation(GeoPoint d, {bool bike = false}) async {
  final mode = bike ? 'l' : 'd';
  final native = Platform.isAndroid
      ? Uri.parse('google.navigation:q=${d.lat},${d.lng}&mode=$mode')
      : Uri.parse('comgooglemaps://?daddr=${d.lat},${d.lng}&directionsmode=driving');
  final web = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${d.lat},${d.lng}&travelmode=${bike ? 'two-wheeler' : 'driving'}');
  try {
    if (await launchUrl(native, mode: LaunchMode.externalNonBrowserApplication)) return;
  } catch (_) {}
  await launchUrl(web, mode: LaunchMode.externalApplication);
}

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: AppTheme.number(context, size: 24)),
          Text(label, style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
        ]),
      );
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _RoundBtn({required this.icon, required this.tooltip, required this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: context.pal.card,
          elevation: 3,
          shape: const CircleBorder(),
          child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: 46, height: 46, child: Icon(icon))),
        ),
      );
}
