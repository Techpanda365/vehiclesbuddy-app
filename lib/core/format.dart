import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'storage.dart';

/// ₹ formatting, dates, plate format, icons — poore app mein ek jaisa
class Fmt {
  static final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  static final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  static final _compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 1);
  static final _num = NumberFormat.decimalPattern('en_IN');

  /// ₹12,450  (paise sirf tab jab hon)
  static String money(num v, {bool exact = false}) {
    if (Store.hideAmounts) return '₹ •••';
    if (exact || v != v.roundToDouble()) return _inr2.format(v);
    return _inr.format(v);
  }

  /// ₹1.2L, ₹45K — chart labels ke liye
  static String compact(num v) => Store.hideAmounts ? '•••' : _compact.format(v).replaceAll('T', 'K');

  static String number(num v) => _num.format(v);

  static String date(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy').format(d);
  static String dateShort(DateTime? d) => d == null ? '' : DateFormat('d MMM').format(d);
  static String apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  static DateTime? parse(String? s) => s == null ? null : DateTime.tryParse(s);
  static String dateStr(String? s) => date(parse(s));

  static String ago(DateTime? d) {
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return dateShort(d);
  }

  /// Day group label: Today / Yesterday / 12 Dec 2026
  static String dayGroup(DateTime d) {
    final now = DateTime.now();
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(d.year, d.month, d.day);
    final diff = a.difference(b).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat(d.year == now.year ? 'EEE, d MMM' : 'd MMM yyyy').format(d);
  }

  /// "MP09AB1234" -> "MP 09 AB 1234"
  static String plate(String reg, {bool mask = false}) {
    final r = reg.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final m = RegExp(r'^([A-Z]{2})(\d{1,2})([A-Z]{0,3})(\d{1,4})$').firstMatch(r);
    if (m != null) {
      final last = mask ? '•' * m.group(4)!.length : m.group(4)!;
      return [m.group(1), m.group(2), m.group(3), last].where((e) => e != null && e.isNotEmpty).join(' ');
    }
    final bh = RegExp(r'^(\d{2})(BH)(\d{4})([A-Z]{1,2})$').firstMatch(r);
    if (bh != null) return '${bh.group(1)} BH ${mask ? '••••' : bh.group(3)} ${bh.group(4)}';
    return r;
  }

  static String daysLeft(int? d) {
    if (d == null) return 'No expiry';
    if (d < 0) return d == -1 ? 'Expired yesterday' : 'Expired ${-d} days ago';
    if (d == 0) return 'Expires today';
    if (d == 1) return 'Expires tomorrow';
    if (d < 60) return '$d days left';
    final months = (d / 30).floor();
    return months < 24 ? '$months months left' : '${(d / 365).floor()} years left';
  }

  static String cap(String? s) => s == null || s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);

  static String fileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}

/// Backend icon keys -> Material icons
class Icn {
  static IconData expense(String? key) => switch (key) {
        'fuel' => Icons.local_gas_station_rounded,
        'service' => Icons.build_circle_rounded,
        'repair' => Icons.handyman_rounded,
        'shield' => Icons.verified_user_rounded,
        'tyre' => Icons.tire_repair_rounded,
        'parts' => Icons.settings_suggest_rounded,
        'wash' => Icons.local_car_wash_rounded,
        'parking' => Icons.local_parking_rounded,
        'toll' => Icons.toll_rounded,
        'fine' => Icons.receipt_long_rounded,
        'bank' => Icons.account_balance_rounded,
        'battery' => Icons.battery_charging_full_rounded,
        'food' => Icons.local_cafe_rounded,
        _ => Icons.more_horiz_rounded,
      };

  static IconData document(String? key) => switch (key) {
        'rc' => Icons.badge_rounded,
        'shield' => Icons.verified_user_rounded,
        'puc' => Icons.eco_rounded,
        'fitness' => Icons.fact_check_rounded,
        'permit' => Icons.assignment_turned_in_rounded,
        'tax' => Icons.request_quote_rounded,
        'toll' => Icons.toll_rounded,
        'license' => Icons.credit_card_rounded,
        _ => Icons.description_rounded,
      };

  static IconData vehicle(String? type) => switch (type) {
        'bike' => Icons.two_wheeler_rounded,
        'scooter' => Icons.electric_scooter_rounded,
        'truck' => Icons.local_shipping_rounded,
        'auto' => Icons.electric_rickshaw_rounded,
        'bus' => Icons.directions_bus_rounded,
        'tractor' => Icons.agriculture_rounded,
        'other' => Icons.commute_rounded,
        _ => Icons.directions_car_filled_rounded,
      };

  static IconData notification(String type) => switch (type) {
        'qr_scan' => Icons.qr_code_scanner_rounded,
        'doc_expiry' => Icons.event_busy_rounded,
        'promo' => Icons.local_offer_rounded,
        _ => Icons.campaign_rounded,
      };
}
