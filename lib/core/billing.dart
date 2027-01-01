import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show BillingChoiceMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../app/app_controller.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'api.dart';
import 'razorpay_pay.dart';

/// Google Play subscription.
///
///   1. Admin > Plans mein har paid plan ka "Play product ID" (jaise premium_monthly)
///   2. Play Console mein wahi product ID ka subscription + ek base plan
///   3. App: buy() -> Google ka payment sheet -> purchaseStream -> token server ko (/subscription/play)
///      -> server Google se check karke Premium chalu karta hai -> completePurchase (acknowledge)
///
/// Razorpay (India, Google "user choice billing"): admin "Plans in the app with Razorpay" on kare
/// to Google ka payment sheet pehle ek choice screen dikhata hai: Google Play ya Razorpay.
/// Razorpay chuna -> userChoiceDetailsStream (externalTransactionToken) -> hamara order -> Razorpay Checkout
/// -> server verify -> plan chalu + server Google ko transaction report karta hai.
///
/// iPhone: App Store subscription. Admin > Plans mein "App Store product ID" (App Store Connect jaisa),
/// buy() -> Apple ka payment sheet -> purchaseStream -> transaction ID server ko (/subscription/apple)
/// -> server Apple se check karke Premium chalu -> completePurchase (finishTransaction).
/// iPhone par Razorpay se plan nahi (Apple ka niyam); sticker (physical) ke liye Razorpay theek hai.
class Billing {
  Billing._();
  static final Billing I = Billing._();

  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  final available = false.obs;
  final busy = false.obs; // payment sheet / verify chal raha hai
  final products = <String, ProductDetails>{}.obs; // productId -> details (Play ki local price ke saath)

  bool get supported => Platform.isAndroid || Platform.isIOS;

  /// Is phone ka store: product ID aur naam
  String? productIdOf(PlanInfo p) => Platform.isIOS ? p.appleProductId : p.playProductId;
  String get storeName => Platform.isIOS ? 'App Store' : 'Google Play';
  String get accountName => Platform.isIOS ? 'Apple ID' : 'Google account';

  // Google user choice billing (Play ya Razorpay)
  bool _choiceOn = false;
  StreamSubscription<GooglePlayUserChoiceDetails>? _choiceSub;
  List<PlanInfo> _plans = const [];

  /// Login ke baad ek baar (purani pending purchases bhi yahin aati hain)
  Future<void> init() async {
    if (!supported || _sub != null) return;
    try {
      available.value = await _iap.isAvailable();
      if (!available.value) return;
      _sub = _iap.purchaseStream.listen(_onPurchases, onError: (e) => debugPrint('Billing stream error: $e'));
    } catch (e) {
      debugPrint('Billing init failed: $e');
    }
  }

  Future<void> loadProducts(List<PlanInfo> plans, {bool razorpay = false}) async {
    _plans = plans;
    if (!available.value) return;
    if (Platform.isAndroid) await _setChoice(razorpay);
    final ids = plans.map(productIdOf).whereType<String>().where((e) => e.isNotEmpty).toSet();
    if (ids.isEmpty) return;
    try {
      final r = await _iap.queryProductDetails(ids);
      final map = <String, ProductDetails>{};
      for (final d in r.productDetails) {
        // Ek product ke kai entries (base plan + offers) aate hain. Base plan (offerId == null) lo.
        if (d is GooglePlayProductDetails) {
          final offers = d.productDetails.subscriptionOfferDetails;
          final i = d.subscriptionIndex;
          final isBase = offers == null || i == null || i >= offers.length || offers[i].offerId == null;
          if (isBase || !map.containsKey(d.id)) map[d.id] = d;
        } else {
          map.putIfAbsent(d.id, () => d);
        }
      }
      products.assignAll(map);
      if (r.notFoundIDs.isNotEmpty) debugPrint('$storeName products not found: ${r.notFoundIDs}');
    } catch (e) {
      debugPrint('queryProductDetails failed: $e');
    }
  }

  /// Price store se (user ki currency), na mile to admin wali
  String priceFor(PlanInfo p) => products[productIdOf(p)]?.price ?? '₹${p.price}';

  Future<void> buy(PlanInfo plan, {String? accountRef}) async {
    if (!supported) return toast('Subscriptions are not available on this device.');
    if (!available.value) return toast('@store is not available on this phone.'.trParams({'store': storeName}), error: true);
    final d = products[productIdOf(plan)];
    if (d == null) return toast('This plan is not available on @store yet. Please try again later.'.trParams({'store': storeName}), error: true);
    busy.value = true;
    try {
      // applicationUserName -> Google "obfuscatedAccountId": server check karta hai ki purchase isi account ki hai
      await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: d, applicationUserName: accountRef));
    } catch (e) {
      busy.value = false;
      toast('Could not open @store. Please try again.'.trParams({'store': storeName}), error: true);
    }
  }

  Future<void> restore() async {
    if (!supported || !available.value) return toast('@store is not available on this phone.'.trParams({'store': storeName}), error: true);
    busy.value = true;
    _restoring = <Map<String, String>>[];
    await _iap.restorePurchases();
    // Restore ke results stream par aate hain; thoda ruk kar ek saath server ko
    Future.delayed(const Duration(seconds: 3), () async {
      final list = _restoring ?? [];
      _restoring = null;
      if (list.isEmpty) {
        busy.value = false;
        return toast('No subscription found on this @account.'.trParams({'account': accountName}));
      }
      try {
        final (info, msg) = Platform.isIOS
            ? await SubscriptionRepo.restoreApple(list.map((e) => e['transaction_id'] ?? '').where((e) => e.isNotEmpty).toList())
            : await SubscriptionRepo.restore(list);
        _apply(info);
        toast(msg);
      } on ApiException catch (e) {
        toast(e.message, error: true);
      } finally {
        busy.value = false;
      }
    });
  }

  List<Map<String, String>>? _restoring;

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          busy.value = true;
          toast(Platform.isIOS ? 'Payment is pending. Premium starts as soon as Apple confirms it.' : 'Payment is pending. Premium starts as soon as Google confirms it.');
          break;
        case PurchaseStatus.canceled:
          busy.value = false;
          break;
        case PurchaseStatus.error:
          busy.value = false;
          toast(p.error?.message ?? 'Payment failed. You were not charged.', error: true);
          break;
        case PurchaseStatus.restored:
          _restoring?.add(Platform.isIOS
              ? {'product_id': p.productID, 'transaction_id': p.purchaseID ?? ''}
              : {'product_id': p.productID, 'purchase_token': p.verificationData.serverVerificationData});
          break;
        case PurchaseStatus.purchased:
          await _verify(p);
          break;
      }
      // Store ko "mil gaya" batana zaroori (Google: 3 din mein nahi to refund; Apple: warna baar baar aata hai)
      if (p.pendingCompletePurchase && p.status != PurchaseStatus.purchased) {
        await _iap.completePurchase(p);
      }
    }
  }

  Future<void> _verify(PurchaseDetails p) async {
    try {
      final (info, msg) = Platform.isIOS
          ? await SubscriptionRepo.verifyApple(p.purchaseID ?? '')
          : await SubscriptionRepo.verifyPlay(p.productID, p.verificationData.serverVerificationData);
      _apply(info);
      toast(msg);
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    } on ApiException catch (e) {
      // Server check fail: complete NAHI karte, taaki next app open par phir try ho
      toast(e.isNetwork ? 'Payment done. We will activate Premium when you are back online.' : e.message, error: !e.isNetwork);
    } finally {
      busy.value = false;
    }
  }

  void _apply(SubscriptionInfo info) {
    AppCtrl.to.subscription.value = info;
    AppCtrl.to.bumpData();
  }

  /// Billing client ko "user choice" mode mein (ya wapas sirf Play). Product query se pehle.
  Future<void> _setChoice(bool on) async {
    if (!Platform.isAndroid || on == _choiceOn) return;
    try {
      final add = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      await add.setBillingChoice(on ? BillingChoiceMode.userChoiceBilling : BillingChoiceMode.playBillingOnly);
      _choiceOn = on;
      if (on) _choiceSub ??= add.userChoiceDetailsStream.listen(_onUserChoice, onError: (e) => debugPrint('User choice error: $e'));
    } catch (e) {
      // Enrollment nahi hua / purana Play Store: sirf Google Play chalega
      debugPrint('User choice billing not available: $e');
      _choiceOn = false;
    }
  }

  /// Google ke choice screen par user ne Razorpay chuna
  Future<void> _onUserChoice(GooglePlayUserChoiceDetails d) async {
    final pid = d.products.isNotEmpty ? d.products.first.id : null;
    final plan = _plans.firstWhereOrNull((p) => p.playProductId == pid);
    if (plan == null) {
      busy.value = false;
      return toast('This plan is not available right now. Please try again.', error: true);
    }
    await payWithRazorpay(plan, externalToken: d.externalTransactionToken);
  }

  /// Razorpay Checkout -> server verify -> plan chalu
  Future<void> payWithRazorpay(PlanInfo plan, {String? externalToken}) async {
    busy.value = true;
    try {
      final order = await PaymentRepo.planOrder(plan.code, externalToken: externalToken);
      final res = await RazorpayPay.open(order);
      if (res == null) {
        toast('Payment cancelled. You were not charged.');
        return;
      }
      final (data, msg) = await PaymentRepo.verify(res);
      if (data['subscription'] is Map) _apply(SubscriptionInfo.fromJson(asMap(data['subscription'])));
      toast(msg);
    } on RazorpayError catch (e) {
      toast(e.message, error: true);
    } on ApiException catch (e) {
      toast(e.isNetwork ? 'Payment done? We will activate your plan as soon as you are back online.' : e.message, error: true);
      AppCtrl.to.refreshSubscription(); // webhook se ho gaya ho to
    } finally {
      busy.value = false;
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
    _choiceSub?.cancel();
    _choiceSub = null;
  }
}
