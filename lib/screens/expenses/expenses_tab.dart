import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/form.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import 'expense_tile.dart';

/// Period filter chips
const periods = <(String, String)>[
  ('this_month', 'This month'),
  ('last_month', 'Last month'),
  ('last_3_months', '3 months'),
  ('this_year', 'This year'),
  ('all', 'All time'),
];

/// Expenses: saari gaadiyan milake (default) ya ek gaadi alag
class ExpensesTab extends StatefulWidget {
  const ExpensesTab({super.key});
  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  String _period = 'this_month';
  Vehicle? _vehicle;
  ExpenseCategory? _cat;
  List<Vehicle> _vehicles = [];

  final List<Expense> _items = [];
  double _total = 0;
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  bool _first = true;
  final _scroll = ScrollController();
  late final StreamSubscription _sub;

  @override
  void initState() {
    super.initState();
    _reload();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _more();
    });
    _sub = AppCtrl.to.dataVersion.listen((_) => _reload());
  }

  @override
  void dispose() {
    _sub.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _filters => {
        'period': _period,
        'vehicle_id': _vehicle?.id,
        'category_id': _cat?.id,
      };

  Future<void> _reload() async {
    VehicleRepo.list().then((v) {
      if (mounted) setState(() => _vehicles = v);
    }).catchError((_) {});
    _page = 1;
    _hasMore = true;
    await _fetch(reset: true);
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    _page++;
    await _fetch();
  }

  Future<void> _fetch({bool reset = false}) async {
    setState(() => _loading = true);
    try {
      final r = await ExpenseRepo.list(_filters, page: _page);
      final list = asList(r.data).map(Expense.fromJson).toList();
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(list);
        _hasMore = r.hasMore;
        _total = asDouble(r.meta['filtered_total']);
        _error = null;
        _first = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickVehicle() async {
    final all = Vehicle(id: 0, regNumber: '', displayName: 'All vehicles', vehicleType: 'car');
    final v = await pickFromSheet<Vehicle>(
      context,
      title: 'Show expenses for',
      items: [all, ..._vehicles],
      selected: _vehicle ?? all,
      tile: (v) => v.id == 0
          ? Row(children: [Icon(Icons.select_all_rounded), SizedBox(width: 12), Text('All vehicles'.tr, style: TextStyle(fontWeight: FontWeight.w700))])
          : Row(children: [NumberPlate(v.regNumber, size: PlateSize.sm), const SizedBox(width: 12), Expanded(child: Text(v.displayName))]),
    );
    if (v == null) return;
    setState(() => _vehicle = v.id == 0 ? null : v);
    _reload();
  }

  Future<void> _pickCategory() async {
    final cats = await ExpenseRepo.categories();
    if (!mounted) return;
    final any = ExpenseCategory(id: 0, name: 'All categories', slug: '');
    final c = await pickFromSheet<ExpenseCategory>(
      context,
      title: 'Category',
      items: [any, ...cats],
      selected: _cat ?? any,
      tile: (c) => Row(children: [
        Icon(c.id == 0 ? Icons.category_rounded : Icn.expense(c.icon), color: hexColor(c.color)),
        const SizedBox(width: 12),
        Text(c.name.tr, style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );
    if (c == null) return;
    setState(() => _cat = c.id == 0 ? null : c);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    // Date ke hisaab se group
    final groups = <String, List<Expense>>{};
    for (final e in _items) {
      groups.putIfAbsent(Fmt.dayGroup(e.date), () => []).add(e);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Expenses'.tr),
        actions: [
          IconButton(
            tooltip: 'Insights'.tr,
            onPressed: () => Get.toNamed(Routes.expenseStats, arguments: {'vehicle': _vehicle, 'period': _period}),
            icon: const Icon(Icons.insights_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final r = await Get.toNamed(Routes.expenseForm, arguments: {'vehicleId': _vehicle?.id});
          if (r == true) AppCtrl.to.bumpData();
        },
        icon: const Icon(Icons.add_rounded),
        label: Text('Add expense'.tr),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(controller: _scroll, slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Filters
                Row(children: [
                  Expanded(
                    child: _FilterButton(
                      icon: _vehicle == null ? Icons.select_all_rounded : Icn.vehicle(_vehicle!.vehicleType),
                      label: _vehicle == null ? 'All vehicles' : Fmt.plate(_vehicle!.regNumber),
                      onTap: _pickVehicle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterButton(
                      icon: _cat == null ? Icons.category_rounded : Icn.expense(_cat!.icon),
                      label: _cat?.name ?? 'All categories',
                      onTap: _pickCategory,
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final (k, l) in periods)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(l, style: TextStyle(color: _period == k ? (context.isDark ? p.onAccent : Colors.white) : p.text, fontWeight: FontWeight.w600)),
                          selected: _period == k,
                          onSelected: (_) {
                            setState(() => _period = k);
                            _reload();
                          },
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                // Total strip
                HeroPanel(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(periods.firstWhere((e) => e.$1 == _period).$2, style: TextStyle(color: p.heroMuted, fontSize: 13)),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(Fmt.money(_total), style: AppTheme.number(context, size: 34, color: Colors.white)),
                        ),
                      ]),
                    ),
                    TextButton.icon(
                      onPressed: () => Get.toNamed(Routes.expenseStats, arguments: {'vehicle': _vehicle, 'period': _period}),
                      style: TextButton.styleFrom(foregroundColor: p.accent),
                      icon: const Icon(Icons.pie_chart_rounded, size: 18),
                      label: Text('Breakdown'.tr),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          if (_first && _loading)
            const SliverToBoxAdapter(child: SizedBox(height: 400, child: SkeletonList(count: 5)))
          else if (_error != null && _items.isEmpty)
            SliverToBoxAdapter(child: ErrorView(error: _error!, onRetry: _reload))
          else if (_items.isEmpty)
            SliverToBoxAdapter(
              child: EmptyView(
                icon: Icons.receipt_long_rounded,
                title: 'Nothing spent here'.tr,
                message: _cat != null || _vehicle != null ? 'No expenses match these filters.'.tr : 'Log fuel, service and other costs to see where your money goes.'.tr,
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              sliver: SliverList.list(children: [
                for (final g in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                    child: Row(children: [
                      Text(g.key, style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 13)),
                      const Spacer(),
                      Text(Fmt.money(g.value.fold<double>(0, (a, e) => a + e.amount)), style: TextStyle(color: p.muted, fontSize: 13)),
                    ]),
                  ),
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (var i = 0; i < g.value.length; i++) ...[
                        if (i > 0) const Divider(indent: 70),
                        ExpenseTile(g.value[i], showVehicle: _vehicle == null),
                      ],
                    ]),
                  ),
                ],
                if (_hasMore) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _FilterButton({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: onTap,
      child: Row(children: [
        Icon(icon, size: 19, color: p.muted),
        const SizedBox(width: 8),
        Expanded(child: Text(label.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
        Icon(Icons.expand_more_rounded, size: 20, color: p.muted),
      ]),
    );
  }
}
