import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import 'document_tile.dart';

class DocumentsTab extends StatefulWidget {
  const DocumentsTab({super.key});
  @override
  State<DocumentsTab> createState() => _DocumentsTabState();
}

class _DocumentsTabState extends State<DocumentsTab> {
  String _filter = 'all'; // all | expiring_soon | expired
  bool _showRenewed = false;
  List<Doc>? _docs;
  Map<String, int> _counts = {};
  Object? _error;
  late final StreamSubscription _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = AppCtrl.to.dataVersion.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await DocRepo.list({
        'status': _filter == 'all' ? null : _filter,
        'current_only': _showRenewed ? null : 1,
      });
      if (!mounted) return;
      setState(() {
        _docs = asList(r.data).map(Doc.fromJson).toList();
        _counts = asMap(r.meta['counts']).map((k, v) => MapEntry(k, asInt(v)));
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _add() async {
    final r = await Get.toNamed(Routes.documentForm);
    if (r != null) AppCtrl.to.bumpData();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final docs = _docs;

    // Group: Personal (license etc.) + har gaadi
    final groups = <String, List<Doc>>{};
    final groupPlate = <String, String?>{};
    for (final d in docs ?? <Doc>[]) {
      final key = d.vehicleId == null ? 'Personal' : (d.vehicleName ?? d.vehicleReg ?? 'Vehicle');
      groups.putIfAbsent(key, () => []).add(d);
      groupPlate[key] = d.vehicleReg;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Documents'.tr),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.tune_rounded),
            onSelected: (_) {
              setState(() => _showRenewed = !_showRenewed);
              _load();
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: 'renewed', checked: _showRenewed, child: Text('Show renewed documents'.tr)),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add_rounded), label: Text('Add document'.tr)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
          // Status tiles (filter bhi yahi)
          Row(children: [
            _StatusTile('Expired', _counts['expired'] ?? 0, AppColors.stop, _filter == 'expired', () => _setFilter('expired')),
            const SizedBox(width: 8),
            _StatusTile('Expiring soon', _counts['expiring_soon'] ?? 0, AppColors.warn, _filter == 'expiring_soon', () => _setFilter('expiring_soon')),
            const SizedBox(width: 8),
            _StatusTile('Valid', _counts['valid'] ?? 0, AppColors.go, _filter == 'all', () => _setFilter('all'), label2: 'All'),
          ]),
          if (_filter != 'all')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Text('Showing @p0'.trParams({'p0': '${_filter == 'expired' ? 'expired' : 'expiring in 30 days'}'}), style: TextStyle(color: p.muted)),
                const Spacer(),
                TextButton(onPressed: () => _setFilter('all'), child: Text('Show all'.tr)),
              ]),
            ),
          const SizedBox(height: 8),
          if (docs == null)
            (_error != null ? ErrorView(error: _error!, onRetry: _load) : const Column(children: [Skeleton(), SizedBox(height: 10), Skeleton(), SizedBox(height: 10), Skeleton()]))
          else if (docs.isEmpty)
            EmptyView(
              icon: Icons.folder_open_rounded,
              title: _filter == 'all' ? 'Keep your papers here'.tr : 'Nothing here'.tr,
              message: _filter == 'all'
                  ? 'Save RC, insurance, PUC and your driving license. We\'ll remind you before anything expires.'.tr
                  : 'No documents in this list. Good news.'.tr,
              actionLabel: _filter == 'all' ? 'Add document'.tr : null,
              onAction: _add,
            )
          else
            for (final g in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Row(children: [
                  if (groupPlate[g.key] != null)
                    NumberPlate(groupPlate[g.key]!, size: PlateSize.sm)
                  else
                    Icon(Icons.person_rounded, size: 18, color: p.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(g.key, style: TextStyle(color: p.muted, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                  Text('${g.value.length}', style: TextStyle(color: p.muted)),
                ]),
              ),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var i = 0; i < g.value.length; i++) ...[
                    if (i > 0) const Divider(indent: 70),
                    DocumentTile(g.value[i], showVehicle: false, onChanged: _load),
                  ],
                ]),
              ),
            ],
        ]),
      ),
    );
  }

  void _setFilter(String f) {
    setState(() {
      _filter = f;
      _docs = null;
    });
    _load();
  }
}

class _StatusTile extends StatelessWidget {
  final String label;
  final String? label2;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _StatusTile(this.label, this.count, this.color, this.selected, this.onTap, {this.label2});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Expanded(
      child: Panel(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        color: selected && label2 == null ? color.withValues(alpha: context.isDark ? .18 : .08) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Expanded(child: Text(label.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 12))),
          ]),
          const SizedBox(height: 4),
          Text('$count', style: AppTheme.number(context, size: 26, color: count > 0 && label2 == null ? color : p.text)),
        ]),
      ),
    );
  }
}
