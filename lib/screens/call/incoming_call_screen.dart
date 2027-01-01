import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/calls.dart';
import '../../core/ios_audio.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Poori screen ki ringing. arguments: {'call': IncomingCall, 'answer': bool}
class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({super.key});
  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> {
  late final IncomingCall call;
  Timer? _tick;
  Worker? _endWatch;
  bool _busy = false;
  bool _closed = false;
  int _left = 0;

  @override
  void initState() {
    super.initState();
    final a = asMap(Get.arguments);
    call = a['call'] as IncomingCall;
    _left = call.expiresAt.difference(DateTime.now()).inSeconds.clamp(0, 120);
    HapticFeedback.heavyImpact();
    CallRinger.start(); // iPhone: ringtone (Android par phone ki ringtone)

    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left = call.expiresAt.difference(DateTime.now()).inSeconds);
      if (_left % 2 == 0) HapticFeedback.heavyImpact(); // ringing ke saath vibrate
      if (_left <= 0) _close('Missed call. The caller can still send you a message.');
    });
    _endWatch = ever(CallCenter.I.ended, (Map<String, String> m) {
      final why = m[call.callId];
      if (why != null) _close(why == 'answered' ? 'Answered on another device.' : 'The caller hung up.');
    });
    CallCenter.I.bindAnswer(_accept);

    // Kahin caller pehle hi to nahi kaat chuka?
    CallRepo.status(call.callId).then((s) {
      if (s != 'ringing') _close('The caller has already hung up.');
    }).catchError((_) {});

    if (a['answer'] == true) WidgetsBinding.instance.addPostFrameCallback((_) => _accept());
  }

  @override
  void dispose() {
    CallRinger.stop();
    _tick?.cancel();
    _endWatch?.dispose();
    CallCenter.I.bindAnswer(null);
    CallCenter.I.clearRinging(call.callId);
    super.dispose();
  }

  void _close(String message) {
    if (_closed || !mounted) return;
    _closed = true;
    CallRinger.stop();
    CallCenter.I.clearRinging(call.callId);
    Get.back();
    toast(message);
  }

  Future<void> _accept() async {
    if (_busy || _closed) return;
    setState(() => _busy = true);
    CallNotifications.cancel(call.callId); // ringtone band
    CallRinger.stop();

    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      setState(() => _busy = false);
      toast('Allow the microphone to answer calls. Opening settings…', error: true);
      if (mic.isPermanentlyDenied) openAppSettings();
      return;
    }
    try {
      final join = await CallRepo.accept(call.callId);
      _closed = true;
      CallCenter.I.activeId = call.callId;
      CallCenter.I.ringingId = null;
      Get.offNamed(Routes.activeCall, arguments: join);
    } on ApiException catch (e) {
      _closed = false;
      _close(e.status == 410 ? e.message : 'Could not connect. ${e.message}');
    }
  }

  Future<void> _decline() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await CallRepo.decline(call.callId);
    } catch (_) {}
    _close('Call declined. The caller was asked to send a message.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _decline();
      },
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
            child: Column(children: [
              Text('Incoming call'.tr, style: TextStyle(color: p.heroMuted, fontSize: 15, letterSpacing: .3)),
              const SizedBox(height: 6),
              Text('Someone near your vehicle'.tr,
                  textAlign: TextAlign.center, style: context.text.headlineMedium?.copyWith(color: Colors.white)),
              const SizedBox(height: 28),
              NumberPlate(call.regNumber, size: PlateSize.lg),
              if (call.vehicleLabel.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(call.vehicleLabel, style: TextStyle(color: p.heroMuted)),
              ],
              const Spacer(),
              const _Pulse(),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .07), borderRadius: BorderRadius.circular(14)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.shield_rounded, size: 18, color: AppColors.go),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text('Internet call. They can\'t see your number.'.tr,
                        style: TextStyle(color: p.heroMuted, fontSize: 13.5)),
                  ),
                ]),
              ),
              const SizedBox(height: 28),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _RoundAction(icon: Icons.call_end_rounded, label: 'Decline', color: AppColors.stop, onTap: _busy ? null : _decline),
                _RoundAction(
                  icon: Icons.call_rounded,
                  label: _busy ? 'Connecting…' : 'Answer',
                  color: AppColors.go,
                  onTap: _busy ? null : _accept,
                  busy: _busy,
                ),
              ]),
              const SizedBox(height: 14),
              Text(_left > 0 ? 'Stops ringing in @_lefts'.trParams({'_left': '${_left}'}) : '', style: TextStyle(color: p.heroMuted, fontSize: 12.5)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool busy;
  const _RoundAction({required this.icon, required this.label, required this.color, this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Semantics(
        button: true,
        label: label,
        child: Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 76,
              height: 76,
              child: busy
                  ? const Padding(padding: EdgeInsets.all(26), child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Icon(icon, color: Colors.white, size: 34),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Text(label.tr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// Phone icon ke peeche halki lehrein (reduce motion par band)
class _Pulse extends StatefulWidget {
  const _Pulse();
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 200,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => Stack(alignment: Alignment.center, children: [
          for (final shift in [0.0, .5])
            Builder(builder: (_) {
              final t = (_c.value + shift) % 1;
              return Container(
                width: 96 + 100 * t,
                height: 96 + 100 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.go.withValues(alpha: (1 - t) * .7), width: 2),
                ),
              );
            }),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(color: AppColors.go, shape: BoxShape.circle),
            child: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 42),
          ),
        ]),
      ),
    );
  }
}
