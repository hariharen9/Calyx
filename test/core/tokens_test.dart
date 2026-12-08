import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// The four token sets must mirror `reference/reference-ui.html` exactly.
void main() {
  group('calm', () {
    test('palette', () {
      expect(calm.bg, const Color(0xFFF3F5F4));
      expect(calm.surface, const Color(0xFFFFFFFF));
      expect(calm.text, const Color(0xFF1B2624));
      expect(calm.muted, const Color(0xFF74827F));
      expect(calm.accent, const Color(0xFF2E6F68));
      expect(calm.accentSoft, const Color(0xFFDAEAE7));
      expect(calm.k5, const Color(0xFF8C7AE0));
    });

    test('radii, borders and type', () {
      expect(calm.rLg, 22);
      expect(calm.rMd, 16);
      expect(calm.rSm, 10);
      expect(calm.rFab, 24);
      expect(calm.bw, 1);
      expect(calm.shadows.length, 2);
      expect(calm.shadows.first.blurRadius, 2);
      expect(calm.shadows.last.offset, const Offset(0, 8));
      expect(calm.shadows.last.blurRadius, 22);
      expect(calm.shadows.last.spreadRadius, -10);
      expect(calm.fontDisplay, 'Outfit');
      expect(calm.fontBody, 'Figtree');
      expect(calm.displayWeight, FontWeight.w300);
      expect(calm.displayLetterSpacingEm, -.025);
      expect(calm.displayLineHeight, 1);
      expect(calm.iconWidth, 1.5);
      expect(calm.iconSquareCap, false);
      expect(calm.pad, 18);
      expect(calm.h1Size, 38);
    });
  });

  group('editorial', () {
    test('square theme', () {
      expect(editorial.line, const Color(0xFF0A0A0A));
      expect(editorial.hair, const Color(0xFF0A0A0A));
      expect(editorial.bw, 2);
      expect(editorial.rLg, 0);
      expect(editorial.rPill, 0);
      expect(editorial.shadows, isEmpty);
      expect(editorial.fontDisplay, 'Anton');
      expect(editorial.displayUppercase, true);
      expect(editorial.displayLineHeight, .96);
      expect(editorial.iconSquareCap, true);
      expect(editorial.k3, const Color(0xFFFFB400));
      expect(editorial.heroBg, const Color(0xFF1F3DFF));
      expect(editorial.heroRing, const Color(0xFFFFE600));
      expect(editorial.h1Size, 44);
      expect(editorial.toastRadius, 0);
    });
  });

  group('friendly', () {
    test('soft theme', () {
      expect(friendly.line, const Color(0x00000000));
      expect(friendly.bw, 0);
      expect(friendly.rLg, 30);
      expect(friendly.rFab, -1); // 50%
      expect(friendly.shadows.single.blurRadius, 28);
      expect(friendly.shadows.single.spreadRadius, -14);
      expect(friendly.fontDisplay, 'Fredoka');
      expect(friendly.fontBody, 'Nunito');
      expect(friendly.ibtnRadius, 50);
      expect(friendly.h1Size, 34);
      expect(friendly.displayLineHeight, 1.02);
    });
  });

  group('focus', () {
    test('dark theme', () {
      expect(focus.isDark, isTrue);
      expect(focus.bg, const Color(0xFF0B0C10));
      expect(focus.surface, const Color(0xFF14161C));
      expect(focus.accent, const Color(0xFF8A8DFF));
      expect(focus.onAccent, const Color(0xFF0B0C10));
      expect(focus.accentSoft, const Color.fromRGBO(138, 141, 255, .15));
      expect(focus.rChk, 7);
      expect(focus.fontNum, 'GeistMono');
      expect(focus.displayLetterSpacingEm, -.045);
      expect(focus.heroRingGlow.single.blurRadius, 7);
    });
  });

  test('color-mix helpers', () {
    final mixed = CalyxTokens.mixTransparent(calm.k1, 28);
    expect(mixed.a, closeTo(.28, 1e-6));
    final lerped = CalyxTokens.mix(calm.k1, 15, calm.surface);
    expect(lerped, Color.lerp(calm.surface, calm.k1, .15));
  });

  test('every theme id resolves', () {
    for (final id in kThemeIds) {
      expect(themeById(id).id, id);
    }
    expect(themeById('unknown').id, 'calm');
  });
}
