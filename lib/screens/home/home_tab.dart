import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../rides/rides_screen.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/banners.dart';
import '../../widgets/charts.dart';
import '../../widgets/plate.dart';
import '../../widgets/ui.dart';
import '../expenses/expense_tile.dart';
import '../shell/shell_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  HomeData? _data;
  Object? _error;
  late final StreamSubscription _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = AppCtrl.to.dataVersion.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await MetaRepo.home();
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
      AppCtrl.to.unread.value = d.unread;
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: d == null
              ? (_error != null ? ListView(children: [const SizedBox(height: 80), ErrorView(error: _error!, onRetry: _load)]) : const _HomeSkeleton())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    _Header(d),
                    for (final v in d.incompleteVehicles) ...[const SizedBox(height: 14), _CompleteDetailsCard(v)],
                    if (d.vehicles > 0) ...[
                      const SizedBox(height: 14),
                      const RideNowCard(compact: true),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: () => Get.toNamed(Routes.rides), child: Text('All rides and analysis'.tr)),
                      ),
                    ],
                    if (d.slider.isNotEmpty) ...[const SizedBox(height: 16), BannerCarousel(items: d.slider)],
                    const SizedBox(height: 16),
                    if (d.vehicles == 0) const _Onboarding() else _SpendHero(d),
                    if (d.subscription.enabled && (d.subscription.isTrial || !d.subscription.isPremium)) ...[
                      const SizedBox(height: 12),
                      _PlanStrip(d.subscription),
                    ],
                    if (d.renewals.isNotEmpty) ...[
                      SectionHead('Needs attention', action: 'All documents', onAction: () => ShellCtrl.to.tab.value = 4),
                      ...d.renewals.map((r) => Padding(padding: const EdgeInsets.only(bottom: 8), child: _RenewalTile(r))),
                    ],
                    AdBanner(items: d.ads),
                    if (d.byCategory.isNotEmpty) ...[
                      SectionHead('Where your money went', action: 'Insights', onAction: () => Get.toNamed(Routes.expenseStats)),
                      _CategoryCard(d.byCategory),
                    ],
                    if (d.vehicleCards.isNotEmpty) ...[
                      SectionHead('My vehicles', action: 'Manage', onAction: () => ShellCtrl.to.tab.value = 1),
                      _VehicleStrip(d.vehicleCards),
                    ],
                    if (d.recent.isNotEmpty) ...[
                      SectionHead('Recent expenses', action: 'See all', onAction: () => ShellCtrl.to.tab.value = 3),
                      Panel(
                        padding: EdgeInsets.zero,
                        child: Column(children: [
                          for (var i = 0; i < d.recent.length; i++) ...[
                            if (i > 0) const Divider(indent: 70),
                            ExpenseTile(d.recent[i], showVehicle: d.vehicles > 1),
                          ],
                        ]),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final HomeData d;
  const _Header(this.d);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final u = AppCtrl.to.user.value;
    return Row(children: [
      GestureDetector(
        onTap: () => Get.toNamed(Routes.profile),
        child: Avatar(url: d.avatarUrl ?? u?.avatarUrl, initials: u?.initials ?? '?', size: 46),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.greeting, style: TextStyle(color: p.muted, fontSize: 13.5)),
          Text((d.userName ?? '').isEmpty ? 'Welcome'.tr : d.userName!.split(' ').first,
              style: context.text.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
      Obx(() {
        final n = AppCtrl.to.unread.value;
        return IconButton.filledTonal(
          style: IconButton.styleFrom(backgroundColor: p.card, side: BorderSide(color: p.line)),
          tooltip: 'Notifications'.tr,
          onPressed: () async {
            await Get.toNamed(Routes.notifications);
            AppCtrl.to.refreshUnread();
          },
          icon: Badge(
            isLabelVisible: n > 0,
            label: Text(n > 99 ? '99+' : '$n'),
            backgroundColor: AppColors.stop,
            child: Icon(Icons.notifications_none_rounded, color: p.text),
          ),
        );
      }),
    ]);
  }
}

/// Dark instrument-cluster: is mahine ka kharcha + trend
class _SpendHero extends StatelessWidget {
  final HomeData d;
  const _SpendHero(this.d);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ch = d.monthChange;
    final up = (ch ?? 0) > 0;

    Widget stat(String label, String value, {VoidCallback? onTap, Color? valueColor}) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label.tr, style: TextStyle(color: p.heroMuted, fontSize: 12)),
                const SizedBox(height: 3),
                Text(value, style: AppTheme.number(context, size: 20, color: valueColor ?? Colors.white)),
              ]),
            ),
          ),
        );

    return GestureDetector(
      onTap: () => Get.toNamed(Routes.expenseStats),
      child: HeroPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Spent in @p0'.trParams({'p0': '${_monthName()}'}), style: TextStyle(color: p.heroMuted, fontSize: 13.5)),
            const Spacer(),
            Obx(() => InkWell(
                  onTap: () => AppCtrl.to.setHideAmounts(!AppCtrl.to.hideAmounts.value),
                  child: Icon(AppCtrl.to.hideAmounts.value ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: p.heroMuted, size: 20),
                )),
          ]),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(Fmt.money(d.thisMonth), style: AppTheme.number(context, size: 44, color: Colors.white)))),
            const SizedBox(width: 10),
            if (ch != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (up ? AppColors.stop : AppColors.go).withValues(alpha: .22),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 14, color: up ? const Color(0xFFFCA5A5) : const Color(0xFF86EFAC)),
                  Text('${ch.abs().toStringAsFixed(0)}%',
                      style: TextStyle(color: up ? const Color(0xFFFCA5A5) : const Color(0xFF86EFAC), fontWeight: FontWeight.w700, fontSize: 12.5)),
                ]),
              ),
          ]),
          Text(ch == null ? 'First month of tracking'.tr : 'vs @p0 last month'.trParams({'p0': '${Fmt.money(d.lastMonth)}'}), style: TextStyle(color: p.heroMuted, fontSize: 12.5)),
          const SizedBox(height: 18),
          TrendBars(points: d.trend, height: 118, onDark: true),
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withValues(alpha: .08)),
          const SizedBox(height: 10),
          Row(children: [
            stat('This year', Fmt.compact(d.thisYear)),
            stat('Vehicles', '${d.vehicles}', onTap: () => ShellCtrl.to.tab.value = 1),
            stat('Doc alerts', '${d.docsExpired + d.docsExpiring}',
                onTap: () => ShellCtrl.to.tab.value = 4,
                valueColor: d.docsExpired > 0 ? const Color(0xFFFCA5A5) : (d.docsExpiring > 0 ? const Color(0xFFFCD34D) : Colors.white)),
          ]),
        ]),
      ),
    );
  }

  String _monthName() => const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][DateTime.now().month - 1].tr;
}

class _Onboarding extends StatelessWidget {
  const _Onboarding();
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return HeroPanel(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const NumberPlate('', size: PlateSize.md, overrideText: 'ADD YOURS'),
        const SizedBox(height: 16),
        Text('Add your first vehicle'.tr, style: context.text.headlineSmall?.copyWith(color: Colors.white)),
        const SizedBox(height: 6),
        Text('Get a QR sticker so people can reach you about your vehicle, without seeing your number.'.tr,
            style: TextStyle(color: p.heroMuted, height: 1.45)),
        const SizedBox(height: 18),
        FilledButton.icon(onPressed: () => Get.toNamed(Routes.vehicleForm), icon: const Icon(Icons.add_rounded), label: Text('Add vehicle'.tr)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Get.toNamed(Routes.scan),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withValues(alpha: .25)), minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: Text('I already have a sticker'.tr),
        ),
      ]),
    );
  }
}

class _RenewalTile extends StatelessWidget {
  final Renewal r;
  const _RenewalTile(this.r);
  @override
  Widget build(BuildContext context) {
    final expired = r.status == 'expired';
    final color = expired ? AppColors.stop : AppColors.warn;
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: () => Get.toNamed(Routes.documentDetail, arguments: r.id),
      child: Row(children: [
        IconTile(Icn.document(r.typeIcon), color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(Fmt.daysLeft(r.daysLeft), style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
        ),
        if (r.vehicleReg != null) NumberPlate(r.vehicleReg!, size: PlateSize.sm),
      ]),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final List<CategorySlice> slices;
  const _CategoryCard(this.slices);
  @override
  Widget build(BuildContext context) => Panel(
        child: Row(children: [
          DonutChart(slices: slices, size: 150, centerLabel: 'This month'),
          const SizedBox(width: 16),
          Expanded(child: SliceLegend(slices: slices, max: 4)),
        ]),
      );
}

class _VehicleStrip extends StatelessWidget {
  final List<Map<String, dynamic>> cards;
  const _VehicleStrip(this.cards);
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: cards.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          if (i == cards.length) {
            return SizedBox(
              width: 120,
              child: Panel(
                onTap: () => Get.toNamed(Routes.vehicleForm),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.add_circle_outline_rounded, color: p.muted, size: 30),
                  const SizedBox(height: 6),
                  Text('Add vehicle'.tr, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
                ]),
              ),
            );
          }
          final v = cards[i];
          return SizedBox(
            width: 220,
            child: Panel(
              onTap: () => Get.toNamed(Routes.vehicleDetail, arguments: asInt(v['id'])),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icn.vehicle(asStr(v['vehicle_type'])), color: p.muted),
                  const Spacer(),
                  if (!asBool(v['has_active_qr'])) const Pill('No QR', tone: Tone.warn),
                ]),
                const Spacer(),
                NumberPlate('${v['reg_number']}', size: PlateSize.sm),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text('${v['display_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13))),
                  Text(Fmt.compact(asDouble(v['this_month_expense'])), style: AppTheme.number(context, size: 16)),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: const [
        Row(children: [Skeleton(height: 46, width: 46, radius: 23), SizedBox(width: 12), Expanded(child: Skeleton(height: 36, radius: 10))]),
        SizedBox(height: 18),
        Skeleton(height: 150, radius: 20),
        SizedBox(height: 16),
        Skeleton(height: 290, radius: 22),
        SizedBox(height: 16),
        Skeleton(height: 70),
        SizedBox(height: 10),
        Skeleton(height: 70),
      ]);
}

/// Sticker se web par activate hui gaadi: sirf number hai, baaki details yahan se
class _CompleteDetailsCard extends StatefulWidget {
  final Map<String, dynamic> v;
  const _CompleteDetailsCard(this.v);
  @override
  State<_CompleteDetailsCard> createState() => _CompleteDetailsCardState();
}

class _CompleteDetailsCardState extends State<_CompleteDetailsCard> {
  bool _opening = false;

  Future<void> _open() async {
    setState(() => _opening = true);
    try {
      final d = await VehicleRepo.detail(asInt(widget.v['id']));
      final r = await Get.toNamed(Routes.vehicleForm, arguments: d.vehicle);
      if (r != null) AppCtrl.to.bumpData();
    } catch (e) {
      toast('$e', error: true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Panel(
      onTap: _opening ? null : _open,
      color: p.accentSoft,
      child: Row(children: [
        NumberPlate('${widget.v['reg_number']}', size: PlateSize.sm),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Complete vehicle details'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
            Text('Brand, model, fuel and photo. Takes 30 seconds.'.tr, style: TextStyle(color: p.muted, fontSize: 13)),
          ]),
        ),
        _opening
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(Icons.chevron_right_rounded, color: p.muted),
      ]),
    );
  }
}

/// Trial ke din / Free plan — Premium screen ka rasta
class _PlanStrip extends StatelessWidget {
  final SubscriptionInfo s;
  const _PlanStrip(this.s);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final days = s.daysLeft ?? 0;
    final (title, sub) = s.isTrial
        ? ('Free trial: $days day${days == 1 ? '' : 's'} left', 'Subscribe to keep expiry alerts and all features')
        : ('You are on the Free plan', 'Unlock expiry alerts, reports and more vehicles');
    return Panel(
      onTap: () => Get.toNamed(Routes.subscription),
      child: Row(children: [
        IconTile(Icons.workspace_premium_rounded, color: p.onAccent, bg: p.accent, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(sub, style: TextStyle(color: p.muted, fontSize: 13)),
          ]),
        ),
        Text('See plans'.tr, style: TextStyle(color: context.isDark ? p.accent : AppColors.sky, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
