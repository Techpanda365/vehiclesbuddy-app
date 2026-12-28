import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/push.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

/// Logged-in devices: kahan-kahan login hai, ek ya sab se logout
class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});
  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  List<LoginSession>? _list;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await SessionRepo.list();
      if (mounted) setState(() {
        _list = l;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _end(LoginSession s) async {
    final ok = await confirmDialog(context, title: 'Log out @name?'.trParams({'name': '${s.name}'}), message: 'That phone will need to log in again with an OTP.'.tr, confirm: 'Log out'.tr);
    if (!ok) return;
    try {
      await SessionRepo.end(s.id);
      toast('Logged out from ${s.name}');
      _load();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    }
  }

  Future<void> _others() async {
    final ok = await confirmDialog(context,
        title: 'Log out other devices?'.tr,
        message: 'Every phone except this one will be logged out. Use this if you lost a phone or logged in on someone else\'s.'.tr,
        confirm: 'Log out others'.tr);
    if (!ok) return;
    setState(() => _busy = true);
    try {
      toast(await SessionRepo.logoutOthers(fcmToken: PushService.I.token));
      _load();
    } on ApiException catch (e) {
      toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final l = _list;
    final others = l?.where((s) => !s.current).length ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text('Logged-in devices'.tr)),
      body: l == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const SkeletonList(count: 3, itemHeight: 72))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
                Text('Your account is logged in on these phones.'.tr, style: TextStyle(color: p.muted)),
                const SizedBox(height: 12),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < l.length; i++) ...[
                      if (i > 0) const Divider(indent: 70),
                      ListTile(
                        leading: IconTile(l[i].platform == 'ios' ? Icons.phone_iphone_rounded : Icons.phone_android_rounded, color: l[i].current ? AppColors.go : p.muted),
                        title: Text(l[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(l[i].current
                            ? 'This phone'.tr
                            : 'Last active @p0'.trParams({'p0': '${l[i].lastUsedAt != null ? Fmt.ago(l[i].lastUsedAt!) : '—'}'})),
                        trailing: l[i].current
                            ? const Pill('Active', tone: Tone.go, dot: false)
                            : IconButton(tooltip: 'Log out'.tr, icon: const Icon(Icons.logout_rounded), onPressed: () => _end(l[i])),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 18),
                if (others > 0)
                  BusyButton(label: 'Log out @others other device@p1'.trParams({'others': '$others', 'p1': '${others == 1 ? '' : 's'}'}), icon: Icons.logout_rounded, busy: _busy, onPressed: _others),
              ]),
            ),
    );
  }
}
