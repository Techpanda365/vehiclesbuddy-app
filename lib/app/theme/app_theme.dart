import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// Design tokens — admin panel jaisi pehchaan:
///   ink navy + road grey + number-plate yellow, Barlow (headings/numbers) + Figtree (body)
/// ---------------------------------------------------------------------------
class AppColors {
  static const ink = Color(0xFF0F1B2D);
  static const ink2 = Color(0xFF1C2B42);
  static const ink3 = Color(0xFF2A3C58);
  static const plate = Color(0xFFF5C400);
  static const plateInk = Color(0xFF1A1400);
  static const go = Color(0xFF12A150);
  static const stop = Color(0xFFD93A3F);
  static const warn = Color(0xFFC77700);
  static const sky = Color(0xFF2F6FED);
  static const indBlue = Color(0xFF1F4FB8);
}

/// User jo accent colour chun sakta hai (Settings > Theme)
class AccentOption {
  final String key;
  final String label;
  final Color color;
  final Color onColor;
  const AccentOption(this.key, this.label, this.color, this.onColor);
}

// VehiclesBuddy ka ek hi brand colour: plate yellow. Badalne ka option band.
const accentOptions = <AccentOption>[
  AccentOption('plate', 'Plate yellow', AppColors.plate, AppColors.plateInk),
];

AccentOption accentByKey(String? key) => accentOptions.first;

/// Light/dark dono ke semantic colours. Widgets mein `context.pal.xxx` se use karo.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color bg; // screen background (road)
  final Color card; // cards
  final Color cardAlt; // inputs, chips background
  final Color line; // borders
  final Color text;
  final Color muted;
  final Color hero; // dark instrument-cluster panels
  final Color heroText;
  final Color heroMuted;
  final Color accent;
  final Color onAccent;
  final Color goSoft, stopSoft, warnSoft, skySoft, accentSoft;

  const AppPalette({
    required this.bg,
    required this.card,
    required this.cardAlt,
    required this.line,
    required this.text,
    required this.muted,
    required this.hero,
    required this.heroText,
    required this.heroMuted,
    required this.accent,
    required this.onAccent,
    required this.goSoft,
    required this.stopSoft,
    required this.warnSoft,
    required this.skySoft,
    required this.accentSoft,
  });

  factory AppPalette.light(AccentOption a) => AppPalette(
        bg: const Color(0xFFF2F4F8),
        card: Colors.white,
        cardAlt: const Color(0xFFF4F6FA),
        line: const Color(0xFFE2E7EF),
        text: const Color(0xFF17233A),
        muted: const Color(0xFF64708A),
        hero: AppColors.ink,
        heroText: Colors.white,
        heroMuted: const Color(0xFF9AA6BC),
        accent: a.color,
        onAccent: a.onColor,
        goSoft: const Color(0xFFE4F5EB),
        stopSoft: const Color(0xFFFCE8E9),
        warnSoft: const Color(0xFFFFF1DB),
        skySoft: const Color(0xFFE8EFFD),
        accentSoft: a.color.withValues(alpha: 0.14),
      );

  factory AppPalette.dark(AccentOption a) => AppPalette(
        bg: const Color(0xFF0B1422),
        card: const Color(0xFF111D30),
        cardAlt: const Color(0xFF172740),
        line: const Color(0xFF22324B),
        text: const Color(0xFFE4E9F2),
        muted: const Color(0xFF93A0B8),
        hero: const Color(0xFF15253D),
        heroText: Colors.white,
        heroMuted: const Color(0xFF9AA6BC),
        accent: a.color,
        onAccent: a.onColor,
        goSoft: const Color(0xFF0E3322),
        stopSoft: const Color(0xFF3C1517),
        warnSoft: const Color(0xFF3A2A0C),
        skySoft: const Color(0xFF14284F),
        accentSoft: a.color.withValues(alpha: 0.18),
      );

  @override
  AppPalette copyWith({Color? accent, Color? onAccent}) => AppPalette(
        bg: bg,
        card: card,
        cardAlt: cardAlt,
        line: line,
        text: text,
        muted: muted,
        hero: hero,
        heroText: heroText,
        heroMuted: heroMuted,
        accent: accent ?? this.accent,
        onAccent: onAccent ?? this.onAccent,
        goSoft: goSoft,
        stopSoft: stopSoft,
        warnSoft: warnSoft,
        skySoft: skySoft,
        accentSoft: accentSoft,
      );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      bg: l(bg, other.bg),
      card: l(card, other.card),
      cardAlt: l(cardAlt, other.cardAlt),
      line: l(line, other.line),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      hero: l(hero, other.hero),
      heroText: l(heroText, other.heroText),
      heroMuted: l(heroMuted, other.heroMuted),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      goSoft: l(goSoft, other.goSoft),
      stopSoft: l(stopSoft, other.stopSoft),
      warnSoft: l(warnSoft, other.warnSoft),
      skySoft: l(skySoft, other.skySoft),
      accentSoft: l(accentSoft, other.accentSoft),
    );
  }
}

extension PaletteX on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static const body = 'Figtree';
  static const display = 'Barlow';

  /// Numbers / amounts ke liye (₹12,400 jaisa) — Barlow
  static TextStyle number(BuildContext c, {double size = 28, Color? color, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontFamily: display, fontSize: size, fontWeight: weight, color: color ?? c.pal.text, height: 1.05, letterSpacing: .2);

  static ThemeData build(Brightness b, AccentOption a) {
    final p = b == Brightness.dark ? AppPalette.dark(a) : AppPalette.light(a);
    final scheme = ColorScheme(
      brightness: b,
      primary: a.color,
      onPrimary: a.onColor,
      secondary: AppColors.ink,
      onSecondary: Colors.white,
      error: AppColors.stop,
      onError: Colors.white,
      surface: p.card,
      onSurface: p.text,
      surfaceContainerHighest: p.cardAlt,
      outline: p.line,
      outlineVariant: p.line,
    );

    final base = ThemeData(useMaterial3: true, brightness: b, colorScheme: scheme, fontFamily: body);
    final tt = base.textTheme.apply(bodyColor: p.text, displayColor: p.text, fontFamily: body);

    TextStyle d(double size, {FontWeight w = FontWeight.w700}) =>
        TextStyle(fontFamily: display, fontSize: size, fontWeight: w, color: p.text, height: 1.1, letterSpacing: .2);

    final radius = BorderRadius.circular(14);
    OutlineInputBorder border(Color c, [double w = 1.2]) =>
        OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));

    return base.copyWith(
      scaffoldBackgroundColor: p.bg,
      extensions: [p],
      textTheme: tt.copyWith(
        displaySmall: d(34),
        headlineMedium: d(28),
        headlineSmall: d(24),
        titleLarge: d(21),
        titleMedium: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
        titleSmall: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
        bodyLarge: tt.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
        bodyMedium: tt.bodyMedium?.copyWith(fontSize: 14.5, height: 1.45),
        bodySmall: tt.bodySmall?.copyWith(fontSize: 12.5, color: p.muted, height: 1.4),
        labelLarge: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: d(22),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: p.line)),
      ),
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: p.muted.withValues(alpha: .8)),
        labelStyle: TextStyle(color: p.muted),
        floatingLabelStyle: TextStyle(color: p.text, fontWeight: FontWeight.w600),
        border: border(p.line),
        enabledBorder: border(p.line),
        focusedBorder: border(b == Brightness.dark ? a.color : AppColors.ink, 1.6),
        errorBorder: border(AppColors.stop),
        focusedErrorBorder: border(AppColors.stop, 1.6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: a.color,
          foregroundColor: a.onColor,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: b == Brightness.dark ? p.cardAlt : AppColors.ink,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(0, 48),
          side: BorderSide(color: p.line, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: b == Brightness.dark ? a.color : AppColors.sky,
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.card,
        selectedColor: b == Brightness.dark ? a.color : AppColors.ink,
        side: BorderSide(color: p.line),
        labelStyle: TextStyle(fontFamily: body, color: p.text, fontWeight: FontWeight.w600, fontSize: 13.5),
        secondaryLabelStyle: TextStyle(fontFamily: body, color: b == Brightness.dark ? a.onColor : Colors.white, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.accentSoft,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontFamily: body,
              fontSize: 12,
              fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
              color: s.contains(WidgetState.selected) ? p.text : p.muted,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) =>
            IconThemeData(color: s.contains(WidgetState.selected) ? p.text : p.muted, size: 24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.line,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: d(22),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(fontFamily: body, color: Colors.white, fontSize: 14.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? a.onColor : null),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? a.color : null),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: b == Brightness.dark ? a.color : AppColors.ink),
      listTileTheme: ListTileThemeData(iconColor: p.muted, textColor: p.text),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
