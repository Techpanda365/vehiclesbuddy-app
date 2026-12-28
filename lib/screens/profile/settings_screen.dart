import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/format.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';

/// Light / Dark + amounts chhupana. Rang hamesha VehiclesBuddy yellow.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppCtrl.to;
    return Scaffold(
      appBar: AppBar(title: Text('Appearance'.tr)),
      body: Obx(() {
        final p = context.pal;
        final mode = c.themeMode.value;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          // Live preview
          HeroPanel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NumberPlate('MP09AB1234'),
              const SizedBox(height: 14),
              Text('Spent this month'.tr, style: TextStyle(color: p.heroMuted, fontSize: 13)),
              Text(Fmt.money(12480), style: AppTheme.number(context, size: 36, color: Colors.white)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: FilledButton(onPressed: () {}, child: Text('Button'.tr))),
                const SizedBox(width: 10),
                Pill('Valid', tone: Tone.go),
              ]),
            ]),
          ),
          const SectionHead('Appearance'),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded), label: Text('System'.tr)),
              ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('Light'.tr)),
              ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Dark'.tr)),
            ],
            selected: {mode},
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: context.isDark ? p.accent : AppColors.ink,
              selectedForegroundColor: context.isDark ? p.onAccent : Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            onSelectionChanged: (s) => c.setThemeMode(s.first),
          ),
          const SectionHead('Privacy'),
          Panel(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              secondary: const Icon(Icons.visibility_off_rounded),
              title: Text('Hide amounts'.tr),
              subtitle: Text('Show ₹ ••• instead of numbers, for when others are looking'.tr),
              value: c.hideAmounts.value,
              onChanged: c.setHideAmounts,
            ),
          ),
          const SizedBox(height: 14),
          Text('VehiclesBuddy always uses its yellow colour. Light or dark is saved to your account.'.tr, style: TextStyle(color: p.muted, fontSize: 12.5), textAlign: TextAlign.center),
        ]);
      }),
    );
  }
}
