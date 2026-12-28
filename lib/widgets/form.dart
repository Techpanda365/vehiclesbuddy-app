import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../app/theme/app_theme.dart';
import '../core/format.dart';

/// Form section title
class FormSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  const FormSection(this.title, {super.key, this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title.tr, style: context.text.titleMedium),
          if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: context.text.bodySmall)),
        ]),
      );
}

/// Date field — tap par calendar
class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? first, last;
  final String? error;
  final bool clearable;
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.first, this.last, this.error, this.clearable = true});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final now = DateTime.now();
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? (last != null && last!.isBefore(now) ? last! : now),
          firstDate: first ?? DateTime(1970),
          lastDate: last ?? DateTime(now.year + 30),
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          suffixIcon: value != null && clearable
              ? IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => onChanged(null), tooltip: 'Clear'.tr)
              : Icon(Icons.calendar_month_rounded, color: p.muted),
        ),
        isEmpty: value == null,
        child: Text(value == null ? '' : Fmt.date(value), style: const TextStyle(fontSize: 16)),
      ),
    );
  }
}

/// Chip row — single select
class ChipChoice<T> extends StatelessWidget {
  final List<T> values;
  final T? selected;
  final String Function(T) label;
  final IconData Function(T)? icon;
  final ValueChanged<T> onSelect;
  const ChipChoice({super.key, required this.values, required this.selected, required this.label, required this.onSelect, this.icon});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final selFg = context.isDark ? p.onAccent : Colors.white;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final v in values)
        ChoiceChip(
          selected: v == selected,
          onSelected: (_) => onSelect(v),
          avatar: icon == null ? null : Icon(icon!(v), size: 18, color: v == selected ? selFg : p.muted),
          label: Text(label(v).tr, style: TextStyle(color: v == selected ? selFg : p.text, fontWeight: FontWeight.w600)),
        ),
    ]);
  }
}

/// Camera / gallery bottom sheet. Return: file path ya null
Future<String?> pickImage(BuildContext context, {bool allowRemove = false, VoidCallback? onRemove}) async {
  final src = await showModalBottomSheet<Object>(
    context: context,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_rounded), title: Text('Take a photo'.tr), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_rounded), title: Text('Choose from gallery'.tr), onTap: () => Navigator.pop(c, ImageSource.gallery)),
          if (allowRemove)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.stop),
              title: Text('Remove photo'.tr, style: TextStyle(color: AppColors.stop)),
              onTap: () => Navigator.pop(c, 'remove'),
            ),
        ]),
      ),
    ),
  );
  if (src == 'remove') {
    onRemove?.call();
    return null;
  }
  if (src is! ImageSource) return null;
  final f = await ImagePicker().pickImage(source: src, imageQuality: 75, maxWidth: 1800);
  return f?.path;
}

/// Bottom-sheet list picker (vehicle, category...)
Future<T?> pickFromSheet<T>(BuildContext context, {required String title, required List<T> items, required Widget Function(T) tile, T? selected}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(title.tr, style: c.text.titleLarge)),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 0, 8, 16), children: [
              for (final it in items)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.pop(c, it),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: it == selected ? c.pal.accentSoft : null,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: tile(it),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    ),
  );
}

/// "Tap to select" field look (vehicle/category picker)
class PickerField extends StatelessWidget {
  final String label;
  final Widget? value;
  final VoidCallback onTap;
  final String? error;
  const PickerField({super.key, required this.label, required this.value, required this.onTap, this.error});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, errorText: error, suffixIcon: const Icon(Icons.expand_more_rounded)),
          isEmpty: value == null,
          child: value ?? const SizedBox(height: 22),
        ),
      );
}
