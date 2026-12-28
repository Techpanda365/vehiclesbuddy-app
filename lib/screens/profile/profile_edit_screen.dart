import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../data/repo.dart';
import '../../widgets/form.dart';
import '../../widgets/ui.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});
  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final u = AppCtrl.to.user.value!;
  late final _name = TextEditingController(text: u.name);
  late final _email = TextEditingController(text: u.email);
  late final _address = TextEditingController(text: u.address);
  late final _city = TextEditingController(text: u.city);
  late final _state = TextEditingController(text: u.state);
  late final _pin = TextEditingController(text: u.pincode);
  late final _eName = TextEditingController(text: u.emergencyName);
  late final _eMobile = TextEditingController(text: u.emergencyMobile);
  late String? _gender = u.gender;
  late String? _blood = u.bloodGroup;
  late DateTime? _dob = Fmt.parse(u.dob);
  bool _busy = false;
  ApiException? _err;

  @override
  void dispose() {
    for (final c in [_name, _email, _address, _city, _state, _pin, _eName, _eMobile]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final user = await ProfileRepo.update({
        'name': _name.text.trim(),
        'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        'gender': _gender,
        'dob': _dob == null ? null : Fmt.apiDate(_dob!),
        'blood_group': _blood,
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pin.text.trim().isEmpty ? null : _pin.text.trim(),
        'emergency_contact_name': _eName.text.trim(),
        'emergency_contact_mobile': _eMobile.text.trim().isEmpty ? null : _eMobile.text.trim(),
      });
      AppCtrl.to.setUser(user);
      Get.back();
      toast('Profile saved');
    } on ApiException catch (e) {
      setState(() => _err = e);
      if (e.errors.isEmpty) toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = AppCtrl.to.config.value;
    return Scaffold(
      appBar: AppBar(title: Text('Edit profile'.tr)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
        TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Full name'.tr, errorText: _err?.field('name'))),
        const SizedBox(height: 12),
        TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'Email'.tr, errorText: _err?.field('email'))),
        const SizedBox(height: 12),
        DateField(label: 'Date of birth'.tr, value: _dob, last: DateTime.now().subtract(const Duration(days: 365 * 16)), first: DateTime(1930), error: _err?.field('dob'), onChanged: (d) => setState(() => _dob = d)),
        const FormSection('Gender'),
        ChipChoice<String>(
          values: const ['male', 'female', 'other'],
          selected: _gender,
          label: Fmt.cap,
          onSelect: (v) => setState(() => _gender = _gender == v ? null : v),
        ),
        FormSection('Blood group', subtitle: 'Useful in an emergency'.tr),
        ChipChoice<String>(
          values: cfg.bloodGroups,
          selected: _blood,
          label: (v) => v,
          onSelect: (v) => setState(() => _blood = _blood == v ? null : v),
        ),
        const FormSection('Address'),
        TextField(controller: _address, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'House, street, area'.tr)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _city, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'City'.tr))),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _pin,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: InputDecoration(labelText: 'PIN code'.tr, errorText: _err?.field('pincode')),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _state, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'State'.tr)),
        FormSection('Emergency contact', subtitle: 'Someone we can reach if something happens to you'.tr),
        TextField(controller: _eName, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Name'.tr)),
        const SizedBox(height: 12),
        TextField(
          controller: _eMobile,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          decoration: InputDecoration(labelText: 'Mobile'.tr, prefixText: '+91 ', errorText: _err?.field('emergency_contact_mobile')),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: BusyButton(label: 'Save profile'.tr, busy: _busy, onPressed: _save)),
      ),
    );
  }
}
