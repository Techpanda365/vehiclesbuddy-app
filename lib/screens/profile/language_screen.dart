import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/i18n.dart';
import '../../widgets/ui.dart';

/// App ki bhasha. Gaadi ki awaaz ki bhasha alag se "Notifications & alert sound" mein.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppCtrl.to;
    return Scaffold(
      appBar: AppBar(title: Text('App language'.tr)),
      body: Obx(() {
        final p = context.pal;
        final cur = c.appLang.value;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          Text(
            'Choose the language for the app. The voice that speaks your scan alerts can be set separately.'.tr,
            style: TextStyle(color: p.muted, fontSize: 13.5),
          ),
          const SizedBox(height: 12),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final l in I18n.langs) ...[
                if (l != I18n.langs.first) const Divider(height: 1, indent: 16),
                ListTile(
                  title: Text(l.native, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: l.native == l.english ? null : Text(l.english),
                  trailing: cur == l.code ? Icon(Icons.check_circle_rounded, color: p.accent) : const Icon(Icons.circle_outlined),
                  selected: cur == l.code,
                  onTap: () async {
                    if (cur == l.code) return;
                    await c.setAppLang(l.code);
                    toast('Language changed'.tr);
                  },
                ),
              ],
            ]),
          ),
        ]);
      }),
    );
  }
}
