import 'package:flutter/painting.dart';

/// One-to-one mirror of the CSS custom properties declared for each
/// `[data-theme="..."]` block in `reference/reference-ui.html`.
///
/// Every field carries the CSS name it comes from so the mapping stays
/// auditable. 1 CSS px == 1 Flutter logical px.
class CalyxTokens {
  const CalyxTokens({
    required this.id,
    required this.name,
    required this.stage,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.line,
    required this.hair,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.k1,
    required this.k2,
    required this.k3,
    required this.k4,
    required this.k5,
    required this.hi,
    required this.md,
    required this.lo,
    required this.rLg,
    required this.rMd,
    required this.rSm,
    required this.rPill,
    required this.rFab,
    required this.rChk,
    required this.bw,
    required this.shadows,
    required this.fontDisplay,
    required this.fontBody,
    required this.fontNum,
    required this.displayWeight,
    required this.displayUppercase,
    required this.displayLetterSpacingEm,
    required this.displayLineHeight,
    required this.iconWidth,
    required this.iconSquareCap,
    required this.heroBg,
    required this.heroInk,
    required this.heroMuted,
    required this.heroTrack,
    required this.heroRing,
    required this.heroRingGlow,
    required this.navBg,
    required this.pillBg,
    required this.pillInk,
    required this.segBg,
    required this.segThumb,
    required this.segOn,
    required this.backdrop,
    required this.pad,
    required this.ibtnRadius,
    required this.fabRadiusMode,
    required this.fabShadow,
    required this.tabsThumbRadius,
    required this.cmdPillRadius,
    required this.btnRadius,
    required this.mheadNavRadius,
    required this.segThumbShadow,
    required this.tabIndicatorRadius,
    required this.wdRadius,
    required this.evbBackground,
    required this.h1Size,
    required this.ringLabelSize,
    required this.bigSize,
    required this.dayNumberStyle,
    required this.dotsSquare,
    required this.tlDotSquare,
    required this.chkRadius,
    required this.priBorder,
    required this.chartBarBorder,
    required this.toastRadius,
    required this.tgKnobColor,
    required this.grabColor,
    required this.thumbKind,
    required this.lcardDueTrack,
  });

  final String id;
  final String name;

  // Palette ---------------------------------------------------------------
  final Color stage;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color text;
  final Color muted;
  final Color line;
  final Color hair;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color k1;
  final Color k2;
  final Color k3;
  final Color k4;
  final Color k5;
  final Color hi;
  final Color md;
  final Color lo;

  // Radii -----------------------------------------------------------------
  final double rLg;
  final double rMd;
  final double rSm;
  final double rPill;
  final double rFab;
  final double rChk; // negative value means 50% (a circle/stadium)
  final double bw;
  final List<BoxShadow> shadows;

  // Type ------------------------------------------------------------------
  final String fontDisplay;
  final String fontBody;
  final String fontNum;
  final FontWeight displayWeight;
  final bool displayUppercase;
  final double displayLetterSpacingEm;
  final double displayLineHeight;
  final double iconWidth;
  final bool iconSquareCap;

  // Hero ------------------------------------------------------------------
  final Color heroBg;
  final Color heroInk;
  final Color heroMuted;
  final Color heroTrack;
  final Color heroRing;
  final List<BoxShadow> heroRingGlow;

  // Navigation / segmented --------------------------------------------------
  final Color navBg;
  final Color pillBg;
  final Color pillInk;
  final Color segBg;
  final Color segThumb;
  final Color segOn;
  final Color backdrop;
  final double pad;

  // Per-theme overrides of shared components ---------------------------------
  final double? ibtnRadius; // calm/friendly 16, friendly 50%
  final bool fabRadiusMode; // focus uses r-fab plus glow
  final List<BoxShadow>? fabShadow;
  final double? tabsThumbRadius; // friendly 22
  final double? cmdPillRadius; // calm 18
  final double? btnRadius; // calm 18
  final double? mheadNavRadius; // calm 13
  final List<BoxShadow>? segThumbShadow; // editorial none
  final double? tabIndicatorRadius;
  final double? wdRadius; // calm 14
  final Color? evbBackground; // editorial white, focus k18+surface
  final double h1Size; // 38 / 44 / 34 / 38
  final double? ringLabelSize; // editorial 30 vs 25
  final double? bigSize; // editorial 88 vs 76 (task header big)
  final TextStyle Function(CalyxTokens, double size) dayNumberStyle;
  final bool dotsSquare; // editorial
  final bool tlDotSquare; // editorial
  final double? chkRadius; // fixed per theme
  final bool priBorder; // editorial
  final bool chartBarBorder; // editorial
  final double? toastRadius; // editorial 0
  final Color? tgKnobColor; // editorial text
  final Color grabColor; // hair, editorial text
  final String thumbKind; // used for theme card previews
  final Color lcardDueTrack; // rgba white .3 for due cards

  bool get isDark => bg.computeLuminance() < 0.4;

  Color ck(int k) {
    switch (k) {
      case 2:
        return k2;
      case 3:
        return k3;
      case 4:
        return k4;
      case 5:
        return k5;
      default:
        return k1;
    }
  }

  Color priColor(String? pri) {
    switch (pri) {
      case 'high':
        return hi;
      case 'low':
        return lo;
      default:
        return md;
    }
  }

  double radius(double r) => r < 0 ? rPill : r;

  static const List<FontFeature> tabular = <FontFeature>[FontFeature.tabularFigures()];

  // Common CSS color-mix() helpers ------------------------------------------
  /// color-mix(in srgb, color p%, transparent)
  static Color mixTransparent(Color color, double pct) =>
      color.withValues(alpha: pct / 100);

  /// color-mix(in srgb, color p%, other)
  static Color mix(Color color, double pct, Color other) =>
      Color.lerp(other, color, pct / 100)!;

  static const double kDashOffsetStart = 0;
}
