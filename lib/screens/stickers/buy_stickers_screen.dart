import 'dart:async';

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
import '../../data/sticker_shop.dart';
import '../../widgets/ui.dart';

/// QR sticker kharido: type (standard / premium / transparent), 1 sticker ya pack of 2 (aage + peeche),
/// kitne, coupon, pata, phir Razorpay (UPI sabse upar). Price, offer aur coupon admin > Sticker shop se.
class BuyStickersScreen extends StatefulWidget {
  const BuyStickersScreen({super.key});
  @override
  State<BuyStickersScreen> createState() => _BuyStickersScreenState();
}

class _BuyStickersScreenState extends State<BuyStickersScreen> {
  StickerCatalog? _cat;
  Object? _error;

  String _style = 'standard';
  String _pack = 'single';
  int _packs = 1;

  final _coupon = TextEditingController();
  String? _appliedCoupon; // server ne maana hua coupon
  String? _couponErr;
  bool _checkingCoupon = false;

  StickerQuote? _quote;
  Timer? _debounce;
  int _seq = 0;

  bool _busy = false;
  StickerQuote? _done;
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
    _debounce?.cancel();
    for (final c in [_coupon, _name, _address, _city, _state, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final c = await StickerShopRepo.catalog();
      if (!mounted) return;
      setState(() {
        _cat = c;
        if (c.products.isNotEmpty && !c.products.any((p) => p.style == _style)) _style = c.products.first.style;
      });
      _requote();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  StickerProduct? get _product => _cat?.products.firstWhereOrNull((p) => p.style == _style);

  /// Type/pack/kitne badalte hi server se total (coupon ke saath, agar laga hai)
  void _requote({bool now = false}) {
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: now ? 0 : 250), () async {
      final my = ++_seq;
      try {
        final q = await StickerShopRepo.quote(style: _style, pack: _pack, packs: _packs, coupon: _appliedCoupon);
        if (mounted && my == _seq) setState(() => _quote = q);
      } on ApiException catch (e) {
        if (!mounted || my != _seq) return;
        // coupon is type/order par nahi chalta: hata ke dobara
        if (e.field('coupon') != null) {
          setState(() {
            _couponErr = e.field('coupon');
            _appliedCoupon = null;
          });
          _requote(now: true);
        }
      } catch (_) {}
    });
  }

  Future<void> _applyCoupon() async {
    final code = _coupon.text.trim().toUpperCase();
    FocusScope.of(context).unfocus();
    if (code.isEmpty) {
      setState(() {
        _appliedCoupon = null;
        _couponErr = null;
      });
      _requote(now: true);
      return;
    }
    setState(() {
      _checkingCoupon = true;
      _couponErr = null;
    });
    try {
      final q = await StickerShopRepo.quote(style: _style, pack: _pack, packs: _packs, coupon: code);
      if (!mounted) return;
      setState(() {
        _appliedCoupon = q.coupon;
        _quote = q;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _couponErr = e.field('coupon') ?? e.message);
    } catch (e) {
      if (mounted) setState(() => _couponErr = 'Could not check the coupon. Try again.'.tr);
    } finally {
      if (mounted) setState(() => _checkingCoupon = false);
    }
  }

  void _removeCoupon() {
    _coupon.clear();
    setState(() {
      _appliedCoupon = null;
      _couponErr = null;
    });
    _requote(now: true);
  }

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _apiErr = null;
    });
    try {
      final order = await StickerShopRepo.order(
        style: _style,
        pack: _pack,
        packs: _packs,
        coupon: _appliedCoupon,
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
      if (mounted) setState(() => _done = _quote);
    } on RazorpayError catch (e) {
      toast(e.message, error: true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _apiErr = e;
          if (e.field('coupon') != null) {
            _couponErr = e.field('coupon');
            _appliedCoupon = null;
          }
        });
      }
      if (e.errors.isEmpty) toast(e.message, error: true);
      if (e.field('coupon') != null) _requote(now: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _err(String k) => _apiErr?.field(k);

  @override
  Widget build(BuildContext context) {
    final c = _cat;
    return Scaffold(
      appBar: AppBar(title: Text('Buy QR stickers'.tr)),
      body: c == null
          ? (_error != null ? ErrorView(error: _error!, onRetry: _load) : const SkeletonList(count: 3, itemHeight: 90))
          : _done != null
              ? _Done(quote: _done!, onBack: () => Get.back())
              : !c.payOnline || c.products.isEmpty
                  ? _Offline(cfg: AppCtrl.to.config.value)
                  : _form(context, c),
    );
  }

  Widget _form(BuildContext context, StickerCatalog c) {
    final p = context.pal;
    final prod = _product ?? c.products.first;
    final q = _quote;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      SectionHead('Choose your sticker'),
      for (final it in c.products) ...[
        _TypeCard(
          product: it,
          selected: it.style == _style,
          onTap: () {
            setState(() => _style = it.style);
            _requote();
          },
        ),
        const SizedBox(height: 10),
      ],
      SectionHead('How many'),
      Row(children: [
        for (final pk in prod.packs) ...[
          Expanded(
            child: _PackCard(
              pack: pk,
              selected: pk.pack == _pack,
              onTap: () {
                setState(() => _pack = pk.pack);
                _requote();
              },
            ),
          ),
          if (pk != prod.packs.last) const SizedBox(width: 10),
        ],
      ]),
      if (_pack == 'pack2')
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Same QR twice: one for the front and one for the rear of the same vehicle.'.tr, style: TextStyle(color: p.muted, fontSize: 12.5)),
        ),
      const SizedBox(height: 10),
      Panel(
        child: Row(children: [
          Expanded(child: Text((_pack == 'pack2' ? 'Number of packs' : 'Number of stickers').tr, style: const TextStyle(fontWeight: FontWeight.w600))),
          IconButton.filledTonal(
            onPressed: _packs > 1 ? () => setState(() { _packs--; _requote(); }) : null,
            icon: const Icon(Icons.remove_rounded),
            tooltip: 'One less'.tr,
          ),
          SizedBox(width: 44, child: Text('$_packs', textAlign: TextAlign.center, style: AppTheme.number(context, size: 22))),
          IconButton.filledTonal(
            onPressed: _packs < c.maxPacks ? () => setState(() { _packs++; _requote(); }) : null,
            icon: const Icon(Icons.add_rounded),
            tooltip: 'One more'.tr,
          ),
        ]),
      ),
      if (c.coupons) ...[
        SectionHead('Coupon code'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextField(
                  controller: _coupon,
                  textCapitalization: TextCapitalization.characters,
                  enabled: _appliedCoupon == null,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')), LengthLimitingTextInputFormatter(30)],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _applyCoupon(),
                  decoration: InputDecoration(labelText: 'Have a coupon?'.tr, errorText: _couponErr, errorMaxLines: 2),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _appliedCoupon != null
                    ? OutlinedButton(onPressed: _removeCoupon, child: Text('Remove'.tr))
                    : FilledButton.tonal(
                        onPressed: _checkingCoupon ? null : _applyCoupon,
                        child: _checkingCoupon ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text('Apply'.tr),
                      ),
              ),
            ]),
            if (_appliedCoupon != null && q?.coupon != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.go, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(q!.couponNote ?? 'Coupon applied'.tr, style: const TextStyle(color: AppColors.go, fontWeight: FontWeight.w600))),
              ]),
            ],
          ]),
        ),
      ],
      SectionHead('Deliver to'),
      Panel(
        child: Column(children: [
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Name'.tr, errorText: _err('name'))),
          const SizedBox(height: 12),
          TextField(controller: _address, maxLines: 2, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'House, street, area'.tr, errorText: _err('address'))),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
      if (q != null)
        Panel(
          child: Column(children: [
            _line(context, '${q.styleName} · ${q.packLabel.tr} × ${q.packs}', '₹${q.subtotal}'),
            if (q.mrpTotal != null && q.mrpTotal! > q.subtotal) _line(context, 'Offer saving'.tr, '−₹${q.mrpTotal! - q.subtotal}', green: true),
            if (q.discount > 0) _line(context, 'Coupon @code'.trParams({'code': q.coupon ?? ''}), '−₹${q.discount}', green: true),
            if (q.shipping > 0) _line(context, 'Delivery'.tr, '₹${q.shipping}'),
            const Divider(),
            _line(context, 'Total · @n sticker@s'.trParams({'n': '${q.stickers}', 's': q.stickers == 1 ? '' : 's'}), '₹${q.total}', bold: true),
          ]),
        ),
      const SizedBox(height: 18),
      BusyButton(
        label: q == null ? 'Pay'.tr : 'Pay ₹@_total'.trParams({'_total': '${q.total}'}),
        icon: Icons.lock_rounded,
        busy: _busy,
        onPressed: q == null ? null : _pay,
      ),
      const SizedBox(height: 8),
      Text('Secure payment by Razorpay: UPI, card or net banking.'.tr, textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 12.5)),
    ]);
  }

  Widget _line(BuildContext context, String a, String b, {bool bold = false, bool green = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: green ? AppColors.go : null))),
          Text(b, style: bold ? AppTheme.number(context, size: 20) : TextStyle(fontWeight: FontWeight.w600, color: green ? AppColors.go : null)),
        ]),
      );
}

/// Ek sticker type ka card (photo, naam, ek line, "from ₹")
class _TypeCard extends StatelessWidget {
  final StickerProduct product;
  final bool selected;
  final VoidCallback onTap;
  const _TypeCard({required this.product, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      selected: selected,
      button: true,
      label: '${product.name}, from ₹${product.fromPrice}',
      child: Material(
        color: selected ? p.accentSoft : p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? (context.isDark ? p.accent : AppColors.ink) : p.line, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                width: 64,
                height: 76,
                decoration: BoxDecoration(color: p.cardAlt, borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.all(4),
                child: product.image == null
                    ? const Icon(Icons.qr_code_2_rounded, size: 36)
                    : Image.network(product.image!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.qr_code_2_rounded, size: 36)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(product.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5))),
                    if (product.badge != null) ...[const SizedBox(width: 8), Pill(product.badge!, tone: Tone.accent, dot: false)],
                  ]),
                  if (product.tagline != null) ...[
                    const SizedBox(height: 3),
                    Text(product.tagline!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontSize: 13, height: 1.3)),
                  ],
                  const SizedBox(height: 4),
                  Text('from ₹@price'.trParams({'price': '${product.fromPrice}'}), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? (context.isDark ? p.accent : AppColors.ink) : p.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 1 sticker / Pack of 2: price, MRP kata hua, % off
class _PackCard extends StatelessWidget {
  final StickerPack pack;
  final bool selected;
  final VoidCallback onTap;
  const _PackCard({required this.pack, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? p.accentSoft : p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? (context.isDark ? p.accent : AppColors.ink) : p.line, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pack.label.tr, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.2)),
              const SizedBox(height: 6),
              Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 6, runSpacing: 2, children: [
                Text('₹${pack.price}', style: AppTheme.number(context, size: 22)),
                if (pack.mrp != null)
                  Text('₹${pack.mrp}', style: TextStyle(color: p.muted, decoration: TextDecoration.lineThrough, fontSize: 13)),
              ]),
              if (pack.offPercent != null) ...[
                const SizedBox(height: 4),
                Pill('@n% off'.trParams({'n': '${pack.offPercent}'}), tone: Tone.go, dot: false),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  final StickerQuote quote;
  final VoidCallback onBack;
  const _Done({required this.quote, required this.onBack});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final qty = quote.stickers;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconTile(Icons.check_rounded, color: AppColors.go, bg: p.goSoft, size: 72),
          const SizedBox(height: 18),
          Text('Order placed'.tr, style: context.text.headlineSmall),
          const SizedBox(height: 6),
          Text('We received your payment for @qty sticker@p1. When it arrives, scan it in the app to link it to your vehicle.'.trParams({'qty': '$qty', 'p1': qty == 1 ? '' : 's'}),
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
        onPressed: () => launchUrl(Uri.parse('https://vehiclesbuddy.com/#stickers'), mode: LaunchMode.externalApplication),
        child: Text('Order on the website'.tr),
      ),
      if (cfg.supportPhone != null) ...[
        const SizedBox(height: 8),
        TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${cfg.supportPhone}')), icon: const Icon(Icons.call_rounded), label: Text('Call @supportPhone'.trParams({'supportPhone': '${cfg.supportPhone}'}))),
      ],
    ]);
  }
}
