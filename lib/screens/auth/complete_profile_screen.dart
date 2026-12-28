import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

/// Naye user ke liye: sirf naam (email optional). Baaki profile baad mein.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});
  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  bool _busy = false;
  ApiException? _err;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _err = ApiException('', errors: {'name': ['Please enter your name']}));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final u = await ProfileRepo.update({'name': _name.text.trim(), if (_email.text.trim().isNotEmpty) 'email': _email.text.trim()});
      AppCtrl.to.setUser(u);
      Get.offAllNamed(Routes.home);
    } on ApiException catch (e) {
      setState(() => _err = e);
      if (e.errors.isEmpty) toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 28, 20, 24), children: [
          Icon(Icons.waving_hand_rounded, size: 44, color: context.pal.accent),
          const SizedBox(height: 16),
          Text('Welcome aboard'.tr, style: context.text.headlineMedium),
          const SizedBox(height: 6),
          Text('What should we call you? This name shows on your profile, not on your QR sticker.'.tr, style: TextStyle(color: context.pal.muted, height: 1.45)),
          const SizedBox(height: 26),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: InputDecoration(labelText: 'Your name'.tr, errorText: _err?.field('name')),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: 'Email (optional)'.tr, errorText: _err?.field('email')),
          ),
          const SizedBox(height: 24),
          BusyButton(label: 'Continue'.tr, busy: _busy, onPressed: _save),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Get.offAllNamed(Routes.home), child: Text('Skip for now'.tr)),
        ]),
      ),
    );
  }
}
