import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/config.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/firebase_phone.dart';
import '../../data/repo.dart';
import '../../widgets/brand.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mobile = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final m = _mobile.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(m)) {
      setState(() => _error = 'Enter your 10-digit mobile number');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Admin ne Firebase ON kiya hai -> pehle Firebase, fail ho to normal OTP
      if (AppCtrl.to.config.value.loginFirebase) {
        final f = await FirebasePhone.start(m);
        if (f.kind == FbKind.auto && f.credential != null) {
          await FirebasePhone.login(f.credential!);
          return;
        }
        if (f.kind == FbKind.sent) {
          Get.toNamed(Routes.otp, arguments: {
            'mobile': m,
            'firebase': true,
            'verification_id': f.verificationId,
            'resend_token': f.resendToken,
            'channel': 'firebase',
            'channels': const <String>[],
          });
          return;
        }
        // Firebase nahi chala (quota, network, setup) -> WhatsApp/SMS.
        // Testing build mein wajah dikhao, taaki Firebase console ki galti pakad sakein.
        if (kDebugMode) toast('Firebase login failed (${f.error ?? 'unknown'}). Using WhatsApp/SMS instead.', error: true);
      }
      final r = await AuthRepo.requestOtp(m);
      Get.toNamed(Routes.otp, arguments: {'mobile': m, 'expires': r.expires, 'debug_otp': r.debugOtp, 'channel': r.channel, 'channels': r.channels});
    } on ApiException catch (e) {
      setState(() => _error = e.field('mobile') ?? e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final cfg = AppCtrl.to.config.value;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 36),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // Brand
                if (kDebugMode)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('Server: @apiBase'.trParams({'apiBase': '${AppConfig.apiBase}'}), style: TextStyle(color: context.pal.muted, fontSize: 11)),
                  ),
                Row(children: [
                  PlateMark(width: 48, onDark: context.isDark),
                  const SizedBox(width: 10),
                  BrandWordmark(size: 28, color: context.isDark ? Colors.white : AppColors.ink),
                ]),
                const SizedBox(height: 22),

                // Hero
                HeroPanel(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const NumberPlate('', size: PlateSize.lg, overrideText: 'MY RIDE'),
                    const SizedBox(height: 22),
                    Text('Your vehicle,\none scan away.'.tr,
                        style: context.text.displaySmall?.copyWith(color: Colors.white, height: 1.05)),
                    const SizedBox(height: 10),
                    Text(cfg.tagline ?? 'QR alerts, fuel and service costs, and document renewals in one place.'.tr,
                        style: TextStyle(color: p.heroMuted, fontSize: 15, height: 1.45)),
                  ]),
                ),
                const SizedBox(height: 28),

                Text('Log in with your mobile number'.tr, style: context.text.titleMedium),
                const SizedBox(height: 4),
                Text('We\'ll send a 6-digit code. New here? Your account is created automatically.'.tr, style: context.text.bodySmall),
                const SizedBox(height: 16),
                TextField(
                  controller: _mobile,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  style: AppTheme.number(context, size: 22, weight: FontWeight.w600).copyWith(letterSpacing: 2),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _send(),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    hintText: '98765 43210',
                    errorText: _error,
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 10),
                      child: Text('+91', style: AppTheme.number(context, size: 22, weight: FontWeight.w600, color: p.muted)),
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  ),
                ),
                const SizedBox(height: 16),
                BusyButton(label: 'Send code'.tr, busy: _busy, onPressed: _send),
                const SizedBox(height: 28),
                Text(
                  'By continuing you agree to our terms and privacy policy.'.tr,
                  style: context.text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
