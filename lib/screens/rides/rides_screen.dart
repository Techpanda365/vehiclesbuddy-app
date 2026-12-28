import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/ride_tracker.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

String fmtDuration(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m}m';
  return m > 0 ? '$m min' : '${seconds}s';
}

/// Saari rides: mahina-wise list, chalu ride, auto-detect setting
class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});
  @override
  State<RidesScreen> createState() => _RidesScreenState();
}

class _RidesScreenState extends State<RidesScreen> {
  final t = RideTracker.I;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  List<Trip>? _trips;
  Object? _error;
  Worker? _w;

  String get _monthKey => DateFormat('yyyy-MM').format(_month);

  @override
  void initState() {
    super.initState();
    _load();
    _w = ever(AppCtrl.to.dataVersion, (_) => _load());
  }

  @override
  void dispose() {
    _w?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await TripRepo.list(month: _monthKey);
      if (mounted) setState(() {
        _trips = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _shift(int months) {
    final next = DateTime(_month.year, _month.month + months);
    if (next.isAfter(DateTime.now())) return;
    setState(() {
      _month = next;
      _trips = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Rides'.tr),
        actions: [
          IconButton(
            tooltip: 'Monthly analysis'.tr,
            icon: const Icon(Icons.insights_rounded),
            onPressed: () => Get.toNamed(Routes.rideInsights, arguments: _monthKey),
          ),
          IconButton(tooltip: 'Ride settings'.tr, icon: const Icon(Icons.tune_rounded), onPressed: () => showRideSettings(context)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await t.flushPending();
          await _load();
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
          const RideNowCard(),
          Obx(() => t.pending.value == 0
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Panel(
                    onTap: t.flushPending,
                    child: Row(children: [
                      const Icon(Icons.cloud_upload_outlined),
                      const SizedBox(width: 12),
                      Expanded(child: Text('@value ride(s) waiting for internet. Tap to upload now.'.trParams({'value': '${t.pending.value}'}))),
                    ]),
                  ),
                )),
          const SizedBox(height: 18),
          Row(children: [
            IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded), tooltip: 'Previous month'.tr),
            Expanded(
              child: Text(DateFormat('MMMM yyyy').format(_month), textAlign: TextAlign.center, style: context.text.titleMedium),
            ),
            IconButton(
              onPressed: DateTime(_month.year, _month.month + 1).isAfter(DateTime.now()) ? null : () => _shift(1),
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: 'Next month'.tr,
            ),
          ]),
          if (_error != null)
            ErrorView(error: _error!, onRetry: _load)
          else if (_trips == null)
            const SkeletonList(count: 4, itemHeight: 76)
          else ...[
            _MonthSummary(_trips!),
            const SizedBox(height: 6),
            if (_trips!.isEmpty)
              EmptyView(
                icon: Icons.route_rounded,
                title: 'No rides this month'.tr,
                message: 'Tap "Start a ride" before you drive, or turn on auto-detect in ride settings.'.tr,
              )
            else
              ..._grouped(_trips!),
          ],
        ]),
      ),
    );
  }

  List<Widget> _grouped(List<Trip> trips) {
    final out = <Widget>[];
    String? day;
    for (final tr in trips) {
      final g = Fmt.dayGroup(tr.startedAt);
      if (g != day) {
        day = g;
        out.add(SectionHead(g, padding: const EdgeInsets.fromLTRB(4, 18, 4, 8)));
      }
      out.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: TripTile(tr)));
    }
    return out;
  }
}

class _MonthSummary extends StatelessWidget {
  final List<Trip> trips;
  const _MonthSummary(this.trips);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final km = trips.fold<double>(0, (a, t) => a + t.distanceKm);
    final secs = trips.fold<int>(0, (a, t) => a + t.durationS);
    Widget cell(String v, String l) => Expanded(
          child: Column(children: [
            Text(v.tr, style: AppTheme.number(context, size: 22)),
            Text(l.tr, style: TextStyle(color: p.muted, fontSize: 12.5)),
          ]),
        );
    return Panel(
      child: Row(children: [
        cell(km.toStringAsFixed(km < 100 ? 1 : 0), 'km'),
        cell('${trips.length}', trips.length == 1 ? 'ride' : 'rides'),
        cell(fmtDuration(secs), 'driving'),
      ]),
    );
  }
}

class TripTile extends StatelessWidget {
  final Trip trip;
  const TripTile(this.trip, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = trip;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => Get.toNamed(Routes.rideDetail, arguments: t.id),
      child: Row(children: [
        IconTile(
          t.isUnusual ? Icons.alt_route_rounded : Icons.route_rounded,
          color: t.isUnusual ? AppColors.warn : AppColors.sky,
          bg: (t.isUnusual ? AppColors.warn : AppColors.sky).withValues(alpha: .12),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.routeName ?? t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              '${DateFormat('h:mm a').format(t.startedAt)} · ${fmtDuration(t.durationS)}${t.vehicleReg != null ? ' · ${t.vehicleReg}' : ''}',
              style: TextStyle(color: p.muted, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (t.isUnusual || t.source == 'auto') ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                if (t.isUnusual) const Pill('Different route', tone: Tone.warn),
                if (t.source == 'auto') const Pill('Auto', tone: Tone.mute),
              ]),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(t.distanceKm.toStringAsFixed(1), style: AppTheme.number(context, size: 20)),
          Text('km', style: TextStyle(color: p.muted, fontSize: 12)),
        ]),
      ]),
    );
  }
}

/// Upar wala card: chalu ride (live) ya "Start a ride"
class RideNowCard extends StatelessWidget {
  final bool compact;
  const RideNowCard({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final t = RideTracker.I;
    final p = context.pal;
    return Obx(() {
      if (t.recording.value) {
        final e = t.elapsed.value;
        final clock = '${e.inHours > 0 ? '${e.inHours}:' : ''}${(e.inMinutes % 60).toString().padLeft(e.inHours > 0 ? 2 : 1, '0')}:${(e.inSeconds % 60).toString().padLeft(2, '0')}';
        return HeroPanel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 10, height: 10, decoration: const BoxDecoration(color: AppColors.stop, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text('Recording ride@p0'.trParams({'p0': '${t.destLabel != null ? ' to ${t.destLabel}' : ''}'}),
                  style: TextStyle(color: p.heroMuted, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text((t.distanceM.value / 1000).toStringAsFixed(2), style: AppTheme.number(context, size: 38, color: Colors.white)),
              const SizedBox(width: 6),
              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('km', style: TextStyle(color: p.heroMuted))),
              const Spacer(),
              Text(clock, style: AppTheme.number(context, size: 22, color: p.accent)),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Get.toNamed(Routes.rideMap),
                  icon: const Icon(Icons.map_rounded, size: 18),
                  label: Text('Map'.tr),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withValues(alpha: .4)), minimumSize: const Size.fromHeight(46)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => confirmEndRide(context),
                  icon: const Icon(Icons.stop_rounded),
                  label: Text('End ride'.tr),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.stop, minimumSize: const Size.fromHeight(46)),
                ),
              ),
            ]),
          ]),
        );
      }
      return Panel(
        onTap: () => Get.toNamed(Routes.rideMap),
        child: Row(children: [
          IconTile(Icons.navigation_rounded, color: p.onAccent, bg: p.accent, size: compact ? 40 : 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Start a ride'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(
                t.autoOn.value ? 'Auto-detect is on. Rides record on their own.'.tr : 'Pick a place, get directions, and we keep the record.'.tr,
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ]),
      );
    });
  }
}

Future<void> confirmEndRide(BuildContext context) async {
  final t = RideTracker.I;
  final km = t.distanceM.value / 1000;
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('End this ride?'.tr, style: c.text.titleLarge),
          const SizedBox(height: 4),
          Text('@p0 km so far.'.trParams({'p0': '${km.toStringAsFixed(1)}'}), style: TextStyle(color: c.pal.muted)),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: Text('End and save'.tr)),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(c, 'discard'),
            style: TextButton.styleFrom(foregroundColor: AppColors.stop),
            child: Text('End without saving'.tr),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: Text('Keep recording'.tr)),
        ]),
      ),
    ),
  );
  if (choice == 'save') {
    final trip = await t.stop();
    if (trip != null) Get.toNamed(Routes.rideDetail, arguments: trip.id);
  } else if (choice == 'discard') {
    await t.stop(save: false);
    toast('Ride discarded');
  }
}

/// Auto-detect + default gaadi
Future<void> showRideSettings(BuildContext context) async {
  final t = RideTracker.I;
  List<Vehicle> vehicles = const [];
  try {
    vehicles = await VehicleRepo.list();
  } catch (_) {}
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: StatefulBuilder(builder: (c, set) {
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: Text('Ride settings'.tr, style: c.text.titleLarge)),
            Obx(() => SwitchListTile(
                  value: t.autoOn.value,
                  onChanged: (v) async {
                    await t.setAuto(v);
                    set(() {});
                  },
                  title: Text('Auto-detect rides'.tr),
                  subtitle: Text(
                    'Starts recording when you drive faster than 16 km/h and saves when you park for 4 minutes. Keeps a small notification on and uses some battery.'.tr,
                  ),
                )),
            if (vehicles.isNotEmpty) ...[
              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text('Rides are for'.tr, style: TextStyle(color: c.pal.muted))),
              for (final v in vehicles)
                RadioListTile<int>(
                  value: v.id,
                  groupValue: t.defaultVehicleId ?? vehicles.first.id,
                  onChanged: (x) => set(() => t.defaultVehicleId = x),
                  title: Text(v.regNumber),
                  subtitle: Text(v.subtitle),
                ),
            ],
          ]);
        }),
      ),
    ),
  );
}
