import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/i18n.dart';
import '../../core/scan_alert.dart';
import '../../core/voice_lines.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

/// Sab notification aur alert ki settings ek jagah. Sab free.
///  - Kaunsi notifications aayein (scan alerts, document reminders, offers)
///  - Scan alert par: gaadi bole / sirf beep / koi awaaz nahi
///  - Gaadi kis bhasha mein bole (app ki bhasha se alag bhi)
class AlertsSettingsScreen extends StatefulWidget {
  const AlertsSettingsScreen({super.key});
  @override
  State<AlertsSettingsScreen> createState() => _AlertsSettingsScreenState();
}

class _AlertsSettingsScreenState extends State<AlertsSettingsScreen> {
  final c = AppCtrl.to;
  final Map<String, bool> _ready = {}; // bhasha -> phone mein awaaz hai?

  @override
  void initState() {
    super.initState();
    _checkVoices();
  }

  Future<void> _checkVoices() async {
    for (final l in I18n.langs) {
      final ok = await ScanAlert.isVoiceReady(l.code);
      if (!mounted) return;
      setState(() => _ready[l.code] = ok);
    }
  }

  Future<void> _push(String key, bool v) async {
    try {
      c.setUser(await ProfileRepo.update({'notification_prefs': {key: v}}));
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Notifications & alert sound'.tr)),
      body: Obx(() {
        final p = context.pal;
        final u = c.user.value;
        final prefs = u?.notificationPrefs ?? const <String, bool>{};
        final scanOn = prefs['qr_scan'] ?? true;
        final mode = c.alertSound.value;
        final voice = c.voiceLang.value;

        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          // ---------------------------------------------------------------- notifications
          SectionHead('Notifications'.tr),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                secondary: const Icon(Icons.qr_code_scanner_rounded),
                title: Text('Scan alerts'.tr),
                subtitle: Text('When someone scans your sticker and sends a message'.tr),
                value: scanOn,
                onChanged: (v) => _push('qr_scan', v),
              ),
              const Divider(indent: 56, height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.event_busy_rounded),
                title: Text('Document reminders'.tr),
                subtitle: Text('Before insurance, PUC or licence expires'.tr),
                value: prefs['doc_expiry'] ?? true,
                onChanged: (v) => _push('doc_expiry', v),
              ),
              const Divider(indent: 56, height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.local_offer_rounded),
                title: Text('Offers and news'.tr),
                value: prefs['promo'] ?? true,
                onChanged: (v) => _push('promo', v),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text('Calls, account and payment updates always come.'.tr, style: TextStyle(color: p.muted, fontSize: 12.5)),
          ),

          // ---------------------------------------------------------------- alert sound
          SectionHead('Scan alert sound'.tr),
          if (!scanOn)
            Panel(
              color: p.warnSoft,
              child: Text('Scan alerts are off, so there is no sound. Turn them on above.'.tr),
            )
          else ...[
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                _modeTile('voice', Icons.record_voice_over_rounded, 'Vehicle speaks'.tr, 'Your vehicle tells you what happened, politely'.tr, mode),
                const Divider(indent: 56, height: 1),
                _modeTile('beep', Icons.notifications_active_rounded, 'Beep only'.tr, 'A short beep, no voice'.tr, mode),
                const Divider(indent: 56, height: 1),
                _modeTile('off', Icons.notifications_off_rounded, 'No extra sound'.tr, 'Only the normal notification tone'.tr, mode),
              ]),
            ),
            if (mode == 'voice') ...[
              const SizedBox(height: 12),
              // Sample: chuni bhasha mein woh line jo gaadi bolegi
              HeroPanel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your vehicle will say'.tr, style: TextStyle(color: p.heroMuted, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(
                    '“${VoiceLines.line('wrong-parking', voice)}”',
                    textDirection: I18n.byCode(voice).rtl ? TextDirection.rtl : TextDirection.ltr,
                    style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.4, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => ScanAlert.test(lang: voice),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('Hear it'.tr),
                  ),
                ]),
              ),
              SectionHead('Voice language'.tr),
              Text(
                'Can be different from the app language. Uses your phone\'s media volume.'.tr,
                style: TextStyle(color: p.muted, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final l in I18n.langs) ...[
                    if (l != I18n.langs.first) const Divider(height: 1, indent: 16),
                    ListTile(
                      title: Text(l.native, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: _voiceSubtitle(l),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Hear it'.tr,
                          icon: const Icon(Icons.volume_up_rounded),
                          onPressed: () => ScanAlert.test(lang: l.code),
                        ),
                        voice == l.code ? Icon(Icons.check_circle_rounded, color: p.accent) : const Icon(Icons.circle_outlined),
                      ]),
                      onTap: () => c.setVoiceLang(l.code),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 10),
              Panel(
                color: p.cardAlt,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.info_outline_rounded, color: p.muted, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'If a language says "Voice not on this phone", open phone Settings › Text-to-speech › Google › Install voice data, and download it. Until then your vehicle speaks in English.'.tr,
                      style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ]),
              ),
            ],
            if (mode == 'beep') ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => ScanAlert.test(beep: true),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Hear the beep'.tr),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ],
          ],
        ]);
      }),
    );
  }

  Widget _modeTile(String value, IconData icon, String title, String subtitle, String current) => ListTile(
        leading: Icon(icon),
        title: Text(title.tr),
        subtitle: Text(subtitle.tr),
        trailing: current == value ? Icon(Icons.radio_button_checked_rounded, color: context.pal.accent) : const Icon(Icons.radio_button_off_rounded),
        onTap: () => c.setAlertSound(value),
      );

  Widget? _voiceSubtitle(AppLang l) {
    final ready = _ready[l.code];
    final name = l.native == l.english ? null : l.english;
    if (ready == false && l.code != 'en') {
      return Text('${name != null ? '$name · ' : ''}${'Voice not on this phone'.tr}', style: const TextStyle(color: AppColors.warn, fontSize: 12.5));
    }
    return name == null ? null : Text(name);
  }
}
