import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

/// Razorpay Checkout kholo aur result ka intezaar karo.
/// options = server ka jawab (/payments/razorpay/plan ya /sticker): key_id, order_id, amount, name, description, prefill
/// Return: {order_id, payment_id, signature} ya null (user ne band kiya). Galti par RazorpayError.
class RazorpayPay {
  RazorpayPay._();

  static Future<Map<String, String>?> open(Map<String, dynamic> o) {
    final rzp = Razorpay();
    final done = Completer<Map<String, String>?>();

    void finish() => Future<void>.delayed(const Duration(milliseconds: 300), rzp.clear);

    rzp.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      if (!done.isCompleted) {
        done.complete({'order_id': r.orderId ?? '${o['order_id']}', 'payment_id': r.paymentId ?? '', 'signature': r.signature ?? ''});
      }
      finish();
    });
    rzp.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      if (!done.isCompleted) {
        // code 2 = user ne band kiya (Razorpay.PAYMENT_CANCELLED)
        if (r.code == Razorpay.PAYMENT_CANCELLED) {
          done.complete(null);
        } else {
          done.completeError(RazorpayError(r.message ?? 'Payment failed. You were not charged.'));
        }
      }
      finish();
    });
    rzp.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) {
      // Wallet app khul gaya: result webhook se confirm hoga
      if (!done.isCompleted) done.complete(null);
      finish();
    });

    final prefill = o['prefill'] is Map ? Map<String, dynamic>.from(o['prefill'] as Map) : <String, dynamic>{};
    try {
      rzp.open({
        'key': o['key_id'],
        'order_id': o['order_id'],
        'amount': o['amount'],
        'currency': o['currency'] ?? 'INR',
        'name': o['name'] ?? 'VehiclesBuddy',
        'description': o['description'] ?? '',
        'prefill': prefill,
        'theme': {'color': o['theme_color'] ?? '#F5C400'},
        'retry': {'enabled': true, 'max_count': 2},
        // UPI sabse upar: GPay / PhonePe / Paytm app, UPI ID, aur QR (server bhejta hai; purana server ho to yahi default)
        'config': o['checkout_config'] ?? _upiFirst,
      });
    } catch (e) {
      rzp.clear();
      return Future.error(RazorpayError('Could not open payment. Please try again.'));
    }
    return done.future;
  }
}

const _upiFirst = {
  'display': {
    'blocks': {
      'upi': {
        'name': 'Pay with UPI',
        'instruments': [
          {
            'method': 'upi',
            'flows': ['intent', 'collect', 'qr'],
          },
        ],
      },
    },
    'sequence': ['block.upi'],
    'preferences': {'show_default_blocks': true},
  },
};

class RazorpayError implements Exception {
  final String message;
  RazorpayError(this.message);
  @override
  String toString() => message;
}
