import 'package:flutter/painting.dart';

import 'tokens.dart';

/// CSS `.disp`, `.num` and the shared body styles ported literally.
///
/// Every display style uses `height` = the CSS unitless line-height and
/// `TextLeadingDistribution.even` so sub-1.0 line heights match CSS
/// half-leading. `letter-spacing` in em is multiplied by the font size.
class CalyxText {
  const CalyxText(this.tokens);

  final CalyxTokens tokens;

  TextStyle _disp(double size, {FontWeight? weight, Color? color, double? height}) {
    return TextStyle(
      fontFamily: tokens.fontDisplay,
      fontWeight: weight ?? tokens.displayWeight,
      fontSize: size,
      letterSpacing: tokens.displayLetterSpacingEm * size,
      height: height ?? tokens.displayLineHeight,
      leadingDistribution: TextLeadingDistribution.even,
      fontFeatures: CalyxTokens.tabular,
      color: color,
    );
  }

  TextStyle disp(double size, {Color? color, FontWeight? weight, double? height}) =>
      _disp(size, color: color, weight: weight, height: height);

  TextStyle num(double size, {FontWeight? weight, Color? color, double? height}) {
    return TextStyle(
      fontFamily: tokens.fontNum,
      fontWeight: weight ?? FontWeight.w400,
      fontSize: size,
      height: height,
      leadingDistribution: TextLeadingDistribution.even,
      fontFeatures: CalyxTokens.tabular,
      letterSpacing: 0,
      color: color,
    );
  }

  TextStyle body(
    double size, {
    FontWeight? weight,
    Color? color,
    double? height,
    double? spacing,
  }) {
    return TextStyle(
      fontFamily: tokens.fontBody,
      fontWeight: weight ?? FontWeight.w400,
      fontSize: size,
      height: height,
      letterSpacing: spacing ?? 0,
      leadingDistribution: TextLeadingDistribution.even,
      color: color,
    );
  }

  /// `.disp` overriding font size with `height: 1` for inline display numbers
  /// nested in body text (`.lcard .nv span` equivalents).
  TextStyle get h1 => _disp(tokens.h1Size);
  TextStyle get topSub => body(14, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get cmdPill => body(15, weight: FontWeight.w500, color: tokens.muted);
  TextStyle get cmdPillKbd => num(11, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get tabLabel => body(11, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get heroLabel => body(13, weight: FontWeight.w700, color: tokens.heroMuted);
  TextStyle get heroTitle => _disp(27);
  TextStyle get heroLine => body(14, weight: FontWeight.w600, color: tokens.heroMuted);
  /// The huge clock on the ringing-alarm screen.
  TextStyle get heroHuge => _disp(64, height: 1);

  TextStyle get heroNext => body(13, weight: FontWeight.w600, color: tokens.heroMuted);
  TextStyle get ringBig => _disp(tokens.ringLabelSize ?? 25);
  TextStyle get ringSmall => body(11, weight: FontWeight.w700, color: tokens.heroMuted);
  TextStyle get shTitle => _disp(19);
  TextStyle get shAction => body(13, weight: FontWeight.w700, color: tokens.accent);
  TextStyle get hours => body(11, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get statBig => _disp(26);
  TextStyle get statSmall => body(12, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get tlTime => num(13, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get tlTitle => body(16, weight: FontWeight.w700, height: 1.2);
  TextStyle get tlSub => body(12.5, weight: FontWeight.w500, color: tokens.muted);
  TextStyle get empty => body(14, weight: FontWeight.w500, height: 1.5, color: tokens.muted);
  TextStyle get taskTitle => body(16, weight: FontWeight.w600, height: 1.25);
  TextStyle get meta => body(12.5, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get pri => body(11.5, weight: FontWeight.w700);
  TextStyle get sbh => body(13, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get theadBig => _disp(tokens.bigSize ?? 76);
  TextStyle get theadP => body(15, weight: FontWeight.w600, height: 1.35);
  TextStyle get theadSmall => body(13, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get seg => body(13, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get segCount => body(11, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get chip => body(13.5, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get mhead => _disp(26);
  TextStyle get dow => body(12, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get dotsMore => body(9, weight: FontWeight.w700, height: 1, color: tokens.muted);
  TextStyle get dayhead => _disp(19);
  TextStyle get dayheadSmall => body(13, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get addBtn => body(13.5, weight: FontWeight.w700, color: tokens.accent);
  TextStyle get pillBtn => body(14, weight: FontWeight.w700);
  TextStyle get irowTime => num(13, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get irowTitle => body(16, weight: FontWeight.w700, height: 1.2);
  TextStyle get irowSub => body(12.5, weight: FontWeight.w500, color: tokens.muted);
  TextStyle get wdSmall => body(11, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get wdBig => tokens.id == 'editorial'
      ? TextStyle(fontFamily: tokens.fontDisplay, fontWeight: FontWeight.w400, fontSize: 19, height: 1)
      : num(19, weight: FontWeight.w600);
  TextStyle get hline => body(11, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get evbTitle => body(13.5, weight: FontWeight.w700, height: 1.2);
  TextStyle get evbSub => body(11.5, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get agdBig => _disp(30);
  TextStyle get agdSmall => body(12, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get tagNow => body(10, weight: FontWeight.w800);
  TextStyle get ghost => body(13.5, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get lcardTop => body(14, weight: FontWeight.w700);
  TextStyle get lcardNum => _disp(62, height: .9);
  TextStyle get lcardLabel => body(12.5, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get lcardFoot => body(12.5, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get cdcTitle => _disp(17);
  TextStyle get cdcSmall => body(13, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get cdcValue => _disp(34);
  TextStyle get cdcEm => body(14, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get miniTop => body(13, weight: FontWeight.w700);
  TextStyle get miniNum => _disp(38);
  TextStyle get miniSmall => body(12, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get cdmEmoji => const TextStyle(fontSize: 26, height: 1);
  TextStyle get cdmBig => _disp(30);
  TextStyle get cdmSmall => body(12.5, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get phead => _disp(26);
  TextStyle get bigNum => _disp(tokens.id == 'editorial' ? 150 : 132, height: .9);
  TextStyle get bigLabel => body(15, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get nextRow => body(13.5, weight: FontWeight.w700);
  TextStyle get mrow => body(14.5, weight: FontWeight.w600);
  TextStyle get chartCol => body(11, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get chartTarget => body(10.5, weight: FontWeight.w700, color: tokens.accent);
  TextStyle get hrowDate => num(15, weight: FontWeight.w700);
  TextStyle get hrowNote => body(12.5, weight: FontWeight.w500, color: tokens.muted);
  TextStyle get hrowCost => num(14, weight: FontWeight.w700, color: tokens.accent);
  TextStyle get btn => body(16, weight: FontWeight.w800);
  TextStyle get shead => _disp(28);
  TextStyle get sheadSmall => body(14, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get fld => body(13, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get inp => body(16, weight: FontWeight.w600);
  TextStyle get ssec => body(13, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get srowTitle => body(15.5, weight: FontWeight.w700);
  TextStyle get srowSmall => body(12.5, weight: FontWeight.w500, color: tokens.muted);
  TextStyle get tcardNum => _disp(30);
  TextStyle get tcardName => body(13, weight: FontWeight.w700);
  TextStyle get about => body(13, weight: FontWeight.w600, height: 1.6, color: tokens.muted);
  TextStyle get aboutTitle => body(20, weight: FontWeight.w700);
  TextStyle get toast => body(14.5, weight: FontWeight.w600);
  TextStyle get welcomeH1 => _disp(tokens.id == 'editorial' ? 60 : 50);
  TextStyle get welcomeP => body(16, weight: FontWeight.w500, height: 1.5, color: tokens.muted);
  TextStyle get welcomeLab => body(13, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get crowTitle => body(15.5, weight: FontWeight.w700);
  TextStyle get crowSub => body(12.5, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get csec => body(12, weight: FontWeight.w700, color: tokens.muted);
  TextStyle get cch => body(12, weight: FontWeight.w700);
  TextStyle get mathBig => _disp(30, color: tokens.accent);
  TextStyle get mathSmall => body(13, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get cfoot => body(12, weight: FontWeight.w600, color: tokens.muted);
  TextStyle get cmdInput => body(18, weight: FontWeight.w600);
  TextStyle get ex => body(13, weight: FontWeight.w600);
}
