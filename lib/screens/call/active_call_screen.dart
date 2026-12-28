import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/calls.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Baat chal rahi hai. arguments: CallJoin (server se Agora token)
class ActiveCallScreen extends StatefulWidget {
  const ActiveCallScreen({super.key});
  @override
  State<ActiveCallScreen> createState() => _ActiveCallScreenState();
}

enum _Phase { connecting, waiting, talking, ended }

class _ActiveCallScreenState extends State<ActiveCallScreen> {
  late final CallJoin join = Get.arguments as CallJoin;
  RtcEngine? _engine;
  _Phase _phase = _Phase.connecting;
  bool _muted = false;
  bool _speaker = true;
  int _seconds = 0;
  Timer? _timer;
  Timer? _noShow;
  bool _ending = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final e = createAgoraRtcEngine();
      _engine = e;
      await e.initialize(RtcEngineContext(appId: join.appId, channelProfile: ChannelProfileType.channelProfileCommunication));
      e.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection c, int elapsed) {
          if (mounted && _phase == _Phase.connecting) setState(() => _phase = _Phase.waiting);
        },
        onUserJoined: (RtcConnection c, int remoteUid, int elapsed) => _talking(),
        onUserOffline: (RtcConnection c, int remoteUid, UserOfflineReasonType reason) =>
            _end(reason == UserOfflineReasonType.userOfflineQuit ? 'The caller hung up.' : 'The caller\'s connection dropped.'),
        onConnectionStateChanged: (RtcConnection c, ConnectionStateType state, ConnectionChangedReasonType reason) {
          if (state == ConnectionStateType.connectionStateFailed) _end('Call connection failed. Check your internet.');
        },
        onError: (ErrorCodeType err, String msg) => debugPrint('Agora error $err $msg'),
      ));
      await e.enableAudio();
      await e.setDefaultAudioRouteToSpeakerphone(true);
      await e.joinChannel(
        token: join.token,
        channelId: join.channel,
        uid: join.uid,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
          publishMicrophoneTrack: true,
          autoSubscribeAudio: true,
        ),
      );
      // Caller 20 sec mein nahi juda (browser band kar diya) to khatam
      _noShow = Timer(const Duration(seconds: 20), () {
        if (_phase != _Phase.talking) _end('The caller left before you answered.');
      });
    } catch (e) {
      _end('Could not start the call. Please try again.');
    }
  }

  void _talking() {
    if (!mounted || _phase == _Phase.talking || _phase == _Phase.ended) return;
    _noShow?.cancel();
    setState(() => _phase = _Phase.talking);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds++);
      if (_seconds >= join.maxSeconds) _end('Calls can last up to ${join.maxSeconds ~/ 60} minutes.');
    });
  }

  Future<void> _end([String? message]) async {
    if (_ending) return;
    _ending = true;
    _timer?.cancel();
    _noShow?.cancel();
    if (mounted) setState(() => _phase = _Phase.ended);
    CallRepo.end(join.callId).catchError((_) {});
    try {
      await _engine?.leaveChannel();
      await _engine?.release();
    } catch (_) {}
    _engine = null;
    CallCenter.I.activeId = null;
    await Future.delayed(const Duration(milliseconds: 700));
    if (mounted) Get.back();
    if (message != null) toast(message);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _noShow?.cancel();
    if (_engine != null) {
      CallRepo.end(join.callId).catchError((_) {});
      _engine!.leaveChannel().then((_) => _engine?.release()).catchError((_) {});
      CallCenter.I.activeId = null;
    }
    super.dispose();
  }

  String get _clock {
    final left = join.maxSeconds - _seconds;
    final m = _seconds ~/ 60, s = _seconds % 60;
    final base = '$m:${s.toString().padLeft(2, '0')}';
    return left <= 30 ? '$base · ${left}s left' : base;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final status = switch (_phase) {
      _Phase.connecting => 'Connecting…',
      _Phase.waiting => 'Joining the caller…',
      _Phase.talking => _clock,
      _Phase.ended => 'Call ended',
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await confirmDialog(context, title: 'End this call?'.tr, message: 'The caller will be disconnected.'.tr, confirm: 'End call'.tr);
        if (ok) _end();
      },
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
            child: Column(children: [
              NumberPlate(join.regNumber ?? '', size: PlateSize.md),
              const SizedBox(height: 22),
              Text('Person near your vehicle'.tr, style: context.text.headlineSmall?.copyWith(color: Colors.white)),
              const SizedBox(height: 8),
              Text(status,
                  style: AppTheme.number(context, size: 22, color: _phase == _Phase.talking ? p.accent : p.heroMuted)),
              const Spacer(),
              Icon(_phase == _Phase.talking ? Icons.graphic_eq_rounded : Icons.wifi_calling_3_rounded,
                  size: 72, color: _phase == _Phase.ended ? p.heroMuted : AppColors.go),
              const Spacer(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _Toggle(
                  icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  label: _muted ? 'Unmute' : 'Mute',
                  on: _muted,
                  onTap: _phase == _Phase.ended
                      ? null
                      : () {
                          setState(() => _muted = !_muted);
                          _engine?.muteLocalAudioStream(_muted);
                        },
                ),
                _Toggle(
                  icon: Icons.call_end_rounded,
                  label: 'End',
                  danger: true,
                  onTap: _phase == _Phase.ended ? null : () => _end(),
                ),
                _Toggle(
                  icon: _speaker ? Icons.volume_up_rounded : Icons.hearing_rounded,
                  label: _speaker ? 'Speaker' : 'Earpiece',
                  on: _speaker,
                  onTap: _phase == _Phase.ended
                      ? null
                      : () {
                          setState(() => _speaker = !_speaker);
                          _engine?.setEnableSpeakerphone(_speaker);
                        },
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool on, danger;
  final VoidCallback? onTap;
  const _Toggle({required this.icon, required this.label, this.on = false, this.danger = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final bg = danger ? AppColors.stop : (on ? Colors.white : Colors.white.withValues(alpha: .12));
    final fg = danger ? Colors.white : (on ? AppColors.ink : Colors.white);
    return Column(children: [
      Semantics(
        button: true,
        label: label,
        child: Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: danger ? 76 : 64, height: danger ? 76 : 64, child: Icon(icon, color: fg, size: danger ? 34 : 28)),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(label.tr, style: const TextStyle(color: Colors.white, fontSize: 13)),
    ]);
  }
}
