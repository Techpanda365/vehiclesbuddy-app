import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import 'document_form_screen.dart' show AuthImage;

class DocumentDetailScreen extends StatefulWidget {
  const DocumentDetailScreen({super.key});
  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  late final int id = Get.arguments as int;
  Doc? _d;
  DocType? _t;
  Object? _error;
  bool _changed = false;
  int? _opening;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final (d, t) = await DocRepo.detail(id);
      if (mounted) setState(() {
        _d = d;
        _t = t;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _edit({bool renew = false}) async {
    final r = await Get.toNamed(Routes.documentForm, arguments: {'doc': _d, 'type': _t, 'renew': renew});
    if (r == true) {
      _changed = true;
      _load();
    }
  }

  Future<void> _delete() async {
    if (!await confirmDialog(context, title: 'Delete this document?'.tr, message: 'Its photos will be deleted too. This can\'t be undone.'.tr)) return;
    try {
      await DocRepo.remove(id);
      AppCtrl.to.bumpData();
      Get.back(result: true);
      toast('Document deleted');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  /// PDF / image: download (token ke saath) -> phone ke viewer mein kholo
  Future<void> _openFile(DocFile f) async {
    setState(() => _opening = f.id);
    try {
      final bytes = await DocRepo.fileBytes(f.url);
      final dir = await getTemporaryDirectory();
      final ext = (f.mime ?? '').contains('pdf') ? 'pdf' : ((f.name ?? '').contains('.') ? f.name!.split('.').last : 'jpg');
      final file = File('${dir.path}/doc-$id-${f.id}.$ext');
      await file.writeAsBytes(bytes);
      await OpenFilex.open(file.path);
    } on ApiException catch (e) {
      toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final p = context.pal;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Get.back(result: _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(d?.displayTitle ?? 'Document'.tr),
          actions: [
            if (d != null)
              PopupMenuButton<String>(
                onSelected: (v) => switch (v) { 'edit' => _edit(), 'renew' => _edit(renew: true), _ => _delete() },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text('Edit'.tr)),
                  if (d.expiryDate != null) PopupMenuItem(value: 'renew', child: Text('Add renewed copy'.tr)),
                  PopupMenuItem(value: 'delete', child: Text('Delete'.tr, style: TextStyle(color: AppColors.stop))),
                ],
              ),
          ],
        ),
        body: d == null
            ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                  _StatusHero(d),
                  if (d.status == 'expired' || d.status == 'expiring_soon') ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => _edit(renew: true),
                      icon: const Icon(Icons.autorenew_rounded),
                      label: Text('I\'ve renewed it'.tr),
                    ),
                  ],
                  if (d.files.isNotEmpty) ...[
                    const SectionHead('Photos'),
                    SizedBox(
                      height: 150,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: d.files.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) {
                          final f = d.files[i];
                          return GestureDetector(
                            onTap: () => f.isImage ? _viewImage(f) : _openFile(f),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: SizedBox(
                                width: 200,
                                child: Stack(fit: StackFit.expand, children: [
                                  if (f.isImage)
                                    AuthImage(url: f.url)
                                  else
                                    Container(
                                      color: p.cardAlt,
                                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                        Icon(Icons.picture_as_pdf_rounded, size: 40, color: p.muted),
                                        const SizedBox(height: 6),
                                        Text(f.name ?? 'PDF', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted)),
                                      ]),
                                    ),
                                  if (f.side != null)
                                    Positioned(left: 8, top: 8, child: Pill(Fmt.cap(f.side), tone: Tone.mute, dot: false)),
                                  if (_opening == f.id) Container(color: Colors.black38, child: const Center(child: CircularProgressIndicator())),
                                ]),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SectionHead('Details'),
                  Panel(
                    child: Column(children: [
                      InfoRow(_t?.numberLabel ?? 'Number', d.number),
                      InfoRow('Issued on', Fmt.dateStr(d.issueDate)),
                      InfoRow('Valid till', Fmt.dateStr(d.expiryDate)),
                      for (final f in _t?.fields ?? <DocField>[]) InfoRow(f.label, _fmtValue(f, d.fieldValues[f.key])),
                      if (_t == null) for (final e in d.fieldValues.entries) InfoRow(Fmt.cap(e.key.replaceAll('_', ' ')), '${e.value}'),
                      InfoRow('Reminders', d.expiryDate == null ? null : (d.reminderEnabled ? 'On' : 'Off')),
                      InfoRow('Notes', d.notes),
                    ]),
                  ),
                  if (d.vehicleReg != null) ...[
                    const SectionHead('Vehicle'),
                    Panel(
                      onTap: () => Get.toNamed(Routes.vehicleDetail, arguments: d.vehicleId),
                      child: Row(children: [
                        NumberPlate(d.vehicleReg!),
                        const SizedBox(width: 12),
                        Expanded(child: Text(d.vehicleName ?? '', overflow: TextOverflow.ellipsis)),
                        Icon(Icons.chevron_right_rounded, color: p.muted),
                      ]),
                    ),
                  ],
                ]),
              ),
      ),
    );
  }

  String? _fmtValue(DocField f, dynamic v) {
    if (v == null || '$v'.isEmpty) return null;
    if (f.type == 'date') return Fmt.dateStr('$v');
    if (f.type == 'number' && (f.label.contains('₹') || f.key.contains('amount') || f.key.contains('premium'))) {
      final n = double.tryParse('$v');
      if (n != null) return Fmt.money(n);
    }
    return '$v';
  }

  void _viewImage(DocFile f) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, actions: [
          IconButton(tooltip: 'Open in another app'.tr, icon: const Icon(Icons.open_in_new_rounded), onPressed: () => _openFile(f)),
        ]),
        body: InteractiveViewer(maxScale: 5, child: Center(child: AuthImage(url: f.url, fit: BoxFit.contain))),
      ),
    ));
  }
}

class _StatusHero extends StatelessWidget {
  final Doc d;
  const _StatusHero(this.d);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = switch (d.status) {
      'expired' => const Color(0xFFFCA5A5),
      'expiring_soon' => const Color(0xFFFCD34D),
      'valid' => const Color(0xFF86EFAC),
      _ => p.heroMuted,
    };
    final big = d.daysLeft == null ? null : (d.daysLeft! < 0 ? '${-d.daysLeft!}' : '${d.daysLeft}');
    return HeroPanel(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.typeName ?? 'Document'.tr, style: TextStyle(color: p.heroMuted, fontSize: 13)),
            const SizedBox(height: 4),
            Text(d.displayTitle, style: context.text.headlineSmall?.copyWith(color: Colors.white)),
            const SizedBox(height: 10),
            if (d.isSuperseded)
              const Pill('Renewed, kept for record', tone: Tone.mute)
            else
              docStatusPill(d.status),
          ]),
        ),
        if (big != null && !d.isSuperseded)
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(big, style: AppTheme.number(context, size: 46, color: color)),
            Text(d.daysLeft! < 0 ? 'days ago'.tr : 'days left'.tr, style: TextStyle(color: p.heroMuted, fontSize: 12.5)),
          ]),
      ]),
    );
  }
}
