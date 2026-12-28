import 'package:flutter/material.dart';

import '../app/theme/app_theme.dart';

/// VehiclesBuddy ka logo: peeli number plate wala smiley. App mein har jagah yahi.
class PlateMark extends StatelessWidget {
  final double width;
  final bool onDark; // navy background par: border bhi peela
  final double smile; // 0..1, splash animation mein muskaan "banti" hai
  const PlateMark({super.key, this.width = 42, this.onDark = false, this.smile = 1});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 2 / 3,
        child: CustomPaint(painter: _PlatePainter(onDark: onDark, smile: smile)),
      );
}

class _PlatePainter extends CustomPainter {
  final bool onDark;
  final double smile;
  _PlatePainter({required this.onDark, required this.smile});

  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 120;
    final sw = (s.width < 40 ? 8.0 : 7.0) * k;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(4 * k, 4 * k, 112 * k, 72 * k), Radius.circular(14 * k));
    c.drawRRect(body, Paint()..color = AppColors.plate);
    c.drawRRect(body, Paint()
      ..color = onDark ? AppColors.plate : AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(12 * k, 12 * k, 12 * k, 56 * k), Radius.circular(4 * k)), Paint()..color = AppColors.sky);
    final ink = Paint()..color = AppColors.ink;
    c.drawCircle(Offset(52 * k, 32 * k), sw, ink);
    c.drawCircle(Offset(88 * k, 32 * k), sw, ink);
    if (smile <= 0) return;
    final path = Path()
      ..moveTo(50 * k, 50 * k)
      ..quadraticBezierTo(70 * k, 66 * k, 90 * k, 50 * k);
    final paint = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round;
    if (smile >= 1) {
      c.drawPath(path, paint);
    } else {
      for (final m in path.computeMetrics()) {
        c.drawPath(m.extractPath(0, m.length * smile), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PlatePainter old) => old.smile != smile || old.onDark != onDark;
}

/// "vehicles" + "buddy" (logo jaisa)
class BrandWordmark extends StatelessWidget {
  final double size;
  final Color color;
  const BrandWordmark({super.key, this.size = 24, this.color = AppColors.ink});

  @override
  Widget build(BuildContext context) => Text.rich(
        const TextSpan(children: [
          TextSpan(text: 'vehicles', style: TextStyle(fontWeight: FontWeight.w500)),
          TextSpan(text: 'buddy', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        style: TextStyle(fontFamily: AppTheme.display, fontSize: size, color: color, height: 1, letterSpacing: 0),
      );
}
