import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/form.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Add / edit / renew document. Form document type ke hisaab se khud banta hai (admin panel se).
/// arguments: {'doc': Doc, 'type': DocType} edit | {'vehicleId': 3, 'typeId': 2, 'renew': true}
class DocumentFormScreen extends StatefulWidget {
  const DocumentFormScreen({super.key});
  @override
  State<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _DocumentFormScreenState extends State<DocumentFormScreen> {
  Doc? _edit;
  bool _renew = false;
  int? _presetVehicle, _presetType;

  List<DocType> _types = [];
  List<Vehicle> _vehicles = [];
  DocType? _type;
  Vehicle? _vehicle;
  bool _loading = true;

  final _title = TextEditingController();
  final _number = TextEditingController();
  final _notes = TextEditingController();
  DateTime? _issue, _expiry;
  bool _reminder = true;
  final Map<String, TextEditingController> _text = {};
  final Map<String, dynamic> _values = {}; // select / date fields

  final List<String> _newFiles = [];
  final List<int> _removeIds = [];

  bool _busy = false;
  ApiException? _err;

  @override
  void initState() {
    super.initState();
    final a = Get.arguments;
    if (a is Map) {
      _edit = a['doc'] as Doc?;
      _type = a['type'] as DocType?;
      _presetVehicle = a['vehicleId'] as int?;
      _presetType = a['typeId'] as int?;
      _renew = a['renew'] == true;
    }
    final d = _edit;
    if (d != null && !_renew) {
      _title.text = d.title ?? '';
      _number.text = d.number ?? '';
      _notes.text = d.notes ?? '';
      _issue = Fmt.parse(d.issueDate);
      _expiry = Fmt.parse(d.expiryDate);
      _reminder = d.reminderEnabled;
      d.fieldValues.forEach((k, v) => _values[k] = v);
    }
    if (d != null && _renew) {
      // Renew: wahi type/vehicle/number, nayi dates
      _number.text = d.number ?? '';
      d.fieldValues.forEach((k, v) => _values[k] = v);
    }
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Future.wait([DocRepo.types(), VehicleRepo.list()]);
      final types = res[0] as List<DocType>;
      final vs = (res[1] as List<Vehicle>).where((v) => v.canEdit).toList();
      if (!mounted) return;
      setState(() {
        _types = types;
        _vehicles = vs;
        final vid = _edit?.vehicleId ?? _presetVehicle;
        _vehicle = vs.firstWhereOrNull((v) => v.id == vid) ?? (vs.length == 1 ? vs.first : null);
        final tid = _edit?.typeId ?? _presetType;
        _type = types.firstWhereOrNull((t) => t.id == tid) ?? _type;
        _loading = false;
      });
      _syncControllers();
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      toast(e.toString(), error: true);
    }
  }

  void _syncControllers() {
    for (final f in _type?.fields ?? <DocField>[]) {
      if (f.type == 'text' || f.type == 'number' || f.type == 'textarea') {
        _text.putIfAbsent(f.key, () => TextEditingController(text: _values[f.key]?.toString() ?? ''));
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _number, _notes, ..._text.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickType() async {
    final t = await pickFromSheet<DocType>(
      context,
      title: 'What are you adding?',
      items: _types,
      selected: _type,
      tile: (t) => Row(children: [
        IconTile(Icn.document(t.icon), color: hexColor(t.color) ?? AppColors.sky, size: 38),
        const SizedBox(width: 12),
        Expanded(child: Text(t.name.tr, style: const TextStyle(fontWeight: FontWeight.w600))),
        if (t.isPersonal) Pill('Personal', tone: Tone.mute, dot: false),
      ]),
    );
    if (t != null) {
      setState(() => _type = t);
      _syncControllers();
    }
  }

  Future<void> _addFiles() async {
    final max = _type?.maxFiles ?? 4;
    final existing = (_edit != null && !_renew) ? _edit!.files.where((f) => !_removeIds.contains(f.id)).length : 0;
    if (existing + _newFiles.length >= max) {
      toast('You can attach up to $max files', error: true);
      return;
    }
    final p = await pickImage(context);
    if (p != null) setState(() => _newFiles.add(p));
  }

  Future<void> _save() async {
    final t = _type;
    final errs = <String, List<String>>{};
    if (t == null) errs['document_type_id'] = ['Choose the document type'];
    if (t != null && !t.isPersonal && _vehicle == null) errs['vehicle_id'] = ['Choose the vehicle'];
    if (t != null && t.hasExpiry && t.expiryRequired && _expiry == null) errs['expiry_date'] = ['Expiry date is needed for ${t.name}'];
    for (final f in t?.fields ?? <DocField>[]) {
      final v = _text[f.key]?.text.trim() ?? _values[f.key]?.toString() ?? '';
      if (f.required && v.isEmpty) errs['field_values.${f.key}'] = ['${f.label} is required'];
    }
    if (errs.isNotEmpty) {
      setState(() => _err = ApiException('', errors: errs));
      return;
    }

    final fv = <String, dynamic>{};
    for (final f in t!.fields) {
      final v = _text.containsKey(f.key) ? _text[f.key]!.text.trim() : _values[f.key];
      fv[f.key] = v ?? '';
    }

    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final doc = await DocRepo.save(
        id: _renew ? null : _edit?.id,
        fields: {
          'document_type_id': t.id,
          'vehicle_id': t.isPersonal ? '' : _vehicle!.id,
          if (t.allowCustomTitle) 'title': _title.text.trim(),
          if (t.hasNumber) 'document_number': _number.text.trim(),
          if (t.hasIssueDate) 'issue_date': _issue == null ? '' : Fmt.apiDate(_issue!),
          if (t.hasExpiry) 'expiry_date': _expiry == null ? '' : Fmt.apiDate(_expiry!),
          'notes': _notes.text.trim(),
          'reminder_enabled': _reminder,
          if (fv.isNotEmpty) 'field_values': fv,
        },
        files: _newFiles,
        removeFileIds: _renew ? const [] : _removeIds,
      );
      AppCtrl.to.bumpData();
      if (_edit == null || _renew) {
        Get.offNamed(Routes.documentDetail, arguments: doc.id);
        toast(_renew ? 'Renewed document saved' : 'Document saved');
      } else {
        Get.back(result: true);
        toast('Document updated');
      }
    } on ApiException catch (e) {
      setState(() => _err = e);
      if (e.errors.isEmpty) toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final t = _type;
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: Text(_renew ? 'Renew document'.tr : (_edit == null ? 'Add document'.tr : 'Edit document'.tr))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
              PickerField(
                label: 'Document type'.tr,
                error: _err?.field('document_type_id'),
                value: t == null
                    ? null
                    : Row(children: [
                        Icon(Icn.document(t.icon), color: hexColor(t.color), size: 20),
                        const SizedBox(width: 8),
                        Text(t.name.tr, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                onTap: (_edit != null) ? () => toast('Document type can\'t be changed. Delete and add again if needed.') : _pickType,
              ),
              if (t != null && !t.isPersonal) ...[
                const SizedBox(height: 12),
                PickerField(
                  label: 'Vehicle'.tr,
                  error: _err?.field('vehicle_id'),
                  value: _vehicle == null
                      ? null
                      : Row(children: [NumberPlate(_vehicle!.regNumber, size: PlateSize.sm), const SizedBox(width: 10), Expanded(child: Text(_vehicle!.displayName, overflow: TextOverflow.ellipsis))]),
                  onTap: () async {
                    if (_vehicles.isEmpty) {
                      Get.toNamed(Routes.vehicleForm);
                      return;
                    }
                    final v = await pickFromSheet<Vehicle>(context,
                        title: 'Which vehicle?',
                        items: _vehicles,
                        selected: _vehicle,
                        tile: (v) => Row(children: [NumberPlate(v.regNumber, size: PlateSize.sm), const SizedBox(width: 12), Expanded(child: Text(v.displayName))]));
                    if (v != null) setState(() => _vehicle = v);
                  },
                ),
              ],
              if (t == null)
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: Text('Choose a document type to see its fields.'.tr, style: TextStyle(color: p.muted), textAlign: TextAlign.center),
                )
              else ...[
                const FormSection('Details'),
                if (t.allowCustomTitle) ...[
                  TextField(controller: _title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'Name of the document'.tr, errorText: _err?.field('title'))),
                  const SizedBox(height: 12),
                ],
                if (t.hasNumber) ...[
                  TextField(
                    controller: _number,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(labelText: t.numberLabel, errorText: _err?.field('document_number')),
                  ),
                  const SizedBox(height: 12),
                ],
                if (t.hasIssueDate || t.hasExpiry)
                  Row(children: [
                    if (t.hasIssueDate)
                      Expanded(child: DateField(label: 'Issued on'.tr, value: _issue, last: now, error: _err?.field('issue_date'), onChanged: (d) => setState(() => _issue = d))),
                    if (t.hasIssueDate && t.hasExpiry) const SizedBox(width: 10),
                    if (t.hasExpiry)
                      Expanded(
                        child: DateField(
                          label: t.expiryRequired ? 'Valid till'.tr : 'Valid till (optional)'.tr,
                          value: _expiry,
                          first: _issue ?? DateTime(2000),
                          error: _err?.field('expiry_date'),
                          onChanged: (d) => setState(() => _expiry = d),
                        ),
                      ),
                  ]),
                // Admin ke banaye custom fields
                for (final f in t.fields) ...[const SizedBox(height: 12), _dynamicField(f)],
                if (t.hasExpiry)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text('Remind me before it expires'.tr),
                      subtitle: Text('30, 7 and 1 day before'.tr, style: TextStyle(color: p.muted, fontSize: 12.5)),
                      value: _reminder,
                      onChanged: (v) => setState(() => _reminder = v),
                    ),
                  ),
                FormSection('Photos', subtitle: 'Front and back, up to @maxFiles. Only you can see them.'.trParams({'maxFiles': '${t.maxFiles}'})),
                _FilesGrid(
                  existing: (_edit != null && !_renew) ? _edit!.files.where((f) => !_removeIds.contains(f.id)).toList() : const [],
                  newFiles: _newFiles,
                  onAdd: _addFiles,
                  onRemoveExisting: (f) => setState(() => _removeIds.add(f.id)),
                  onRemoveNew: (pth) => setState(() => _newFiles.remove(pth)),
                ),
                if (_err?.field('files') != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_err!.field('files')!, style: const TextStyle(color: AppColors.stop))),
                const SizedBox(height: 12),
                TextField(controller: _notes, maxLines: 3, minLines: 2, decoration: InputDecoration(labelText: 'Notes (optional)'.tr)),
              ],
            ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BusyButton(label: _edit == null || _renew ? 'Save document'.tr : 'Save changes'.tr, busy: _busy, onPressed: _loading ? null : _save),
        ),
      ),
    );
  }

  Widget _dynamicField(DocField f) {
    final err = _err?.field('field_values.${f.key}');
    final label = f.required ? f.label : '${f.label} (optional)';
    switch (f.type) {
      case 'select':
        return DropdownButtonFormField<String>(
          initialValue: f.options.contains(_values[f.key]) ? _values[f.key] as String : null,
          decoration: InputDecoration(labelText: label, errorText: err),
          items: [for (final o in f.options) DropdownMenuItem(value: o, child: Text(o))],
          onChanged: (v) => setState(() => _values[f.key] = v),
        );
      case 'date':
        return DateField(
          label: label,
          value: Fmt.parse(_values[f.key]?.toString()),
          error: err,
          onChanged: (d) => setState(() => _values[f.key] = d == null ? null : Fmt.apiDate(d)),
        );
      case 'number':
        return TextField(
          controller: _text[f.key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          decoration: InputDecoration(labelText: label, hintText: f.placeholder, errorText: err),
        );
      case 'textarea':
        return TextField(controller: _text[f.key], maxLines: 3, minLines: 2, decoration: InputDecoration(labelText: label, hintText: f.placeholder, errorText: err));
      default:
        return TextField(
          controller: _text[f.key],
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: label, hintText: f.placeholder, errorText: err),
        );
    }
  }
}

class _FilesGrid extends StatelessWidget {
  final List<DocFile> existing;
  final List<String> newFiles;
  final VoidCallback onAdd;
  final ValueChanged<DocFile> onRemoveExisting;
  final ValueChanged<String> onRemoveNew;
  const _FilesGrid({required this.existing, required this.newFiles, required this.onAdd, required this.onRemoveExisting, required this.onRemoveNew});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget frame(Widget child, VoidCallback onRemove) => Stack(children: [
          Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: child)),
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
              ),
            ),
          ),
        ]);

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final f in existing)
          frame(
            f.isImage
                ? AuthImage(url: f.url, fit: BoxFit.cover)
                : Container(color: p.cardAlt, child: Icon(Icons.picture_as_pdf_rounded, color: p.muted, size: 32)),
            () => onRemoveExisting(f),
          ),
        for (final path in newFiles) frame(Image.file(File(path), fit: BoxFit.cover), () => onRemoveNew(path)),
        InkWell(
          onTap: onAdd,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.add_a_photo_rounded, color: p.muted),
              const SizedBox(height: 4),
              Text('Add'.tr, style: TextStyle(color: p.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ],
    );
  }
}

/// Private document image: token header ke saath
class AuthImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  const AuthImage({super.key, required this.url, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) => Image.network(
        url,
        fit: fit,
        headers: authHeaders(),
        errorBuilder: (_, __, ___) => Container(color: context.pal.cardAlt, child: Icon(Icons.broken_image_rounded, color: context.pal.muted)),
        loadingBuilder: (c, child, prog) => prog == null ? child : Container(color: c.pal.cardAlt),
      );
}
