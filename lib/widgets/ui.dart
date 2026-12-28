import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/theme/app_theme.dart';
import '../core/api.dart';

/// Rounded surface with hairline border
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Material(
      color: color ?? p.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: BorderSide(color: p.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Dark "instrument cluster" panel with road-lane stripe at the bottom — app ka signature element
class HeroPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const HeroPanel({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 24)});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        color: p.hero,
        child: Stack(children: [
          Padding(padding: padding, child: child),
          Positioned(left: 0, right: 0, bottom: 0, height: 5, child: CustomPaint(painter: LaneStripe(p.accent))),
        ]),
      ),
    );
  }
}

class LaneStripe extends CustomPainter {
  final Color color;
  LaneStripe(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const dash = 26.0, gap = 16.0;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawRect(Rect.fromLTWH(x, 0, dash, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(LaneStripe old) => old.color != color;
}

/// Section heading with optional action ("See all")
class SectionHead extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;
  const SectionHead(this.title, {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(4, 24, 4, 10)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: Text(title.tr, style: context.text.titleLarge)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!.tr)),
        ]),
      );
}

/// Rounded-square icon with tinted background
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final Color? bg;
  const IconTile(this.icon, {super.key, required this.color, this.size = 42, this.bg});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg ?? color.withValues(alpha: context.isDark ? .22 : .13), borderRadius: BorderRadius.circular(size * .3)),
        child: Icon(icon, color: color, size: size * .52),
      );
}

enum Tone { go, stop, warn, sky, mute, accent }

class Pill extends StatelessWidget {
  final String text;
  final Tone tone;
  final bool dot;
  const Pill(this.text, {super.key, this.tone = Tone.mute, this.dot = true});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (Color bg, Color fg) = switch (tone) {
      Tone.go => (p.goSoft, AppColors.go),
      Tone.stop => (p.stopSoft, AppColors.stop),
      Tone.warn => (p.warnSoft, AppColors.warn),
      Tone.sky => (p.skySoft, AppColors.sky),
      Tone.accent => (p.accentSoft, context.isDark ? p.accent : AppColors.ink),
      Tone.mute => (p.cardAlt, p.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[Container(width: 6, height: 6, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)), const SizedBox(width: 5)],
        Text(text.tr, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Document status -> pill
Pill docStatusPill(String status, {String? label}) => switch (status) {
      'expired' => Pill(label ?? 'Expired', tone: Tone.stop),
      'expiring_soon' => Pill(label ?? 'Expiring soon', tone: Tone.warn),
      'valid' => Pill(label ?? 'Valid', tone: Tone.go),
      _ => Pill(label ?? 'No expiry', tone: Tone.mute),
    };

class Avatar extends StatelessWidget {
  final String? url;
  final String initials;
  final double size;
  const Avatar({super.key, this.url, required this.initials, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle, border: Border.all(color: p.card, width: 2)),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: url == null
          ? Text(initials, style: TextStyle(fontFamily: AppTheme.display, fontWeight: FontWeight.w700, fontSize: size * .38, color: p.onAccent))
          : CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover, width: size, height: size,
              errorWidget: (_, __, ___) => Text(initials, style: TextStyle(color: p.onAccent, fontWeight: FontWeight.w700))),
    );
  }
}

/// Empty screen = invitation to act
class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyView({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(28)),
            child: Icon(icon, size: 40, color: context.isDark ? p.accent : AppColors.ink),
          ),
          const SizedBox(height: 18),
          Text(title.tr, style: context.text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message.tr, style: TextStyle(color: p.muted, height: 1.45), textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded),
              label: Text(actionLabel!.tr),
              style: FilledButton.styleFrom(minimumSize: const Size(200, 50)),
            ),
          ],
        ]),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final net = error is ApiException && (error as ApiException).isNetwork;
    return Center(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          EmptyView(
            icon: net ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
            title: net ? 'You\'re offline'.tr : 'Couldn\'t load this'.tr,
            message: error.toString(),
          ),
          OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: Text('Try again'.tr)),
        ]),
      ),
    );
  }
}

/// Pulsing placeholder blocks while loading
class Skeleton extends StatefulWidget {
  final double height;
  final double radius;
  final double? width;
  const Skeleton({super.key, this.height = 72, this.radius = 18, this.width});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return FadeTransition(
      opacity: Tween(begin: .45, end: 1.0).animate(_c),
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(color: p.cardAlt, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int count;
  final double itemHeight;
  const SkeletonList({super.key, this.count = 6, this.itemHeight = 76});
  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Skeleton(height: itemHeight),
      );
}

/// Button jo loading par spinner dikhata hai
class BusyButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool dark;
  const BusyButton({super.key, required this.label, required this.busy, this.onPressed, this.icon, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
            Text(label.tr),
          ]);
    if (dark) return ElevatedButton(onPressed: busy ? null : onPressed, child: child);
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: context.pal.onAccent))
          : child,
    );
  }
}

/// Small key/value row for detail screens
class InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final IconData? icon;
  const InfoRow(this.label, this.value, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[Icon(icon, size: 18, color: p.muted), const SizedBox(width: 10)],
        SizedBox(width: 128, child: Text(label.tr, style: TextStyle(color: p.muted))),
        Expanded(child: Text(value!, style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// Confirm dialog
Future<bool> confirmDialog(BuildContext context, {required String title, required String message, String confirm = 'Delete', bool danger = true}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title.tr),
      content: Text(message.tr),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel'.tr)),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.stop, foregroundColor: Colors.white, minimumSize: const Size(96, 44)) : FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          child: Text(confirm.tr),
        ),
      ],
    ),
  );
  return r == true;
}
