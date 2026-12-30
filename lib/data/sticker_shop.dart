import '../core/api.dart';
import 'models.dart';

/// Sticker shop: 3 type (standard / premium / transparent), 1 sticker ya pack of 2, offer, coupon.
/// Server: GET /stickers/catalog, POST /stickers/quote, POST /payments/razorpay/sticker

class StickerPack {
  final String pack; // single | pack2
  final String label;
  final int stickers, price;
  final int? mrp, offPercent;
  const StickerPack({required this.pack, required this.label, required this.stickers, required this.price, this.mrp, this.offPercent});
  factory StickerPack.fromJson(Map<String, dynamic> j) => StickerPack(
        pack: '${j['pack']}',
        label: '${j['label'] ?? ''}',
        stickers: asInt(j['stickers'], 1),
        price: asInt(j['price']),
        mrp: asIntN(j['mrp']),
        offPercent: asIntN(j['off_percent']),
      );
}

class StickerProduct {
  final String style, name;
  final String? tagline, image, badge;
  final List<String> points;
  final List<StickerPack> packs;
  const StickerProduct({required this.style, required this.name, this.tagline, this.image, this.badge, this.points = const [], this.packs = const []});
  factory StickerProduct.fromJson(Map<String, dynamic> j) => StickerProduct(
        style: '${j['style']}',
        name: '${j['name'] ?? ''}',
        tagline: asStr(j['tagline']),
        image: asStr(j['image']),
        badge: asStr(j['badge']),
        points: (j['points'] is List ? j['points'] as List : const []).map((e) => '$e').toList(),
        packs: asList(j['packs']).map(StickerPack.fromJson).toList(),
      );

  StickerPack pack(String p) => packs.firstWhere((x) => x.pack == p, orElse: () => packs.first);
  int get fromPrice => packs.isEmpty ? 0 : packs.first.price;
}

class StickerCatalog {
  final List<StickerProduct> products;
  final int shipping, maxPacks;
  final bool payOnline, coupons;
  const StickerCatalog({this.products = const [], this.shipping = 0, this.maxPacks = 50, this.payOnline = false, this.coupons = false});
  factory StickerCatalog.fromJson(Map<String, dynamic> j) => StickerCatalog(
        products: asList(j['products']).map(StickerProduct.fromJson).toList(),
        shipping: asInt(j['shipping']),
        maxPacks: asInt(j['max_packs'], 50),
        payOnline: asBool(j['pay_online']),
        coupons: asBool(j['coupons']),
      );
}

/// Server ka hisaab
class StickerQuote {
  final String styleName, packLabel;
  final int packs, stickers, subtotal, discount, shipping, total;
  final int? mrpTotal;
  final String? coupon, couponNote;
  const StickerQuote({
    required this.styleName,
    required this.packLabel,
    required this.packs,
    required this.stickers,
    required this.subtotal,
    required this.discount,
    required this.shipping,
    required this.total,
    this.mrpTotal,
    this.coupon,
    this.couponNote,
  });
  factory StickerQuote.fromJson(Map<String, dynamic> j) => StickerQuote(
        styleName: '${j['style_name'] ?? ''}',
        packLabel: '${j['pack_label'] ?? ''}',
        packs: asInt(j['packs'], 1),
        stickers: asInt(j['stickers'], 1),
        subtotal: asInt(j['subtotal']),
        discount: asInt(j['discount']),
        shipping: asInt(j['shipping']),
        total: asInt(j['total']),
        mrpTotal: asIntN(j['mrp_total']),
        coupon: asStr(j['coupon']),
        couponNote: asStr(j['coupon_note']),
      );
}

class StickerShopRepo {
  static Future<StickerCatalog> catalog() async => StickerCatalog.fromJson(asMap((await Api.I.get('/stickers/catalog')).data));

  /// Coupon galat ho to ApiException (field 'coupon')
  static Future<StickerQuote> quote({required String style, required String pack, required int packs, String? coupon}) async =>
      StickerQuote.fromJson(asMap((await Api.I.post('/stickers/quote', data: {
        'sticker_style': style,
        'pack': pack,
        'packs': packs,
        if (coupon != null && coupon.isNotEmpty) 'coupon': coupon,
      })).data));

  /// Order + Razorpay checkout options
  static Future<Map<String, dynamic>> order({
    required String style,
    required String pack,
    required int packs,
    String? coupon,
    required String name,
    required String address,
    required String city,
    String? state,
    required String pincode,
  }) async =>
      asMap((await Api.I.post('/payments/razorpay/sticker', data: {
        'sticker_style': style,
        'pack': pack,
        'packs': packs,
        if (coupon != null && coupon.isNotEmpty) 'coupon': coupon,
        'name': name,
        'address': address,
        'city': city,
        if (state != null && state.isNotEmpty) 'state': state,
        'pincode': pincode,
      })).data);
}
