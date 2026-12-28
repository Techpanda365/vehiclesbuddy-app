import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/charts.dart';
import '../../widgets/form.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import 'expenses_tab.dart' show periods;

/// Insights: category donut, month bars, vehicle split, fuel & mileage
class ExpenseStatsScreen extends StatefulWidget {
  const ExpenseStatsScreen({super.key});
  @override
  State<ExpenseStatsScreen> createState() => _ExpenseStatsScreenState();
}

class _ExpenseStatsScreenState extends State<ExpenseStatsScreen> {
  String _period = 'last_6_months';
  Vehicle? _vehicle;
  List<Vehicle> _vehicles = [];
  ExpenseSummary? _s;
  Object? _error;
  bool _loading = true;

  static const _statPeriods = <(String, String)>[
    ('this_month', 'This month'),
    ('last_3_months', '3 months'),
    ('last_6_months', '6 months'),
    ('this_year', 'This year'),
    ('last_12_months', '12 months'),
    ('all', 'All time'),
  ];

  @override
  void initState() {
    super.initState();
    final a = Get.arguments;
    if (a is Map) {
      _vehicle = a['vehicle'] as Vehicle?;
      final p = a['period'] as String?;
      if (p != null && _statPeriods.any((e) => e.$1 == p)) _period = p;
    }
    VehicleRepo.list().then((v) {
      if (mounted) setState(() => _vehicles = v);
    }).catchError((_) {});
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final s = await ExpenseRepo.summary({'period': _period, 'vehicle_id': _vehicle?.id});
      if (mounted) setState(() {
        _s = s;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = _s;
    final label = _statPeriods.firstWhere((e) => e.$1 == _period, orElse: () => periods.first).$2;

    return Scaffold(
      appBar: AppBar(title: Text('Insights'.tr)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
          PickerField(
            label: 'Vehicle'.tr,
            value: Row(children: [
              if (_vehicle == null) ...[const Icon(Icons.select_all_rounded, size: 20), const SizedBox(width: 8), Text('All vehicles together'.tr)]
              else ...[NumberPlate(_vehicle!.regNumber, size: PlateSize.sm), const SizedBox(width: 10), Expanded(child: Text(_vehicle!.displayName, overflow: TextOverflow.ellipsis))],
            ]),
            onTap: () async {
              final all = Vehicle(id: 0, regNumber: '', displayName: 'All vehicles', vehicleType: 'car');
              final v = await pickFromSheet<Vehicle>(context,
                  title: 'Show insights for',
                  items: [all, ..._vehicles],
                  tile: (v) => v.id == 0
                      ? Row(children: [Icon(Icons.select_all_rounded), SizedBox(width: 12), Text('All vehicles together'.tr, style: TextStyle(fontWeight: FontWeight.w700))])
                      : Row(children: [NumberPlate(v.regNumber, size: PlateSize.sm), const SizedBox(width: 12), Expanded(child: Text(v.displayName))]));
              if (v == null) return;
              setState(() => _vehicle = v.id == 0 ? null : v);
              _load();
            },
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (k, l) in _statPeriods)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l.tr, style: TextStyle(color: _period == k ? (context.isDark ? p.onAccent : Colors.white) : p.text, fontWeight: FontWeight.w600)),
                    selected: _period == k,
                    onSelected: (_) {
                      setState(() => _period = k);
                      _load();
                    },
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          if (s == null)
            (_error is ApiException && (_error as ApiException).needsPremium
                ? EmptyView(
                    icon: Icons.insights_rounded,
                    title: 'Reports are part of Premium'.tr,
                    message: 'See where your money goes, by category, month and vehicle.'.tr,
                    actionLabel: 'See plans'.tr,
                    onAction: () => Get.toNamed(Routes.subscription),
                  )
                : _error != null ? ErrorView(error: _error!, onRetry: _load) : const Column(children: [Skeleton(height: 150), SizedBox(height: 12), Skeleton(height: 220)]))
          else
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _loading ? .5 : 1,
              child: s.count == 0
                  ? EmptyView(icon: Icons.insights_rounded, title: 'No expenses in this period'.tr, message: 'Try a longer period or another vehicle.'.tr)
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      HeroPanel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Total, @label'.trParams({'label': '$label'}), style: TextStyle(color: p.heroMuted, fontSize: 13)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(Fmt.money(s.total), style: AppTheme.number(context, size: 42, color: Colors.white)),
                          ),
                          const SizedBox(height: 14),
                          Row(children: [
                            _heroStat(context, 'Per month', Fmt.compact(s.avgPerMonth)),
                            _heroStat(context, 'Entries', '${s.count}'),
                            _heroStat(context, 'Per entry', Fmt.compact(s.avgPerEntry)),
                          ]),
                        ]),
                      ),
                      const SectionHead('By category'),
                      Panel(
                        child: Column(children: [
                          Center(child: DonutChart(slices: s.byCategory, size: 200)),
                          const SizedBox(height: 16),
                          SliceLegend(slices: s.byCategory, max: 8),
                        ]),
                      ),
                      if (s.byMonth.length > 1) ...[
                        const SectionHead('Month by month'),
                        Panel(child: TrendBars(points: s.byMonth.length > 12 ? s.byMonth.sublist(s.byMonth.length - 12) : s.byMonth, height: 170)),
                      ],
                      if (s.byVehicle.length > 1) ...[
                        const SectionHead('By vehicle'),
                        Panel(
                          child: Column(children: [
                            for (var i = 0; i < s.byVehicle.length; i++)
                              ShareBar(
                                label: s.byVehicle[i].name,
                                value: s.byVehicle[i].total,
                                percent: s.byVehicle[i].percent,
                                color: i == 0 ? (context.isDark ? p.accent : AppColors.ink) : AppColors.sky,
                                leading: NumberPlate(s.byVehicle[i].reg, size: PlateSize.sm),
                              ),
                          ]),
                        ),
                      ],
                      if (s.fuel.fillCount > 0) ...[
                        const SectionHead('Fuel'),
                        _FuelCard(s.fuel, perVehicle: _vehicle != null),
                      ],
                    ]),
            ),
        ]),
      ),
    );
  }

  Widget _heroStat(BuildContext context, String l, String v) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.tr, style: TextStyle(color: context.pal.heroMuted, fontSize: 12)),
          Text(v.tr, style: AppTheme.number(context, size: 19, color: Colors.white)),
        ]),
      );
}

class _FuelCard extends StatelessWidget {
  final FuelStats f;
  final bool perVehicle;
  const _FuelCard(this.f, {required this.perVehicle});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget cell(String l, String v, {String? sub}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.tr, style: TextStyle(color: p.muted, fontSize: 12)),
              const SizedBox(height: 2),
              Text(v.tr, style: AppTheme.number(context, size: 22)),
              if (sub != null) Text(sub, style: TextStyle(color: p.muted, fontSize: 11.5)),
            ]),
          ),
        );

    return Panel(
      child: Column(children: [
        Row(children: [
          cell('Average mileage', f.averageMileage == null ? '—' : f.averageMileage!.toStringAsFixed(1), sub: f.averageMileage == null ? 'Needs 2 full-tank fills' : f.unit),
          cell('Last fill-up', f.lastMileage == null ? '—' : f.lastMileage!.toStringAsFixed(1), sub: f.lastMileage == null ? null : f.unit),
        ]),
        const Divider(),
        Row(children: [
          cell('Fuel bought', '${f.totalQuantity.toStringAsFixed(0)} L', sub: '${f.fillCount} fill-ups'),
          cell('Average rate', f.averagePrice == null ? '—' : Fmt.money(f.averagePrice!, exact: true), sub: 'per litre'),
        ]),
        if (!perVehicle && f.averageMileage != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Mileage here mixes all vehicles. Pick one vehicle for its own figure.'.tr, style: TextStyle(color: p.muted, fontSize: 12)),
          ),
      ]),
    );
  }
}
