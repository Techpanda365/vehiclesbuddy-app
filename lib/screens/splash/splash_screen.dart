import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/app_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/storage.dart';
import '../../widgets/brand.dart';

/// App khulte hi: navy screen, plate logo aata hai, muskaan banti hai, naam aur
/// "Scan. Alert. Connect." ek-ek karke. Lagbhag 1.7 second, phir Home ya Login.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  Timer? _timer;

  Animation<double> _seg(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  late final _markIn = _seg(0, .38, Curves.easeOutBack);
  late final _smile = _seg(.3, .55);
  late final _word = _seg(.42, .7);
  late final _w1 = _seg(.6, .76);
  late final _w2 = _seg(.7, .86);
  late final _w3 = _seg(.8, .96);
  late final _foot = _seg(.75, 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // "Animations kam karo" (accessibility) ON ho to seedha poora dikhao
      final reduce = MediaQuery.of(context).disableAnimations;
      if (reduce) {
        _c.value = 1;
      } else {
        _c.forward();
      }
      _timer = Timer(Duration(milliseconds: reduce ? 700 : 1750), _go);
    });
  }

  void _go() {
    if (!mounted) return;
    Get.offAllNamed(Store.isLoggedIn ? Routes.home : Routes.login);
    AppCtrl.to.splashDone.value = true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  Widget _fadeUp(Animation<double> a, Widget child, {double dy = 14}) => AnimatedBuilder(
        animation: a,
        builder: (_, __) => Opacity(
          opacity: a.value.clamp(0, 1),
          child: Transform.translate(offset: Offset(0, dy * (1 - a.value)), child: child),
        ),
      );

  Widget _word3(Animation<double> a, String text, Color dot) => _fadeUp(
        a,
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: dot, borderRadius: BorderRadius.circular(2.5))),
          const SizedBox(width: 6),
          Text(text.tr, style: const TextStyle(fontFamily: AppTheme.display, fontWeight: FontWeight.w700, fontSize: 19, color: Colors.white)),
        ]),
        dy: 8,
      );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: AppColors.ink),
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: SafeArea(
          child: Column(children: [
            const Spacer(flex: 5),
            AnimatedBuilder(
              animation: _c,
              builder: (_, __) => Opacity(
                opacity: _markIn.value.clamp(0, 1),
                child: Transform.scale(
                  scale: .55 + .45 * _markIn.value,
                  child: PlateMark(width: 132, onDark: true, smile: _smile.value),
                ),
              ),
            ),
            const SizedBox(height: 26),
            _fadeUp(_word, const BrandWordmark(size: 44, color: Colors.white)),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _word3(_w1, 'Scan.', AppColors.plate),
              const SizedBox(width: 14),
              _word3(_w2, 'Alert.', AppColors.sky),
              const SizedBox(width: 14),
              _word3(_w3, 'Connect.', AppColors.go),
            ]),
            const Spacer(flex: 6),
            _fadeUp(
              _foot,
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Powered by '.tr),
                  TextSpan(text: 'Techpanda IT Services'.tr, style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFC9D1DE))),
                ]),
                style: TextStyle(color: Color(0xFF8A96A8), fontSize: 12.5, fontFamily: AppTheme.body),
              ),
              dy: 6,
            ),
            const SizedBox(height: 22),
          ]),
        ),
      ),
    );
  }
}
