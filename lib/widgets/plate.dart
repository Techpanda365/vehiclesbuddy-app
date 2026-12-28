import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/theme/app_theme.dart';
import '../core/format.dart';

enum PlateSize { sm, md, lg }

/// Indian number plate — app ki pehchaan. Safed plate, kaala border, left mein neeli IND patti.
class NumberPlate extends StatelessWidget {
  final String reg;
  final PlateSize size;
  final bool mask;
  final String? overrideText;

  const NumberPlate(this.reg, {super.key, this.size = PlateSize.md, this.mask = false, this.overrideText});

  @override
  Widget build(BuildContext context) {
    final (double font, double pad, double border, double radius, double ind) = switch (size) {
      PlateSize.sm => (13.0, 6.0, 1.6, 5.0, 12.0),
      PlateSize.md => (17.0, 9.0, 2.0, 7.0, 16.0),
      PlateSize.lg => (30.0, 14.0, 3.0, 10.0, 26.0),
    };
    final text = overrideText ?? Fmt.plate(reg, mask: mask);

    return Semantics(
      label: 'Vehicle number @reg'.trParams({'reg': '$reg'}),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0xFF111111), width: border),
          boxShadow: context.isDark ? [BoxShadow(color: Colors.white.withValues(alpha: .12), spreadRadius: 1)] : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - border / 2),
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: ind,
                  color: AppColors.indBlue,
                  padding: EdgeInsets.only(bottom: size == PlateSize.sm ? 1 : 3),
                  alignment: Alignment.bottomCenter,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: ind * .45,
                        height: ind * .45,
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1)),
                      ),
                      SizedBox(height: size == PlateSize.sm ? 0 : 2),
                      Text('IND',
                          style: TextStyle(
                              color: Colors.white, fontSize: ind * .36, fontWeight: FontWeight.w700, height: 1, fontFamily: AppTheme.body)),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad * .35),
                  child: Text(
                    text,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.display,
                      fontWeight: FontWeight.w700,
                      fontSize: font,
                      color: const Color(0xFF111111),
                      letterSpacing: size == PlateSize.lg ? 2.5 : 1.2,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
