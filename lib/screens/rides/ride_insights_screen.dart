import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';
import 'rides_screen.dart';

/// Mahine ki ride analysis: kitna chale, kab chale, roz ke raaste, alag raaste, kharcha per km
class RideInsightsScreen extends StatefulWidget {
  const RideInsightsScreen({super.key});
  @override
  State<RideInsightsScreen> createState() => _RideInsightsScreenState();
}

class _RideInsightsScreenState extends State<RideInsightsScreen> {
  late DateTime _month = _parse(Get.arguments as String?) ?? DateTime(DateTime.now().year, DateTime.now().month);
  RideStats? _s;
  Object? _error;

  static DateTime? _parse(String? m) {
    if (m == null) return null;
    final p = m.split('-');
    return p.length == 2 ? DateTime(int.parse(p[0]), int.parse(p[1])) : null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _s = null;
      _error = null;
    });
    try {
      final s = await TripRepo.stats(DateFormat('yyyy-MM').format(_month));
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _shift(int m) {
    final n = DateTime(_month.year, _month.month + m);
    if (n.isAfter(DateTime.now())) return;
    _month = n;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Ride analysis'.tr)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        Row(children: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded), tooltip: 'Previous month'.tr),
          Expanded(child: Text(DateFormat('MMMM yyyy').format(_month), textAlign: TextAlign.center, style: context.text.titleMedium)),
          IconButton(
            onPressed: DateTime(_month.year, _month.month + 1).isAfter(DateTime.now()) ? null : () => _shift(1),
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: 'Next month'.tr,
          ),
        ]),
        if (_error is ApiException && (_error as ApiException).needsPremium)
          EmptyView(
            icon: Icons.insights_rounded,
            title: 'Ride analysis is part of Premium'.tr,
            message: 'See your monthly distance, daily routes, detours and cost per km.'.tr,
            actionLabel: 'See plans'.tr,
            onAction: () => Get.toNamed(Routes.subscription),
          )
        else if (_error != null)
          ErrorView(error: _error!, onRetry: _load)
        else if (_s == null)
          const SkeletonList(count: 4, itemHeight: 120)
        else if (_s!.totals['trips'] == 0)
          EmptyView(icon: Icons.route_rounded, title: 'No rides in this month'.tr, message: 'Record a ride and your analysis shows up here.'.tr)
        else
          ..._body(context, _s!),
      ]),
    );
  }

  List<Widget> _body(BuildContext context, RideStats s) {
    final p = context.pal;
    final t = s.totals;
    final km = asDouble(t['distance_km']);
    final prevKm = asDouble(s.previous['distance_km']);
    final delta = prevKm > 0 ? ((km - prevKm) / prevKm * 100).round() : null;
    final costKm = asDoubleN(t['cost_per_km']);

    return [
      HeroPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('You drove'.tr, style: TextStyle(color: p.heroMuted)),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(km.toStringAsFixed(km < 100 ? 1 : 0), style: AppTheme.number(context, size: 44, color: Colors.white)),
            const SizedBox(width: 6),
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('km', style: TextStyle(color: p.heroMuted, fontSize: 16))),
          ]),
          const SizedBox(height: 4),
          Text(
            delta == null
                ? '@p0 rides on @p1 days'.trParams({'p0': '${t['trips']}', 'p1': '${t['active_days']}'})
                : '@p0 than last month · @p1 rides'.trParams({'p0': '${delta >= 0 ? '$delta% more' : '${-delta}% less'}', 'p1': '${t['trips']}'}),
            style: TextStyle(color: p.heroMuted),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _Tile(Icons.timer_outlined, fmtDuration(asInt(t['drive_minutes']) * 60), 'Driving time')),
        const SizedBox(width: 10),
        Expanded(child: _Tile(Icons.speed_rounded, '${t['avg_speed_kmh']} km/h', 'Average speed')),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _Tile(Icons.alt_route_rounded, '${t['unusual_trips']}', 'Different routes', warn: asInt(t['unusual_trips']) > 0)),
        const SizedBox(width: 10),
        Expanded(
          child: _Tile(Icons.local_gas_station_rounded, costKm == null ? '—' : '${Fmt.money(costKm, exact: true)}/km',
              costKm == null ? 'Add fuel expenses' : 'Fuel cost'),
        ),
      ]),

      const SectionHead('Distance by day'),
      Panel(
        child: _Bars(
          values: s.byDay.map((d) => asDouble(d['km'])).toList(),
          labels: s.byDay.map((d) => DateTime.tryParse('${d['date']}')?.day.toString() ?? '').toList(),
          labelEvery: 5,
          unit: 'km',
        ),
      ),

      const SectionHead('When you drive'),
      Panel(
        child: _Bars(
          values: s.byHour.map((e) => e.toDouble()).toList(),
          labels: List.generate(24, (h) => h == 0 ? '12a' : h < 12 ? '${h}a' : h == 12 ? '12p' : '${h - 12}p'),
          labelEvery: 6,
          unit: 'rides',
          color: AppColors.sky,
        ),
      ),

      if (s.topRoutes.isNotEmpty) ...[
        const SectionHead('Your routes'),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final r in s.topRoutes)
              ListTile(
                leading: Icon(asBool(r['is_daily']) ? Icons.repeat_rounded : Icons.route_rounded, color: asBool(r['is_daily']) ? AppColors.go : p.muted),
                title: Text('${r['name'] ?? 'Route'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${r['trips']} rides · ~${r['avg_minutes']} min · ${r['avg_km']} km'
                  '${asInt(r['unusual']) > 0 ? ' · ${r['unusual']} took a different road' : ''}',
                ),
                trailing: asBool(r['is_daily']) ? const Pill('Daily', tone: Tone.go) : null,
              ),
          ]),
        ),
      ],

      if (s.byVehicle.length > 1) ...[
        const SectionHead('By vehicle'),
        Panel(
          child: Column(children: [
            for (final v in s.byVehicle) _VehicleShare(v, km),
          ]),
        ),
      ],

      if (s.unusual.isNotEmpty) ...[
        const SectionHead('Different from usual'),
        for (final tr in s.unusual) Padding(padding: const EdgeInsets.only(bottom: 8), child: TripTile(tr)),
      ],

      if (s.longest != null) ...[
        const SectionHead('Longest ride'),
        TripTile(s.longest!),
      ],
    ];
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String value, label;
  final bool warn;
  const _Tile(this.icon, this.value, this.label, {this.warn = false});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: warn ? AppColors.warn : p.muted, size: 22),
        const SizedBox(height: 10),
        Text(value, style: AppTheme.number(context, size: 22), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(label, style: TextStyle(color: p.muted, fontSize: 12.5)),
      ]),
    );
  }
}

class _VehicleShare extends StatelessWidget {
  final Map<String, dynamic> v;
  final double total;
  const _VehicleShare(this.v, this.total);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final km = asDouble(v['km']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${v['reg_number']}', style: const TextStyle(fontWeight: FontWeight.w600))),
          Text('@p0 km · @p1 rides'.trParams({'p0': '${km.toStringAsFixed(1)}', 'p1': '${v['trips']}'}), style: TextStyle(color: p.muted, fontSize: 13)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: total > 0 ? km / total : 0, minHeight: 8, backgroundColor: p.cardAlt, color: p.accent),
        ),
      ]),
    );
  }
}

/// Seedha bar chart (tap karke value dekho)
class _Bars extends StatefulWidget {
  final List<double> values;
  final List<String> labels;
  final int labelEvery;
  final String unit;
  final Color? color;
  const _Bars({required this.values, required this.labels, this.labelEvery = 1, required this.unit, this.color});
  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final vals = widget.values;
    final maxV = vals.fold<double>(0, math.max);
    final sel = _sel;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        sel == null
            ? 'Tap a bar to see its value'.tr
            : '${widget.labels[sel]}: ${vals[sel] % 1 == 0 ? vals[sel].toInt() : vals[sel].toStringAsFixed(1)} ${widget.unit}',
        style: TextStyle(color: p.muted, fontSize: 13),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 120,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth / math.max(1, vals.length);
          return GestureDetector(
            onTapDown: (d) => setState(() => _sel = (d.localPosition.dx / w).floor().clamp(0, vals.length - 1)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < vals.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: math.min(2, w * .15)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: maxV == 0 ? 2 : math.max(2, vals[i] / maxV * 120),
                      decoration: BoxDecoration(
                        color: (widget.color ?? p.accent).withValues(alpha: i == sel ? 1 : (vals[i] == 0 ? .2 : .75)),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                  ),
                ),
            ]),
          );
        }),
      ),
      const SizedBox(height: 6),
      Row(children: [
        for (var i = 0; i < widget.labels.length; i++)
          Expanded(
            child: Text(i % widget.labelEvery == 0 ? widget.labels[i] : '',
                maxLines: 1, overflow: TextOverflow.visible, softWrap: false, style: TextStyle(color: p.muted, fontSize: 10.5)),
          ),
      ]),
    ]);
  }
}
