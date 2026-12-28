import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import '../subscription/subscription_screen.dart';

/// Family sharing
/// - Master: members jodo (mobile number se), unhe gaadiyan do (Full / View only)
/// - Member: "Shared with me" mein dikhta hai kisne kya share kiya; chahe to family chhod sakta hai
/// Limits plan se aati hain (Admin > Plans): kitne members, ek gaadi par kitne
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  FamilyData? _d;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await FamilyRepo.load();
      if (mounted) setState(() {
        _d = d;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _changed() {
    _load();
    AppCtrl.to.bumpData(); // gaadiyon ki list / home bhi taaza
  }

  Future<void> _add() async {
    final d = _d;
    if (d == null) return;
    if (!d.enabled) {
      await showPaywall('Share your vehicles with family. They get alerts and calls for those vehicles on their own phone.', feature: 'family');
      return;
    }
    if (!d.canAdd) {
      await showPaywall('Your plan allows ${d.maxMembers} family member${d.maxMembers == 1 ? '' : 's'}. Upgrade to add more.', feature: 'max_members');
      return;
    }
    final r = await _MemberSheet.open(context, data: d);
    if (r == true) _changed();
  }

  Future<void> _open(FamilyMember m) async {
    final d = _d;
    if (d == null) return;
    final r = await _MemberSheet.open(context, data: d, member: m);
    if (r == true) _changed();
  }

  Future<void> _leave(SharedWithMe s) async {
    final ok = await confirmDialog(context,
        title: 'Leave @ownerName\'s family?'.trParams({'ownerName': '${s.ownerName}'}),
        message: 'Their vehicles will be removed from your app and you will stop getting their alerts and calls. They can add you again later.'.tr,
        confirm: 'Leave'.tr);
    if (!ok) return;
    try {
      await FamilyRepo.leave(s.memberId);
      toast('You left the family');
      _changed();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text('Family'.tr)),
      floatingActionButton: d != null && d.enabled
          ? FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.person_add_alt_1_rounded), label: Text('Add member'.tr))
          : null,
      body: d == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const SkeletonList(count: 3, itemHeight: 96))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
                if (d.sharedWithMe.isNotEmpty) ...[
                  const SectionHead('Shared with me', padding: EdgeInsets.fromLTRB(4, 8, 4, 10)),
                  for (final s in d.sharedWithMe) Padding(padding: const EdgeInsets.only(bottom: 10), child: _SharedWithMeCard(s, onLeave: () => _leave(s))),
                ],
                SectionHead('My family', padding: EdgeInsets.fromLTRB(4, d.sharedWithMe.isEmpty ? 8 : 24, 4, 10)),
                if (!d.enabled)
                  _Upsell(onTap: _add)
                else ...[
                  _LimitsCard(d),
                  const SizedBox(height: 12),
                  if (d.members.isEmpty)
                    Panel(
                      onTap: _add,
                      child: Row(children: [
                        IconTile(Icons.group_add_rounded, color: context.pal.muted),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Add a family member by their mobile number. When they log in with that number, the vehicles you share show up in their app.'.tr),
                        ),
                      ]),
                    )
                  else
                    for (final m in d.members) Padding(padding: const EdgeInsets.only(bottom: 10), child: _MemberCard(m, onTap: () => _open(m))),
                ],
              ]),
            ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Upsell extends StatelessWidget {
  final VoidCallback onTap;
  const _Upsell({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(Icons.family_restroom_rounded, color: p.onAccent, bg: p.accent, size: 48),
        const SizedBox(height: 12),
        Text('Share vehicles with your family'.tr, style: context.text.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Add your family by mobile number. Each one sees the vehicles you give them, gets scan alerts and calls, and can add fuel and documents.'.tr,
          style: TextStyle(color: p.muted, height: 1.35),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: () => Get.toNamed(Routes.subscription), child: Text('See family plans'.tr)),
      ]),
    );
  }
}

class _LimitsCard extends StatelessWidget {
  final FamilyData d;
  const _LimitsCard(this.d);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final total = d.maxMembers == 0 ? null : d.maxMembers;
    return Panel(
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(total == null ? '@usedMembers members'.trParams({'usedMembers': '${d.usedMembers}'}) : '@usedMembers of @total members'.trParams({'usedMembers': '${d.usedMembers}', 'total': '$total'}),
                style: AppTheme.number(context, size: 22)),
            const SizedBox(height: 2),
            Text(
              d.maxPerVehicle == 0 ? 'Each vehicle can be shared with everyone'.tr : 'Each vehicle can be shared with @maxPerVehicle member@p1'.trParams({'maxPerVehicle': '${d.maxPerVehicle}', 'p1': '${d.maxPerVehicle == 1 ? '' : 's'}'}),
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
          ]),
        ),
        if (total != null)
          SizedBox(
            width: 46,
            height: 46,
            child: CircularProgressIndicator(
              value: (d.usedMembers / total).clamp(0, 1).toDouble(),
              strokeWidth: 5,
              backgroundColor: p.cardAlt,
              color: d.usedMembers >= total ? AppColors.warn : p.accent,
            ),
          ),
      ]),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final FamilyMember m;
  final VoidCallback onTap;
  const _MemberCard(this.m, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(initials: m.initials, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              Text([if (m.relation != null) m.relation!, '+91 ${m.mobile}'].join(' · '), style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          if (m.paused)
            const Pill('Paused', tone: Tone.warn)
          else if (!m.joined)
            const Pill('Not on app yet', tone: Tone.mute)
          else
            const Pill('Active', tone: Tone.go),
        ]),
        const SizedBox(height: 10),
        if (m.vehicles.isEmpty)
          Text('No vehicle shared yet. Tap to choose.'.tr, style: TextStyle(color: p.muted, fontSize: 13))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final v in m.vehicles)
              Row(mainAxisSize: MainAxisSize.min, children: [
                NumberPlate(v.regNumber, size: PlateSize.sm),
                const SizedBox(width: 4),
                Icon(v.access == 'view' ? Icons.visibility_rounded : Icons.edit_rounded, size: 14, color: p.muted),
              ]),
          ]),
        if (m.paused) ...[
          const SizedBox(height: 8),
          Text('Your plan has fewer member slots now, so this member can\'t see your vehicles. Upgrade or remove someone.'.tr,
              style: TextStyle(color: AppColors.warn, fontSize: 12.5)),
        ],
      ]),
    );
  }
}

class _SharedWithMeCard extends StatelessWidget {
  final SharedWithMe s;
  final VoidCallback onLeave;
  const _SharedWithMeCard(this.s, {required this.onLeave});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(Icons.family_restroom_rounded, color: AppColors.sky),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.ownerName, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(s.vehicles.isEmpty ? 'No vehicles shared with you yet'.tr : '@length vehicle@p1 shared with you'.trParams({'length': '${s.vehicles.length}', 'p1': '${s.vehicles.length == 1 ? '' : 's'}'}),
                  style: TextStyle(color: p.muted, fontSize: 13)),
            ]),
          ),
          TextButton(onPressed: onLeave, child: Text('Leave'.tr)),
        ]),
        for (final v in s.vehicles)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Get.toNamed(Routes.vehicleDetail, arguments: v.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                NumberPlate(v.regNumber, size: PlateSize.sm),
                const SizedBox(width: 10),
                Expanded(child: Text(v.displayName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Pill(accessLabel(v.access), tone: v.access == 'view' ? Tone.mute : Tone.go, dot: false),
                Icon(Icons.chevron_right_rounded, color: p.muted),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
/// Member jodo / badlo: naam, number, rishta, aur kaun si gaadi kis access ke saath
class _MemberSheet extends StatefulWidget {
  final FamilyData data;
  final FamilyMember? member;
  const _MemberSheet({required this.data, this.member});

  static Future<bool?> open(BuildContext context, {required FamilyData data, FamilyMember? member}) => showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _MemberSheet(data: data, member: member),
      );

  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  late final _name = TextEditingController(text: widget.member?.name);
  late final _mobile = TextEditingController(text: widget.member?.mobile);
  late String? _relation = widget.member?.relation;
  // vehicle_id -> full | view
  late final Map<int, String> _picked = {for (final v in widget.member?.vehicles ?? const <SharedVehicleRef>[]) v.id: v.access};
  bool _busy = false;
  ApiException? _err;

  bool get _editing => widget.member != null;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _vehicles => [for (final e in _picked.entries) {'id': e.key, 'access': e.value}];

  Future<void> _save() async {
    final name = _name.text.trim();
    final mobile = _mobile.text.trim();
    if (name.isEmpty) {
      setState(() => _err = ApiException('', errors: {'name': ['Enter their name']}));
      return;
    }
    if (!_editing && !RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      setState(() => _err = ApiException('', errors: {'mobile': ['Enter a valid 10-digit mobile number']}));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (_editing) {
        final m = widget.member!;
        if (name != m.name || _relation != m.relation) await FamilyRepo.update(m.id, name: name, relation: _relation);
        await FamilyRepo.setVehicles(m.id, _vehicles);
        toast('Saved');
      } else {
        toast(await FamilyRepo.add(name: name, mobile: mobile, relation: _relation, vehicles: _vehicles));
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (handlePaywall(e)) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (mounted) setState(() {
        _err = e;
        _busy = false;
      });
      if (e.errors.isEmpty) toast(e.message, error: true);
    }
  }

  Future<void> _remove() async {
    final m = widget.member!;
    final ok = await confirmDialog(context,
        title: 'Remove @name?'.trParams({'name': '${m.name}'}), message: 'Your vehicles will be removed from their app and they will stop getting alerts and calls.'.tr, confirm: 'Remove'.tr);
    if (!ok) return;
    try {
      await FamilyRepo.remove(m.id);
      toast('${m.name} removed');
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  /// WhatsApp par bata do ki app download karke isi number se login kare
  Future<void> _invite() async {
    final m = widget.member!;
    final store = AppCtrl.to.config.value.playStoreUrl ?? 'https://vehiclesbuddy.com';
    final text = 'Hi ${m.name}, I have added you to my family on VehiclesBuddy. Download the app and log in with +91 ${m.mobile} to see our vehicles and get their alerts: $store';
    final wa = Uri.parse('https://wa.me/91${m.mobile}?text=${Uri.encodeComponent(text)}');
    if (!await launchUrl(wa, mode: LaunchMode.externalApplication)) {
      await Clipboard.setData(ClipboardData(text: text));
      toast('Invite message copied');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final d = widget.data;
    final m = widget.member;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_editing ? m!.name : 'Add family member'.tr, style: context.text.headlineSmall),
            if (_editing && !m!.joined) ...[
              const SizedBox(height: 6),
              Text('Not on the app yet. Ask them to log in with +91 @mobile.'.trParams({'mobile': '${m.mobile}'}), style: TextStyle(color: p.muted)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(onPressed: _invite, icon: const Icon(Icons.send_rounded, size: 18), label: Text('Send invite on WhatsApp'.tr)),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Name'.tr, errorText: _err?.field('name')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _mobile,
              enabled: !_editing,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              decoration: InputDecoration(
                labelText: 'Mobile number'.tr,
                prefixText: '+91 ',
                helperText: _editing ? null : 'They log in to the app with this number'.tr,
                errorText: _err?.field('mobile'),
              ),
            ),
            const SizedBox(height: 14),
            Text('Relation'.tr, style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final r in d.relations)
                ChoiceChip(label: Text(r), selected: _relation == r, onSelected: (s) => setState(() => _relation = s ? r : null)),
            ]),
            const SizedBox(height: 18),
            Text('Vehicles they can use'.tr, style: context.text.titleMedium),
            const SizedBox(height: 2),
            Text(
              'Full access: alerts, calls, add fuel, expenses and documents. View only: alerts, calls and details.'.tr,
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            if (d.vehicles.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('Add a vehicle first, then share it here.'.tr, style: TextStyle(color: p.muted)))
            else
              for (final v in d.vehicles) _vehicleRow(v),
            if (_err?.field('vehicles') != null) Text(_err!.field('vehicles')!, style: const TextStyle(color: AppColors.stop, fontSize: 12.5)),
            const SizedBox(height: 18),
            BusyButton(label: _editing ? 'Save'.tr : 'Add member'.tr, busy: _busy, onPressed: _save),
            if (_editing) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: _busy ? null : _remove,
                style: TextButton.styleFrom(foregroundColor: AppColors.stop),
                child: Text('Remove from family'.tr),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _vehicleRow(FamilyOwnerVehicle v) {
    final p = context.pal;
    final on = _picked.containsKey(v.id);
    // Is member ke alawa kitne log is gaadi par hain (limit dikhane ke liye)
    final mineBefore = widget.member?.vehicles.any((x) => x.id == v.id) ?? false;
    final others = v.membersCount - (mineBefore ? 1 : 0);
    final full = widget.data.maxPerVehicle > 0 && others >= widget.data.maxPerVehicle && !on;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        decoration: BoxDecoration(
          color: on ? p.accentSoft : p.cardAlt,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Checkbox(
              value: on,
              onChanged: full
                  ? null
                  : (s) => setState(() {
                        if (s == true) {
                          _picked[v.id] = 'full';
                        } else {
                          _picked.remove(v.id);
                        }
                      }),
            ),
            NumberPlate(v.regNumber, size: PlateSize.sm),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                full ? 'Already shared with @maxPerVehicle'.trParams({'maxPerVehicle': '${widget.data.maxPerVehicle}'}) : v.displayName,
                style: TextStyle(color: full ? p.muted : null, fontSize: 13.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
          if (on)
            Padding(
              padding: const EdgeInsets.fromLTRB(44, 0, 0, 6),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'full', label: Text('Full access'.tr), icon: Icon(Icons.edit_rounded, size: 16)),
                  ButtonSegment(value: 'view', label: Text('View only'.tr), icon: Icon(Icons.visibility_rounded, size: 16)),
                ],
                selected: {_picked[v.id]!},
                onSelectionChanged: (s) => setState(() => _picked[v.id] = s.first),
              ),
            ),
        ]),
      ),
    );
  }
}
