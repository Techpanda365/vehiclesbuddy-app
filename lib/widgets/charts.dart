import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/theme/app_theme.dart';
import '../core/format.dart';
import '../data/models.dart';

/// Category colours ka fallback set (agar backend colour na de)
const _fallback = [
  Color(0xFFF97316), Color(0xFF3B82F6), Color(0xFFEF4444), Color(0xFF8B5CF6),
  Color(0xFF0EA5E9), Color(0xFF14B8A6), Color(0xFFF59E0B), Color(0xFF64748B),
];

Color sliceColor(CategorySlice s, int i) => hexColor(s.color) ?? _fallback[i % _fallback.length];

/// Donut + beech mein total. Tap se koi slice highlight ho jaata hai.
class DonutChart extends StatefulWidget {
  final List<CategorySlice> slices;
  final double size;
  final String centerLabel;
  const DonutChart({super.key, required this.slices, this.size = 170, this.centerLabel = 'Total'});

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final total = widget.slices.fold<double>(0, (a, s) => a + s.total);
    final sel = _sel != null && _sel! < widget.slices.length ? widget.slices[_sel!] : null;

    return GestureDetector(
      onTapUp: (d) => setState(() => _sel = _hit(d.localPosition)),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, t, __) => CustomPaint(
            painter: _DonutPainter(widget.slices, t, _sel, p.cardAlt),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(sel?.name ?? widget.centerLabel, style: TextStyle(color: p.muted, fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                FittedBox(child: Text(Fmt.money(sel?.total ?? total), style: AppTheme.number(context, size: 22))),
                if (sel != null) Text('${sel.percent.toStringAsFixed(0)}%', style: TextStyle(color: p.muted, fontSize: 12)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  int? _hit(Offset pos) {
    final c = Offset(widget.size / 2, widget.size / 2);
    final v = pos - c;
    final r = v.distance;
    if (r < widget.size * .30 || r > widget.size / 2) return null;
    var ang = math.atan2(v.dy, v.dx) + math.pi / 2;
    if (ang < 0) ang += 2 * math.pi;
    final total = widget.slices.fold<double>(0, (a, s) => a + s.total);
    if (total <= 0) return null;
    double acc = 0;
    for (var i = 0; i < widget.slices.length; i++) {
      acc += widget.slices[i].total / total * 2 * math.pi;
      if (ang <= acc) return i == _sel ? null : i;
    }
    return null;
  }
}

class _DonutPainter extends CustomPainter {
  final List<CategorySlice> slices;
  final double t;
  final int? sel;
  final Color track;
  _DonutPainter(this.slices, this.t, this.sel, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .13;
    final rect = Rect.fromLTWH(stroke / 2 + 4, stroke / 2 + 4, size.width - stroke - 8, size.height - stroke - 8);
    canvas.drawArc(rect, 0, 2 * math.pi, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track);

    final total = slices.fold<double>(0, (a, s) => a + s.total);
    if (total <= 0) return;
    double start = -math.pi / 2;
    const gap = 0.025;
    for (var i = 0; i < slices.length; i++) {
      final sweep = slices[i].total / total * 2 * math.pi * t;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i == sel ? stroke + 6 : stroke
        ..strokeCap = StrokeCap.butt
        ..color = sliceColor(slices[i], i).withValues(alpha: sel == null || sel == i ? 1 : .35);
      canvas.drawArc(rect, start + gap / 2, math.max(0, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) => o.t != t || o.sel != sel || o.slices != slices;
}

/// Legend rows below/next to donut
class SliceLegend extends StatelessWidget {
  final List<CategorySlice> slices;
  final int max;
  const SliceLegend({super.key, required this.slices, this.max = 5});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shown = slices.take(max).toList();
    final rest = slices.skip(max).fold<double>(0, (a, s) => a + s.total);
    return Column(children: [
      for (var i = 0; i < shown.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: sliceColor(shown[i], i), borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            Expanded(child: Text(shown[i].name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5))),
            Text(Fmt.compact(shown[i].total), style: AppTheme.number(context, size: 15, weight: FontWeight.w600)),
          ]),
        ),
      if (rest > 0)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: p.line, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            Expanded(child: Text('Others'.tr, style: TextStyle(fontSize: 13.5, color: p.muted))),
            Text(Fmt.compact(rest), style: AppTheme.number(context, size: 15, weight: FontWeight.w600, color: p.muted)),
          ]),
        ),
    ]);
  }
}

/// Mahine-wise bars. Current (last) mahina accent colour mein, tap par value.
class TrendBars extends StatefulWidget {
  final List<MonthPoint> points;
  final double height;
  final bool onDark;
  const TrendBars({super.key, required this.points, this.height = 150, this.onDark = false});

  @override
  State<TrendBars> createState() => _TrendBarsState();
}

class _TrendBarsState extends State<TrendBars> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final pts = widget.points;
    if (pts.isEmpty) return SizedBox(height: widget.height);
    final maxV = pts.map((e) => e.total).fold<double>(0, math.max);
    final selIdx = _sel ?? pts.length - 1;
    final muted = widget.onDark ? p.heroMuted : p.muted;
    final barIdle = widget.onDark ? Colors.white.withValues(alpha: .16) : p.cardAlt;

    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(builder: (_, c) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < pts.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _sel = i),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: pts.length > 8 ? 2 : 5),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: i == selIdx ? 1 : 0,
                        child: FittedBox(
                          child: Text(Fmt.compact(pts[i].total),
                              style: AppTheme.number(context, size: 13, color: widget.onDark ? Colors.white : p.text, weight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: maxV <= 0 ? 0 : pts[i].total / maxV),
                        duration: Duration(milliseconds: 500 + i * 60),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => Container(
                          height: math.max(4, (widget.height - 44) * v),
                          decoration: BoxDecoration(
                            color: i == selIdx ? p.accent : barIdle,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(pts[i].label.split(' ').first,
                          style: TextStyle(fontSize: 11, color: i == selIdx ? (widget.onDark ? Colors.white : p.text) : muted, fontWeight: i == selIdx ? FontWeight.w700 : FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

/// Horizontal share bar (vehicle-wise split)
class ShareBar extends StatelessWidget {
  final String label;
  final double value, percent;
  final Color color;
  final Widget? leading;
  const ShareBar({super.key, required this.label, required this.value, required this.percent, required this.color, this.leading});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Expanded(child: Text(label.tr, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
          Text(Fmt.money(value), style: AppTheme.number(context, size: 16, weight: FontWeight.w600)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: (percent / 100).clamp(0, 1), minHeight: 7, color: color, backgroundColor: p.cardAlt),
        ),
      ]),
    );
  }
}
