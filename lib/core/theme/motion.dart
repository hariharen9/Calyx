import 'package:flutter/animation.dart';

/// Curves and durations ported from the mock's CSS.
class Motion {
  // --ease: cubic-bezier(.22,.9,.3,1)
  static const Curve ease = Cubic(.22, .9, .3, 1);

  // --spring: cubic-bezier(.34,1.5,.5,1)
  static const Curve spring = Cubic(.34, 1.5, .5, 1);

  // theme reveal cubic-bezier(.4,0,.2,1)
  static const Curve reveal = Cubic(.4, 0, .2, 1);

  static const Duration press = Duration(milliseconds: 220);
  static const Duration stagger = Duration(milliseconds: 550);
  static const Duration staggerStep = Duration(milliseconds: 55);
  static const Duration segThumb = Duration(milliseconds: 500);
  static const Duration segSwap = Duration(milliseconds: 190);
  static const Duration sheet = Duration(milliseconds: 550);
  static const Duration sheetOut = Duration(milliseconds: 520);
  static const Duration page = Duration(milliseconds: 500);
  static const Duration pageOut = Duration(milliseconds: 560);
  static const Duration toast = Duration(milliseconds: 500);
  static const Duration countUp = Duration(milliseconds: 800);
  static const Duration themeReveal = Duration(milliseconds: 700);
  static const Duration taskLeave = Duration(milliseconds: 380);
  static const Duration tabFade = Duration(milliseconds: 260);
  static const Duration cmd = Duration(milliseconds: 500);
  static const Duration cmdOut = Duration(milliseconds: 450);
  static const Duration checkDraw = Duration(milliseconds: 320);

  /// Cubic ease-out used by the 800 ms count-up.
  static double easeOutCubic(double t) => 1 - (1 - t) * (1 - t) * (1 - t);
}
