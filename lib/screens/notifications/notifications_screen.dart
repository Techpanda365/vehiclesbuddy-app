import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Notification history: QR alerts, document reminders, updates, offers
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _tabs = <(String?, String)>[
    (null, 'All'),
    ('qr_scan', 'QR alerts'),
    ('doc_expiry', 'Reminders'),
    ('system', 'Updates'),
    ('promo', 'Offers'),
  ];

  String? _type;
  final List<AppNotification> _items = [];
  int _page = 1;
  bool _hasMore = true, _loading = false, _first = true;
  Object? _error;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _reload();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _more();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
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
      final r = await NotificationRepo.list(type: _type, page: _page);
      final list = asList(r.data).map(AppNotification.fromJson).toList();
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(list);
        _hasMore = r.hasMore;
        _error = null;
        _first = false;
      });
      AppCtrl.to.unread.value = asInt(r.meta['unread_count'], AppCtrl.to.unread.value);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _readAll() async {
    try {
      await NotificationRepo.markAllRead();
      setState(() {
        for (var i = 0; i < _items.length; i++) {
          _items[i] = _items[i].copyRead();
        }
      });
      AppCtrl.to.unread.value = 0;
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _clear() async {
    if (!await confirmDialog(context, title: 'Clear notifications?'.tr, message: _type == null ? 'All notifications will be removed from this list.'.tr : 'All @p0 will be removed.'.trParams({'p0': '${_tabs.firstWhere((t) => t.$1 == _type).$2.toLowerCase()}'}), confirm: 'Clear'.tr)) return;
    try {
      await NotificationRepo.clear(type: _type);
      setState(() => _items.clear());
      AppCtrl.to.refreshUnread();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _open(int i) async {
    final n = _items[i];
    if (!n.isRead) {
      setState(() => _items[i] = n.copyRead());
      NotificationRepo.markRead(n.id).then((_) => AppCtrl.to.refreshUnread()).catchError((_) {});
    }
    if (n.type == 'qr_scan') {
      _showReport(n);
    } else if (n.type == 'doc_expiry' && n.documentId != null) {
      Get.toNamed(Routes.documentDetail, arguments: n.documentId);
    } else {
      final s = '${n.data['screen'] ?? ''}';
      if (s.startsWith('/') && s != Routes.notifications) Routes.open(s);
    }
  }

  void _showReport(AppNotification n) {
    final r = n.report;
    final contact = '${r?['reporter_contact'] ?? ''}'.trim();
    final isPhone = RegExp(r'^\+?[0-9 ]{10,14}$').hasMatch(contact);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (s) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const IconTile(Icons.qr_code_scanner_rounded, color: AppColors.stop),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r?['category'] ?? 'Someone scanned your QR'}', style: s.text.titleLarge),
                  Text(Fmt.ago(n.createdAt), style: TextStyle(color: s.pal.muted)),
                ]),
              ),
            ]),
            if (n.vehicleReg != null) ...[const SizedBox(height: 14), Align(alignment: Alignment.centerLeft, child: NumberPlate(n.vehicleReg!))],
            const SizedBox(height: 14),
            Panel(
              color: s.pal.cardAlt,
              child: Text(
                (r?['message'] ?? n.body ?? '').toString().isEmpty ? 'No message was added.'.tr : '${r?['message'] ?? n.body}',
                style: const TextStyle(fontSize: 16, height: 1.45),
              ),
            ),
            const SizedBox(height: 14),
            if (contact.isNotEmpty) ...[
              Text('They left a contact'.tr, style: TextStyle(color: s.pal.muted)),
              const SizedBox(height: 4),
              Text(contact, style: AppTheme.number(s, size: 22)),
              const SizedBox(height: 12),
              if (isPhone)
                FilledButton.icon(
                  onPressed: () => launchUrl(Uri.parse('tel:${contact.replaceAll(' ', '')}')),
                  icon: const Icon(Icons.call_rounded),
                  label: Text('Call back'.tr),
                ),
            ] else
              Text('They chose to stay anonymous.'.tr, style: TextStyle(color: s.pal.muted)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final groups = <String, List<int>>{};
    for (var i = 0; i < _items.length; i++) {
      groups.putIfAbsent(_items[i].createdAt == null ? 'Earlier' : Fmt.dayGroup(_items[i].createdAt!), () => []).add(i);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Notifications'.tr),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) => v == 'read' ? _readAll() : _clear(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'read', child: Text('Mark all as read'.tr)),
              PopupMenuItem(value: 'clear', child: Text('Clear list'.tr)),
            ],
          ),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            for (final (k, l) in _tabs)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(l, style: TextStyle(color: _type == k ? (context.isDark ? p.onAccent : Colors.white) : p.text, fontWeight: FontWeight.w600)),
                  selected: _type == k,
                  onSelected: (_) {
                    setState(() => _type = k);
                    _reload();
                  },
                ),
              ),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: _first && _loading
                ? const SkeletonList()
                : (_error != null && _items.isEmpty)
                    ? ListView(children: [ErrorView(error: _error!, onRetry: _reload)])
                    : _items.isEmpty
                        ? ListView(children: [
                            SizedBox(height: 40),
                            EmptyView(
                              icon: Icons.notifications_none_rounded,
                              title: 'All quiet'.tr,
                              message: 'When someone scans your QR or a document is about to expire, you\'ll see it here.'.tr,
                            ),
                          ])
                        : ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                            for (final g in groups.entries) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                                child: Text(g.key, style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 13)),
                              ),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(children: [
                                  for (var j = 0; j < g.value.length; j++) ...[
                                    if (j > 0) const Divider(indent: 70),
                                    _tile(g.value[j]),
                                  ],
                                ]),
                              ),
                            ],
                            if (_hasMore) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
                          ]),
          ),
        ),
      ]),
    );
  }

  Widget _tile(int i) {
    final n = _items[i];
    final p = context.pal;
    final color = switch (n.type) {
      'qr_scan' => AppColors.stop,
      'doc_expiry' => AppColors.warn,
      'promo' => const Color(0xFF7C3AED),
      _ => AppColors.sky,
    };
    return Dismissible(
      key: ValueKey('n${n.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: AppColors.stop,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) {
        setState(() => _items.removeAt(i));
        NotificationRepo.remove(n.id).then((_) => AppCtrl.to.refreshUnread()).catchError((_) {});
      },
      child: InkWell(
        onTap: () => _open(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(Icn.notification(n.type), color: color, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(n.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800, fontSize: 15)),
                  ),
                  if (!n.isRead) Container(margin: const EdgeInsets.only(left: 8, top: 6), width: 9, height: 9, decoration: const BoxDecoration(color: AppColors.stop, shape: BoxShape.circle)),
                ]),
                if ((n.body ?? '').isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(n.body!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.35)),
                ],
                const SizedBox(height: 5),
                Text(Fmt.ago(n.createdAt), style: TextStyle(color: p.muted, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
