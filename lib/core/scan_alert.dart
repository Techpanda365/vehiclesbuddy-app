import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'ios_audio.dart';

import 'i18n.dart';
import 'storage.dart';
import 'voice_lines.dart';

/// QR scan alert aane par awaaz. Settings (Store) ke hisaab se:
///   voice -> gaadi khud bolti hai, chuni hui bhasha mein:
///            "Suniye, mujhe galat jagah park kiya gaya hai. Koi mujhe hatane ke liye keh raha hai."
///   beep  -> sirf beep
///   off   -> kuch nahi (notification ki ting phone ki apni setting se aati hai)
/// Bhasha ki awaaz phone mein na ho -> English line, woh bhi na chale -> beep.
/// App khuli ho (onMessage) ya band / background (FCM background handler), dono se chalta hai.
/// TTS phone ke MEDIA volume par bajta hai.
class ScanAlert {
  ScanAlert._();

  static const _startTimeout = Duration(seconds: 8);
  static const _maxSpeak = Duration(seconds: 20);
  static bool _playing = false;

  static FlutterTts? _tts;
  static Completer<void>? _started;
  static Completer<void>? _done;

  /// App start par engine jod do, taaki alert aate hi turant bole
  static Future<void> warmUp() async {
    try {
      await _engine();
    } catch (e) {
      debugPrint('🔔 ScanAlert: warmUp failed $e');
    }
  }

  static Future<FlutterTts> _engine() async {
    if (_tts != null) return _tts!;
    final tts = FlutterTts();
    tts.setStartHandler(() {
      debugPrint('🔔 ScanAlert: TTS started');
      if (_started?.isCompleted == false) _started!.complete();
    });
    tts.setCompletionHandler(() {
      if (_done?.isCompleted == false) _done!.complete();
    });
    tts.setErrorHandler((msg) {
      debugPrint('🔔 ScanAlert: TTS error $msg');
      if (_done?.isCompleted == false) _done!.complete();
    });
    await tts.awaitSpeakCompletion(false);
    await tts.setSpeechRate(0.45); // dheere, saaf, naram
    await tts.setPitch(1.0);
    await tts.setVolume(1.0);
    await IosAudio.setupTts(tts); // iPhone: silent switch par bhi bole
    _tts = tts;
    return tts;
  }

  /// Is bhasha ki awaaz phone mein installed hai? (Settings mein "Not on this phone" dikhane ke liye)
  static Future<bool> isVoiceReady(String lang) async {
    try {
      final tts = await _engine();
      final ok = await tts.isLanguageInstalled(I18n.byCode(lang).tts);
      if (ok == true) return true;
      final avail = await tts.isLanguageAvailable(I18n.byCode(lang).tts);
      return avail == true;
    } catch (_) {
      return false;
    }
  }

  /// FCM data se. Scan alert nahi hai to kuch nahi karta.
  static Future<void> playFor(Map<String, dynamic> data) async {
    if (data['type'] == 'incoming_call' || data['type'] == 'call_ended') return; // call wale push: yeh scan alert nahi
    final reason = '${data['reason'] ?? ''}'.trim();
    final legacy = '${data['alert'] ?? ''}';
    debugPrint('🔔 ScanAlert: type=${data['type']} reason=$reason alert=$legacy sound=${Store.alertSound} voice=${Store.voiceLang}');
    if (reason.isEmpty && legacy != 'voice' && legacy != 'beep') return; // scan alert nahi
    final slug = reason.isNotEmpty ? reason : VoiceLines.slugFromName('${data['speak'] ?? ''}');
    await _play(slug: slug, mode: Store.alertSound, lang: Store.voiceLang);
  }

  /// Settings > "Hear it": chuni bhasha mein ek sample
  static Future<void> test({String slug = 'wrong-parking', String? lang, bool beep = false}) =>
      _play(slug: slug, mode: beep ? 'beep' : 'voice', lang: lang ?? Store.voiceLang, force: true);

  static Future<void> _play({required String slug, required String mode, required String lang, bool force = false}) async {
    if (mode == 'off') return;
    if (_playing) {
      if (!force) return; // ek saath kai alert aaye to awaaz na takraye
      await _tts?.stop();
    }
    _playing = true;
    try {
      if (!force) await Future<void>.delayed(const Duration(milliseconds: 1200)); // pehle notification ki "ting"
      if (mode == 'beep') {
        await _beep();
        return;
      }
      final times = VoiceLines.isUrgent(slug) ? 2 : 1;
      var ok = await _speak(VoiceLines.line(slug, lang), lang, times);
      if (!ok && lang != 'en') {
        debugPrint('🔔 ScanAlert: $lang voice not available, trying English');
        ok = await _speak(VoiceLines.line(slug, 'en'), 'en', times);
      }
      if (!ok) await _beep();
    } catch (e) {
      debugPrint('🔔 ScanAlert: sound failed $e');
    } finally {
      _playing = false;
    }
  }

  static Future<bool> _speak(String text, String lang, int times) async {
    try {
      final tts = await _engine();
      final locale = I18n.byCode(lang).tts;
      if (lang != 'en' && !(await isVoiceReady(lang))) return false;
      await tts.setLanguage(locale);
      _started = Completer<void>();
      _done = Completer<void>();
      final phrase = times > 1 ? '$text $text' : text;
      final r = await tts.speak(phrase);
      debugPrint('🔔 ScanAlert: speak[$locale] result=$r');
      if (r != 1 && r != true) return false;

      // Engine judne mein time lagta hai: awaaz sach mein shuru ho tab tak ruko
      final started = await _started!.future.then((_) => true).timeout(_startTimeout, onTimeout: () => false);
      if (!started) {
        debugPrint('🔔 ScanAlert: TTS never started');
        await tts.stop();
        return false;
      }
      // Poori line bolne do (max 20 sec)
      await _done!.future.timeout(_maxSpeak, onTimeout: () => tts.stop());
      return true;
    } catch (e) {
      debugPrint('🔔 ScanAlert: TTS failed $e');
      return false;
    }
  }

  static Future<void> _beep() async {
    final player = AudioPlayer();
    try {
      await IosAudio.setupPlayer(player);
      await player.setVolume(1.0);
      await player.play(AssetSource('sounds/alert_beep.wav')); // 3 sec ki file
      debugPrint('🔔 ScanAlert: beep playing');
      await Future<void>.delayed(const Duration(seconds: 3));
    } finally {
      await player.stop();
      await player.dispose();
    }
  }
}
