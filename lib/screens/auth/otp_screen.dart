import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/firebase_phone.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  late final String _mobile = (Get.arguments as Map)['mobile'] as String;
  /// Testing: server ne OTP bhej diya (SMS ke bina)
  late String? _debugOtp = (Get.arguments as Map)['debug_otp'] as String?;
  /// whatsapp | sms — kahan bheja gaya
  late String _channel = ((Get.arguments as Map)['channel'] as String?) ?? 'sms';
  late List<String> _channels = List<String>.from(((Get.arguments as Map)['channels'] as List?) ?? const ['sms']);
  /// Firebase Phone Auth mode
  late bool _firebase = (Get.arguments as Map)['firebase'] == true;
  late String? _verificationId = (Get.arguments as Map)['verification_id'] as String?;
  late int? _resendToken = (Get.arguments as Map)['resend_token'] as int?;
  Worker? _autoW;
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;
  int _wait = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tick();
    // Android ne Firebase SMS apne aap padh liya
    _autoW = ever(FirebasePhone.autoCredential, (PhoneAuthCredential? c) {
      if (c != null && _firebase && !_busy) _firebaseLogin(c);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _tick() {
    _timer?.cancel();
    setState(() => _wait = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_wait <= 1) t.cancel();
      if (mounted) setState(() => _wait--);
    });
  }

  @override
  void dispose() {
    _autoW?.dispose();
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _firebaseLogin(PhoneAuthCredential c) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebasePhone.login(c);
    } on FirebaseAuthException catch (e) {
      setState(() => _error = FirebasePhone.message(e.code));
      _code.clear();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Firebase se haar maan kar WhatsApp/SMS wala code
  Future<void> _useServerOtp() async {
    try {
      final r = await AuthRepo.requestOtp(_mobile);
      setState(() {
        _firebase = false;
        _debugOtp = r.debugOtp;
        _channel = r.channel;
        _channels = r.channels;
        _error = null;
      });
      _code.clear();
      toast(r.channel == 'whatsapp' ? 'New code sent on WhatsApp' : 'New code sent by SMS');
      _tick();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != 6 || _busy) return;
    if (_firebase && _verificationId != null) {
      return _firebaseLogin(FirebasePhone.credential(_verificationId!, _code.text));
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await AuthRepo.verifyOtp(_mobile, _code.text);
      await AppCtrl.to.onLoggedIn(r.token, r.user);
      if (!r.profileComplete) {
        Get.offAllNamed(Routes.completeProfile);
      } else {
        Get.offAllNamed(Routes.home);
      }
    } on ApiException catch (e) {
      setState(() => _error = e.field('otp') ?? e.message);
      _code.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend({String? channel}) async {
    if (_firebase) {
      final f = await FirebasePhone.start(_mobile, resendToken: _resendToken);
      if (f.kind == FbKind.auto && f.credential != null) return _firebaseLogin(f.credential!);
      if (f.kind == FbKind.sent) {
        _verificationId = f.verificationId;
        _resendToken = f.resendToken;
        toast('New code sent by SMS');
        _tick();
        return;
      }
      return _useServerOtp(); // Firebase fail
    }
    try {
      final r = await AuthRepo.requestOtp(_mobile, channel: channel);
      setState(() {
        _debugOtp = r.debugOtp;
        _channel = r.channel;
      });
      toast(r.channel == 'whatsapp' ? 'New code sent on WhatsApp' : 'New code sent by SMS');
      _tick();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Text('Enter the code'.tr, style: context.text.headlineMedium),
          const SizedBox(height: 6),
          Text.rich(TextSpan(style: TextStyle(color: p.muted, fontSize: 15), children: [
            TextSpan(text: _channel == 'whatsapp' ? 'Sent on WhatsApp to '.tr : 'Sent by SMS to '.tr),
            TextSpan(text: '+91 $_mobile', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
          ])),
          if (_debugOtp != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              decoration: BoxDecoration(
                color: AppColors.plate.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.plate),
              ),
              child: Row(children: [
                const Icon(Icons.science_outlined, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Test mode: your code'.tr, style: TextStyle(color: p.muted, fontSize: 12.5)),
                    Text(_debugOtp!, style: AppTheme.number(context, size: 26)),
                  ]),
                ),
                TextButton(
                  onPressed: () {
                    _code.text = _debugOtp!;
                    setState(() => _error = null);
                    _verify();
                  },
                  child: Text('Use code'.tr),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 28),

          // 6 boxes, ek hidden TextField ke upar
          GestureDetector(
            onTap: () => _focus.requestFocus(),
            child: Stack(children: [
              Opacity(
                opacity: 0,
                child: TextField(
                  controller: _code,
                  focusNode: _focus,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  onChanged: (v) {
                    setState(() => _error = null);
                    if (v.length == 6) _verify();
                  },
                ),
              ),
              AnimatedBuilder(
                animation: Listenable.merge([_code, _focus]),
                builder: (_, __) => Row(children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(child: _box(context, i)),
                  ],
                ]),
              ),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.stop),
              const SizedBox(width: 6),
              Expanded(child: Text(_error!, style: const TextStyle(color: AppColors.stop))),
            ]),
          ],
          const SizedBox(height: 24),
          BusyButton(label: 'Verify and continue'.tr, busy: _busy, onPressed: _code.text.length == 6 ? _verify : null),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(onPressed: () => Get.back(), child: Text('Change number'.tr)),
            _wait > 0
                ? Text('Resend in @_waits'.trParams({'_wait': '${_wait}'}), style: TextStyle(color: p.muted))
                : TextButton(onPressed: () => _resend(channel: _channel), child: Text('Resend code'.tr)),
          ]),
          // Firebase ka SMS nahi aaya -> hamara WhatsApp/SMS
          if (_firebase && _wait <= 15) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _useServerOtp,
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: Text('Didn\'t get it? Send another way'.tr),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ],
          // WhatsApp nahi hai / code nahi aaya -> SMS
          if (_channel == 'whatsapp' && _channels.contains('sms') && _wait <= 15) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => _resend(channel: 'sms'),
              icon: const Icon(Icons.sms_outlined, size: 18),
              label: Text('No WhatsApp? Get the code by SMS'.tr),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _box(BuildContext context, int i) {
    final p = context.pal;
    final t = _code.text;
    final filled = i < t.length;
    final active = _focus.hasFocus && (i == t.length || (i == 5 && t.length == 6));
    return AspectRatio(
      aspectRatio: .86,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _error != null ? AppColors.stop : (active ? (context.isDark ? p.accent : AppColors.ink) : p.line),
            width: active ? 2 : 1.2,
          ),
        ),
        child: Text(filled ? t[i] : '', style: AppTheme.number(context, size: 28)),
      ),
    );
  }
}
