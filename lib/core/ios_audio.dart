import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// iPhone ki awaaz: default mein iPhone "ambient" tareeke se bajata hai, jo silent switch par band ho jata hai.
/// Alert aur ringtone zaroori hain, isliye "playback": silent par bhi bajega, chal raha music thoda dheema hoga.
class IosAudio {
  IosAudio._();

  static Future<void> setupTts(FlutterTts tts) async {
    if (!Platform.isIOS) return;
    try {
      await tts.setSharedInstance(true);
      await tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [IosTextToSpeechAudioCategoryOptions.duckOthers],
        IosTextToSpeechAudioMode.voicePrompt,
      );
    } catch (e) {
      debugPrint('IosAudio tts: $e');
    }
  }

  static Future<void> setupPlayer(AudioPlayer p) async {
    if (!Platform.isIOS) return;
    try {
      await p.setAudioContext(AudioContext(
        iOS: AudioContextIOS(category: AVAudioSessionCategory.playback, options: const {AVAudioSessionOptions.duckOthers}),
      ));
    } catch (e) {
      debugPrint('IosAudio player: $e');
    }
  }
}

/// iPhone par call ki ringtone (Android par phone ki apni ringtone notification se bajti hai).
/// Background (push) aur app khuli (ringing screen) dono jagah bajti hai. Ek jagah band karo to
/// doosri jagah bhi band ho, iske liye ek chhoti "band karo" file (dono ek hi app process mein hain).
class CallRinger {
  CallRinger._();
  static AudioPlayer? _p;

  static File get _stopFlag => File('${Directory.systemTemp.path}/vb_ring_stop');

  static void _stopOthers() {
    try {
      _stopFlag.writeAsStringSync('${DateTime.now().millisecondsSinceEpoch}');
    } catch (_) {}
  }

  static Future<void> _play() async {
    final p = AudioPlayer();
    _p = p;
    try {
      await IosAudio.setupPlayer(p);
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(1.0);
      await p.play(AssetSource('sounds/ringtone.wav'));
    } catch (e) {
      debugPrint('CallRinger: $e');
    }
  }

  /// Ringing screen (app khuli): background wali ringtone band karke yahan bajao
  static Future<void> start() async {
    if (!Platform.isIOS) return;
    _stopOthers();
    await _stopLocal();
    await _play();
  }

  /// Push aaya, app background mein: [max] tak ya jab tak koi band na kare
  static Future<void> ringFor(Duration max) async {
    if (!Platform.isIOS || max.inSeconds <= 0) return;
    try {
      if (_stopFlag.existsSync()) _stopFlag.deleteSync();
    } catch (_) {}
    await _stopLocal();
    await _play();
    final until = DateTime.now().add(max);
    while (_p != null && DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (_stopFlag.existsSync()) break;
    }
    await _stopLocal();
  }

  /// Har jagah ki ringtone band (answer, decline, call kat gayi)
  static Future<void> stop() async {
    if (!Platform.isIOS) return;
    _stopOthers();
    await _stopLocal();
  }

  static Future<void> _stopLocal() async {
    final p = _p;
    _p = null;
    if (p == null) return;
    try {
      await p.stop();
      await p.dispose();
    } catch (_) {}
  }
}
