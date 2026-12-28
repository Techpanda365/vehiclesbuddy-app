import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Google encoded polyline <-> LatLng list (server isi format mein raasta bhejta hai)
class PolylineCodec {
  static List<LatLng> decode(String? s) {
    if (s == null || s.isEmpty) return const [];
    final out = <LatLng>[];
    var i = 0, lat = 0, lng = 0;
    while (i < s.length) {
      for (var k = 0; k < 2; k++) {
        var shift = 0, result = 0, b = 0;
        do {
          b = s.codeUnitAt(i++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20 && i < s.length);
        final d = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
        if (k == 0) {
          lat += d;
        } else {
          lng += d;
        }
      }
      out.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return out;
  }

  /// Saare points dikhane wala box (camera ke liye)
  static LatLngBounds? bounds(Iterable<LatLng> pts) {
    if (pts.isEmpty) return null;
    var s = 90.0, w = 180.0, n = -90.0, e = -180.0;
    for (final p in pts) {
      if (p.latitude < s) s = p.latitude;
      if (p.latitude > n) n = p.latitude;
      if (p.longitude < w) w = p.longitude;
      if (p.longitude > e) e = p.longitude;
    }
    // Ek hi point ho to thoda failao
    if ((n - s).abs() < 0.002) { n += 0.002; s -= 0.002; }
    if ((e - w).abs() < 0.002) { e += 0.002; w -= 0.002; }
    return LatLngBounds(southwest: LatLng(s, w), northeast: LatLng(n, e));
  }
}
