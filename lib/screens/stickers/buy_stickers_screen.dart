import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_controller.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api.dart';
import '../../core/razorpay_pay.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/ui.dart';

/// QR sticker kharido: kitne, pata, Razorpay se payment. (Sticker physical cheez hai, isliye Razorpay app mein chalta hai.)
class BuyStickersScreen extends StatefulWidget {
  const BuyStickersScreen({super.key});
  @override
  State<BuyStickersScreen> createState() => _BuyStickersScreenState();
}

class _BuyStickersScreenState extends State<BuyStickersScreen> {
  PayConfig? _cfg;
  Object? _error;
  int _qty = 1;
  bool _busy = false;
  bool _done = false;
  ApiException? _apiErr;

  late final _name = TextEditingController(text: AppCtrl.to.user.value?.name);
  late final _address = TextEditingController(text: AppCtrl.to.user.value?.address);
  late final _city = TextEditingController(text: AppCtrl.to.user.value?.city);
  late final _state = TextEditingController(text: AppCtrl.to.user.value?.state);
  late final _pin = TextEditingController(text: AppCtrl.to.user.value?.pincode);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _city, _state, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = await PaymentRepo.config();
      if (mounted) setState(() => _cfg = c);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  int get _total => (_cfg?.stickerPrice ?? 99) * _qty + (_cfg?.shipping ?? 0);

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _apiErr = null;
    });
    try {
      final order = await PaymentRepo.stickerOrder(
        quantity: _qty,
        name: _name.text.trim(),
        address: _address.text.trim(),
        city: _city.text.trim(),
        state: _state.text.trim(),
        pincode: _pin.text.trim(),
      );
      final res = await RazorpayPay.open(order);
      if (res == null) {
        toast('Payment cancelled. Your order is saved; you can pay again from here.');
        return;
      }
      final (_, msg) = await PaymentRepo.verify(res);
      toast(msg);
      if (mounted) setState(() => _done = true);
    } on RazorpayError catch (e) {
      toast(e.message, error: true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _apiErr = e);
      if (e.errors.isEmpty) toast(e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _err(String k) => _apiErr?.field(k);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = _cfg;
    return Scaffold(
      appBar: AppBar(title: Text('Buy QR stickers'.tr)),
      body: c == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const SkeletonList(count: 3, itemHeight: 90))
          : _done
              ? _Done(qty: _qty, onBack: () => Get.back())
              : !c.stickerPay
                  ? _Offline(cfg: AppCtrl.to.config.value)
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
                      HeroPanel(
                        child: Row(children: [
                          const Icon(Icons.qr_code_2_rounded, size: 46, color: AppColors.plate),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('₹@stickerPrice per sticker'.trParams({'stickerPrice': '${c.stickerPrice}'}), style: AppTheme.number(context, size: 24, color: Colors.white)),
                              Text('One sticker for each vehicle. Weather-proof, delivered to your door.'.tr, style: TextStyle(color: p.heroMuted, fontSize: 13)),
                            ]),
                          ),
                        ]),
                      ),
                      const SectionHead('How many?'),
                      Panel(
                        child: Row(children: [
                          Expanded(child: Text('Stickers'.tr, style: TextStyle(fontWeight: FontWeight.w600))),
                          IconButton.filledTonal(onPressed: _qty > 1 ? () => setState(() => _qty--) : null, icon: const Icon(Icons.remove_rounded)),
                          SizedBox(width: 44, child: Text('$_qty', textAlign: TextAlign.center, style: AppTheme.number(context, size: 22))),
                          IconButton.filledTonal(onPressed: _qty < 50 ? () => setState(() => _qty++) : null, icon: const Icon(Icons.add_rounded)),
                        ]),
                      ),
                      const SectionHead('Deliver to'),
                      Panel(
                        child: Column(children: [
                          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Name'.tr, errorText: _err('name'))),
                          const SizedBox(height: 12),
                          TextField(controller: _address, maxLines: 2, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'House, street, area'.tr, errorText: _err('address'))),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(child: TextField(controller: _city, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'City'.tr, errorText: _err('city')))),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _pin,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                                decoration: InputDecoration(labelText: 'Pincode'.tr, errorText: _err('pincode')),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 12),
                          TextField(controller: _state, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'State (optional)'.tr)),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      Panel(
                        child: Column(children: [
                          _line(context, 'Stickers × $_qty', '₹${c.stickerPrice * _qty}'),
                          if (c.shipping > 0) _line(context, 'Delivery', '₹${c.shipping}'),
                          const Divider(),
                          _line(context, 'Total', '₹$_total', bold: true),
                        ]),
                      ),
                      const SizedBox(height: 18),
                      BusyButton(label: 'Pay ₹@_total'.trParams({'_total': '$_total'}), icon: Icons.lock_rounded, busy: _busy, onPressed: _pay),
                      const SizedBox(height: 8),
                      Text('Secure payment by Razorpay: UPI, card or net banking.'.tr, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12.5)),
                    ]),
    );
  }

  Widget _line(BuildContext context, String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(a.tr, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text(b.tr, style: bold ? AppTheme.number(context, size: 20) : const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

class _Done extends StatelessWidget {
  final int qty;
  final VoidCallback onBack;
  const _Done({required this.qty, required this.onBack});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconTile(Icons.check_rounded, color: AppColors.go, bg: p.goSoft, size: 72),
          const SizedBox(height: 18),
          Text('Order placed'.tr, style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text('We received your payment for @qty sticker@p1. When it arrives, scan it in the app to link it to your vehicle.'.trParams({'qty': '$qty', 'p1': '${qty == 1 ? '' : 's'}'}),
              textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.4)),
          const SizedBox(height: 22),
          FilledButton(onPressed: onBack, child: Text('Done'.tr)),
        ]),
      ),
    );
  }
}

/// Online payment band: website ya dukaan se
class _Offline extends StatelessWidget {
  final AppConfigData cfg;
  const _Offline({required this.cfg});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ListView(padding: const EdgeInsets.all(20), children: [
      IconTile(Icons.storefront_rounded, color: p.onAccent, bg: p.accent, size: 56),
      const SizedBox(height: 16),
      Text('Get a sticker near you'.tr, style: context.text.headlineSmall),
      const SizedBox(height: 6),
      Text('Buy a VehiclesBuddy sticker from a shop or distributor, or order it on our website.'.tr, style: TextStyle(color: p.muted, height: 1.4)),
      const SizedBox(height: 18),
      FilledButton.icon(
        onPressed: () => launchUrl(Uri.parse('https://vehiclesbuddy.com/where-to-buy'), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.place_rounded),
        label: Text('Find a seller near you'.tr),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => launchUrl(Uri.parse('https://vehiclesbuddy.com/#contact'), mode: LaunchMode.externalApplication),
        child: Text('Order on the website'.tr),
      ),
      if (cfg.supportPhone != null) ...[
        const SizedBox(height: 8),
        TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${cfg.supportPhone}')), icon: const Icon(Icons.call_rounded), label: Text('Call @supportPhone'.trParams({'supportPhone': '${cfg.supportPhone}'}))),
      ],
    ]);
  }
}
