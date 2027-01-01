import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/billing.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

/// Feature ke naam -> user ko samajh aane wali line
const featureLabels = <String, String>{
  'max_vehicles': 'Add all your vehicles',
  'internet_call': 'Get calls from people who scan your QR',
  'phone_call': 'Get calls on your normal phone line',
  'doc_reminders': 'Alerts before RC, PUC and insurance expire',
  'expense_stats': 'Expense reports and charts',
  'ad_free': 'No ads',
  'family': 'Share vehicles with your family',
  'max_members': 'Add more family members',
  'max_members_per_vehicle': 'Share one vehicle with more members',
};

/// Premium wala bottom sheet (402 aane par)
Future<void> showPaywall(String message, {String? feature}) async {
  final ctx = Get.context;
  if (ctx == null) return;
  await showModalBottomSheet(
    context: ctx,
    showDragHandle: true,
    builder: (c) {
      final p = c.pal;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(Icons.workspace_premium_rounded, color: p.onAccent, bg: p.accent, size: 52),
            const SizedBox(height: 14),
            Text(feature != null && feature.startsWith('max_') ? 'Upgrade your plan'.tr : 'Part of Premium'.tr, style: c.text.headlineSmall),
            const SizedBox(height: 6),
            Text(message.tr, style: TextStyle(color: p.muted, height: 1.35)),
            if (feature != null && featureLabels[feature] != null) ...[
              const SizedBox(height: 14),
              Row(children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.go, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(featureLabels[feature]!.tr, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                Get.toNamed(Routes.subscription);
              },
              child: Text('See plans'.tr),
            ),
            const SizedBox(height: 6),
            Center(child: TextButton(onPressed: () => Navigator.pop(c), child: Text('Not now'.tr))),
          ]),
        ),
      );
    },
  );
}

/// ApiException agar 402 hai to paywall dikha do. true = handle ho gaya
bool handlePaywall(Object e) {
  if (e is ApiException && e.needsPremium) {
    final f = e.errors['subscription'];
    showPaywall(e.message, feature: f is List && f.isNotEmpty ? '${f.first}' : null);
    return true;
  }
  return false;
}

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});
  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final c = AppCtrl.to;
  final b = Billing.I;
  bool _loading = true;
  Object? _error;
  String? _picked;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await SubscriptionRepo.get();
      c.subscription.value = s;
      await b.init();
      await b.loadProducts(s.plans, razorpay: s.razorpayInApp);
      final paid = s.plans.where((p) => !p.isFree).toList();
      _picked ??= (paid.where((p) => p.isHighlighted).firstOrNull ?? paid.firstOrNull)?.code;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _manage(SubscriptionInfo s) async {
    if (Platform.isIOS) {
      await launchUrl(Uri.parse('https://apps.apple.com/account/subscriptions'), mode: LaunchMode.externalApplication);
      return;
    }
    final pkg = s.packageName;
    final url = Uri.parse('https://play.google.com/store/account/subscriptions'
        '${s.playProductId != null && pkg != null ? '?sku=${s.playProductId}&package=$pkg' : ''}');
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      appBar: AppBar(title: Text('Premium'.tr)),
      body: _loading
          ? const SkeletonList(count: 4, itemHeight: 110)
          : _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : Obx(() {
                  final s = c.subscription.value;
                  final paid = s.plans.where((x) => !x.isFree).toList();
                  final free = s.plans.where((x) => x.isFree).firstOrNull;
                  final onPlay = (s.source == 'play' || s.source == 'apple') && s.isPremium;
                  return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
                    _StatusHero(s),
                    if (!s.enabled) ...[
                      const SizedBox(height: 14),
                      Panel(
                        child: Row(children: [
                          IconTile(Icons.celebration_rounded, color: AppColors.go, bg: p.goSoft),
                          const SizedBox(width: 12),
                          Expanded(child: Text('Every feature is free for everyone right now. These plans start later.'.tr)),
                        ]),
                      ),
                      if (paid.isNotEmpty) const SectionHead('Plans'),
                      for (final plan in paid) ...[
                        _PlanCard(plan: plan, price: b.priceFor(plan), selected: false, current: false, onTap: () {}),
                        const SizedBox(height: 10),
                      ],
                    ] else ...[
                      SectionHead(onPlay ? 'Your plan' : 'Choose a plan'),
                      for (final plan in paid) ...[
                        _PlanCard(
                          plan: plan,
                          price: b.priceFor(plan),
                          selected: _picked == plan.code,
                          current: s.isPremium && !s.isTrial && s.planCode == plan.code,
                          onTap: () => setState(() => _picked = plan.code),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (free != null) _FreeNote(free),
                      const SizedBox(height: 18),
                      if (!b.supported)
                        Text('Buying Premium is not available on this device.'.tr, textAlign: TextAlign.center, style: TextStyle(color: p.muted))
                      else if (onPlay)
                        OutlinedButton.icon(
                          onPressed: () => _manage(s),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: Text('Manage or cancel on @store'.trParams({'store': b.storeName})),
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        )
                      else
                        Obx(() {
                          final plan = paid.where((x) => x.code == _picked).firstOrNull;
                          return BusyButton(
                            label: plan == null ? 'Choose a plan'.tr : 'Get @name for @p1'.trParams({'name': '${plan.name}', 'p1': '${b.priceFor(plan)}'}),
                            icon: Icons.workspace_premium_rounded,
                            busy: b.busy.value,
                            onPressed: plan == null ? null : () => b.buy(plan, accountRef: s.accountRef),
                          );
                        }),
                      if (b.supported) ...[
                        const SizedBox(height: 6),
                        Center(child: TextButton(onPressed: b.restore, child: Text('Restore purchase'.tr))),
                        Text(
                          Platform.isIOS
                              ? 'Paid with your Apple ID. Renews automatically unless you turn it off at least 24 hours before the period ends. Manage or cancel in Settings > Apple ID > Subscriptions.'.tr
                              : s.razorpayInApp
                              ? 'Google Play asks how you want to pay. With Google Play the plan renews automatically until you cancel. With Razorpay (UPI, card, net banking) you pay once for the full period and renew yourself.'.tr
                              : 'Paid through Google Play. Renews automatically until you cancel in Google Play. You can cancel at any time and keep Premium until the end of the period.'.tr,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
                        ),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          TextButton(
                            onPressed: () => launchUrl(Uri.parse('https://vehiclesbuddy.com/terms'), mode: LaunchMode.externalApplication),
                            child: Text('Terms of Use'.tr),
                          ),
                          Text('·', style: TextStyle(color: p.muted)),
                          TextButton(
                            onPressed: () => launchUrl(Uri.parse('https://vehiclesbuddy.com/privacy'), mode: LaunchMode.externalApplication),
                            child: Text('Privacy Policy'.tr),
                          ),
                        ]),
                      ],
                    ],
                  ]);
                }),
    );
  }
}

class _StatusHero extends StatelessWidget {
  final SubscriptionInfo s;
  const _StatusHero(this.s);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (title, sub) = !s.enabled
        ? ('All features unlocked', 'No subscription needed right now')
        : s.isTrial
            ? ('Free trial', '@days days left · ends @date'.trParams({'days': '${s.daysLeft ?? 0}', 'date': s.expiresAt != null ? Fmt.date(s.expiresAt!) : ''}))
            : s.isPremium
                ? (s.planName ?? 'Premium', s.status == 'grace'
                    ? (Platform.isIOS ? 'Payment problem. Update your payment method in your Apple ID settings.' : 'Payment problem. Update your payment method on Google Play.')
                    : (s.autoRenew ? 'Renews on @date' : 'Ends on @date').trParams({'date': s.expiresAt != null ? Fmt.date(s.expiresAt!) : ''}))
                : ('Free plan', 'Upgrade to unlock everything below');
    return HeroPanel(
      child: Row(children: [
        IconTile(s.isPremium ? Icons.workspace_premium_rounded : Icons.lock_open_rounded, color: p.onAccent, bg: p.accent, size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.tr, style: context.text.headlineSmall?.copyWith(color: Colors.white)),
            const SizedBox(height: 2),
            Text(sub.tr, style: TextStyle(color: s.status == 'grace' ? AppColors.plate : p.heroMuted)),
          ]),
        ),
      ]),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final PlanInfo plan;
  final String price;
  final bool selected, current;
  final VoidCallback onTap;
  const _PlanCard({required this.plan, required this.price, required this.selected, required this.current, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final on = selected || current;
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? p.accent : p.line, width: on ? 2 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? p.accent : p.muted),
              const SizedBox(width: 10),
              Expanded(child: Text(plan.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5))),
              if (current) const Pill('Current', tone: Tone.go) else if (plan.isHighlighted) const Pill('Best value', tone: Tone.accent),
            ]),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(price.tr, style: AppTheme.number(context, size: 30)),
              const SizedBox(width: 4),
              Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('/ ${plan.periodLabel}', style: TextStyle(color: p.muted))),
            ]),
            if (plan.description != null) ...[
              const SizedBox(height: 6),
              Text(plan.description!, style: TextStyle(color: p.muted, fontSize: 13.5)),
            ],
            const SizedBox(height: 10),
            for (final e in featureLabels.entries)
              if (_planLine(plan, e.key, e.value) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    const Icon(Icons.check_rounded, size: 18, color: AppColors.go),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_planLine(plan, e.key, e.value)!.tr),
                    ),
                  ]),
                ),
          ]),
        ),
      ),
    );
  }
}

class _FreeNote extends StatelessWidget {
  final PlanInfo free;
  const _FreeNote(this.free);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final v = free.maxVehicles;
    final items = [
      v == 0 ? 'unlimited vehicles' : '$v vehicle${v == 1 ? '' : 's'}',
      'QR sticker and messages',
      if (free.has('internet_call')) 'internet calls',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text('Free plan: @p0.'.trParams({'p0': '${items.join(', ')}'}), style: TextStyle(color: p.muted, fontSize: 13)),
    );
  }
}

/// Plan card ki ek line. null = mat dikhao
String? _planLine(PlanInfo plan, String key, String label) {
  final n = asInt(plan.features[key]);
  switch (key) {
    case 'max_vehicles':
      return n == 0 ? 'Unlimited vehicles' : (n == 1 ? 'Up to 1 vehicle' : 'Up to @n vehicles').trParams({'n': '$n'});
    case 'family':
      return null; // neeche members wali line hi kaafi hai
    case 'max_members':
      if (!plan.has('family')) return null;
      return n == 0 ? 'Unlimited family members' : (n == 1 ? 'Add up to 1 family member' : 'Add up to @n family members').trParams({'n': '$n'});
    case 'max_members_per_vehicle':
      if (!plan.has('family')) return null;
      return n == 0 ? 'Share each vehicle with the whole family' : (n == 1 ? 'Share each vehicle with 1 member' : 'Share each vehicle with @n members').trParams({'n': '$n'});
    default:
      return plan.has(key) ? label : null;
  }
}
