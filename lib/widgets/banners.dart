import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/routes.dart';
import '../app/theme/app_theme.dart';
import '../data/models.dart';
import '../data/repo.dart';

/// Banner tap: url -> browser, screen -> app route
Future<void> openBanner(BannerItem b) async {
  MetaRepo.bannerClick(b.id);
  final v = b.actionValue;
  if (v == null || v.isEmpty) return;
  if (b.actionType == 'url') {
    final uri = Uri.tryParse(v);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else if (b.actionType == 'screen') {
    Routes.open(v);
  }
}

/// Sliding banners (auto-scroll). Khaali list -> kuch render nahi (jagah nahi gherta).
class BannerCarousel extends StatefulWidget {
  final List<BannerItem> items;
  final double aspect;
  const BannerCarousel({super.key, required this.items, this.aspect = 12 / 5});

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final _pc = PageController(viewportFraction: 1);
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _t?.cancel();
    if (widget.items.length < 2) return;
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_pc.hasClients) return;
      final next = (_i + 1) % widget.items.length;
      _pc.animateToPage(next, duration: const Duration(milliseconds: 550), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final p = context.pal;
    return Column(children: [
      AspectRatio(
        aspectRatio: widget.aspect,
        child: PageView.builder(
          controller: _pc,
          itemCount: widget.items.length,
          onPageChanged: (i) {
            setState(() => _i = i);
            _start(); // user ne swipe kiya -> timer reset
          },
          itemBuilder: (_, i) => _BannerTile(widget.items[i]),
        ),
      ),
      if (widget.items.length > 1) ...[
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < widget.items.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _i ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == _i ? (context.isDark ? p.accent : AppColors.ink) : p.line, borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      ],
    ]);
  }
}

class _BannerTile extends StatelessWidget {
  final BannerItem b;
  const _BannerTile(this.b);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final hasText = (b.title ?? '').isNotEmpty;
    return GestureDetector(
      onTap: () => openBanner(b),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(fit: StackFit.expand, children: [
          if (b.imageUrl != null)
            CachedNetworkImage(
              imageUrl: b.imageUrl!,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(color: p.cardAlt),
              errorWidget: (_, __, ___) => Container(color: p.hero),
            )
          else
            Container(color: p.hero),
          if (hasText)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xCC0F1B2D), Color(0x000F1B2D)]),
              ),
            ),
          if (hasText)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 90, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(b.title!, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: AppTheme.display, fontWeight: FontWeight.w700, fontSize: 22, color: Colors.white, height: 1.1)),
                if ((b.subtitle ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(b.subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFD7DEEA), fontSize: 13)),
                ],
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Ad slot: chhota banner, "Sponsored" label. Khaali -> kuch nahi.
class AdBanner extends StatelessWidget {
  final List<BannerItem> items;
  const AdBanner({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final p = context.pal;
    // Har baar home khulne par alag ad (agar ek se zyada)
    final b = items[DateTime.now().minute % items.length];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6, top: 18),
        child: Text('Sponsored'.tr, style: TextStyle(fontSize: 11.5, color: p.muted, fontWeight: FontWeight.w600)),
      ),
      AspectRatio(aspectRatio: 3 / 1, child: _BannerTile(b)),
    ]);
  }
}
