import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/repo.dart';
import '../../widgets/form.dart';
import '../../widgets/ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final c = AppCtrl.to;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    c.refreshUser();
  }

  Future<void> _avatar() async {
    final u = c.user.value;
    final path = await pickImage(context, allowRemove: u?.avatarUrl != null, onRemove: () async {
      try {
        c.setUser(await ProfileRepo.removeAvatar());
      } on ApiException catch (e) {
        toast(e.message, error: true);
      }
    });
    if (path == null) return;
    setState(() => _uploading = true);
    try {
      c.setUser(await ProfileRepo.uploadAvatar(path));
      toast('Photo updated');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pref(Map<String, dynamic> data) async {
    try {
      c.setUser(await ProfileRepo.update(data));
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _deleteAccount() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text('Delete your account?'.tr),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your vehicles, QR stickers, expenses, documents and photos will be deleted for good. Type DELETE to confirm.'.tr),
            const SizedBox(height: 14),
            TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.characters, onChanged: (_) => set(() {})),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text('Cancel'.tr)),
            FilledButton(
              onPressed: ctrl.text.trim() == 'DELETE' ? () => Navigator.pop(d, true) : null,
              style: FilledButton.styleFrom(backgroundColor: AppColors.stop, foregroundColor: Colors.white, minimumSize: const Size(110, 44)),
              child: Text('Delete forever'.tr),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ProfileRepo.deleteAccount();
      await c.logout(silent: true, message: 'Your account has been deleted');
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(title: Text('Profile'.tr)),
      body: Obx(() {
        final u = c.user.value;
        final cfg = c.config.value;
        if (u == null) return const Center(child: CircularProgressIndicator());
        final prefs = u.notificationPrefs;

        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          HeroPanel(
            child: Row(children: [
              GestureDetector(
                onTap: _avatar,
                child: Stack(children: [
                  Avatar(url: u.avatarUrl, initials: u.initials, size: 72),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle, border: Border.all(color: p.hero, width: 2)),
                      child: _uploading
                          ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.onAccent))
                          : Icon(Icons.photo_camera_rounded, size: 14, color: p.onAccent),
                    ),
                  ),
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.name ?? 'Add your name'.tr, style: context.text.headlineSmall?.copyWith(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('+91 ${u.mobile}', style: TextStyle(color: p.heroMuted)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(value: u.profileCompletion / 100, minHeight: 6, color: p.accent, backgroundColor: Colors.white.withValues(alpha: .15)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${u.profileCompletion}%', style: TextStyle(color: p.heroMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ]),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Get.toNamed(Routes.profileEdit),
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: Text(u.profileCompletion < 100 ? 'Complete your profile'.tr : 'Edit profile'.tr),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          ),
          const SizedBox(height: 12),
          Obx(() {
            final s = c.subscription.value;
            final days = s.daysLeft ?? 0;
            final sub = !s.enabled
                ? 'All features are free right now'
                : s.isTrial
                    ? 'Free trial · $days day${days == 1 ? '' : 's'} left'
                    : s.isPremium
                        ? '${s.planName ?? 'Premium'} · till ${Fmt.date(s.expiresAt)}'
                        : 'Free plan · tap to see Premium';
            return Panel(
              onTap: () => Get.toNamed(Routes.subscription),
              child: Row(children: [
                IconTile(Icons.workspace_premium_rounded, color: p.onAccent, bg: p.accent, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Premium'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(sub, style: TextStyle(color: p.muted, fontSize: 13)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: p.muted),
              ]),
            );
          }),

          const SectionHead('Family'),
          Panel(
            onTap: () => Get.toNamed(Routes.family),
            child: Row(children: [
              IconTile(Icons.family_restroom_rounded, color: AppColors.sky, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Family sharing'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                  Text('Add members and share vehicles with them'.tr, style: TextStyle(fontSize: 13)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ]),
          ),

          const SectionHead('When someone scans my QR'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                secondary: const Icon(Icons.phone_in_talk_rounded),
                title: Text('Allow calls'.tr),
                subtitle: Text('They call you from the scan page and it rings in this app. Your number stays hidden.'.tr),
                value: u.allowCalls,
                onChanged: (v) => _pref({'allow_calls': v}),
              ),
            ]),
          ),

          const SectionHead('Notifications'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.notifications_active_rounded),
                title: Text('Notifications & alert sound'.tr),
                subtitle: Obx(() => Text(switch (c.alertSound.value) {
                      'voice' => 'Vehicle speaks in @lang'.trn({'lang': I18n.byCode(c.voiceLang.value).native}),
                      'beep' => 'Beep only'.tr,
                      _ => 'No extra sound'.tr,
                    })),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.toNamed(Routes.alertsSettings),
              ),
            ]),
          ),

          const SectionHead('App'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.translate_rounded),
                title: Text('App language'.tr),
                subtitle: Obx(() => Text(I18n.byCode(c.appLang.value).native)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.toNamed(Routes.language),
              ),
              const Divider(indent: 56),
              ListTile(
                leading: const Icon(Icons.palette_rounded),
                title: Text('Appearance'.tr),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.toNamed(Routes.settings),
              ),
              const Divider(indent: 56),
              ListTile(
                leading: const Icon(Icons.qr_code_scanner_rounded),
                title: Text('Link a QR sticker'.tr),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.toNamed(Routes.scan),
              ),
              const Divider(indent: 56),
              ListTile(
                leading: const Icon(Icons.shopping_bag_rounded),
                title: Text('Buy QR stickers'.tr),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.toNamed(Routes.buyStickers),
              ),
              const Divider(indent: 56),
              ListTile(
                leading: const Icon(Icons.devices_rounded),
                title: Text('Logged-in devices'.tr),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Get.toNamed(Routes.sessions),
              ),
              if (cfg.supportPhone != null || cfg.supportEmail != null) ...[
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.support_agent_rounded),
                  title: Text('Help and support'.tr),
                  subtitle: Text(cfg.supportPhone ?? cfg.supportEmail ?? ''),
                  onTap: () => launchUrl(Uri.parse(cfg.supportPhone != null ? 'tel:${cfg.supportPhone}' : 'mailto:${cfg.supportEmail}')),
                ),
              ],
              if (cfg.privacyUrl != null) ...[
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_rounded),
                  title: Text('Privacy policy'.tr),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchUrl(Uri.parse(cfg.privacyUrl!), mode: LaunchMode.externalApplication),
                ),
              ],
              if (cfg.termsUrl != null) ...[
                const Divider(indent: 56),
                ListTile(
                  leading: const Icon(Icons.gavel_rounded),
                  title: Text('Terms'.tr),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchUrl(Uri.parse(cfg.termsUrl!), mode: LaunchMode.externalApplication),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 20),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: Text('Log out'.tr),
                onTap: () async {
                  if (await confirmDialog(context, title: 'Log out?'.tr, message: 'You\'ll stop getting alerts on this phone until you log in again.'.tr, confirm: 'Log out'.tr, danger: false)) {
                    c.logout();
                  }
                },
              ),
              const Divider(indent: 56),
              ListTile(
                leading: const Icon(Icons.delete_forever_rounded, color: AppColors.stop),
                title: Text('Delete account'.tr, style: TextStyle(color: AppColors.stop)),
                onTap: _deleteAccount,
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Center(child: Text('@brandName · version 2.0.0'.trParams({'brandName': '${cfg.brandName}'}), style: TextStyle(color: p.muted, fontSize: 12))),
        ]);
      }),
    );
  }
}
