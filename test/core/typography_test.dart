import 'package:calyx/core/theme/text_styles.dart';
import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/time/date_utils.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('display styles use the CSS line height and even leading', () {
    final tx = CalyxText(calm);
    expect(tx.h1.fontSize, 38);
    expect(tx.h1.height, 1);
    expect(tx.h1.leadingDistribution, TextLeadingDistribution.even);
    expect(tx.h1.letterSpacing, closeTo(-.95, 1e-9)); // -.025em × 38
    expect(tx.heroTitle.height, 1);
    expect(tx.tlTitle.height, 1.2);
    expect(tx.empty.height, 1.5);
    final ed = CalyxText(editorial);
    expect(ed.h1.fontSize, 44);
    expect(ed.heroTitle.height, .96);
    expect(CalyxText(friendly).h1.fontSize, 34);
    expect(CalyxText(focus).csec.height, null);
  });

  test('tabular figures everywhere the mock sets tabular-nums', () {
    final tx = CalyxText(calm);
    for (final style in <TextStyle>[tx.h1, tx.ringBig, tx.tlTime, tx.statBig, tx.cdcValue]) {
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    }
  });

  test('editorial repeats every uppercase and square rule', () {
    expect(editorial.dayNumberStyle(editorial, 16).fontFamily, 'Anton');
    expect(const CalyxText(editorial).wdBig.fontFamily, 'Anton');
    expect(editorial.iconSquareCap, isTrue);
    expect(editorial.line, editorial.text);
    expect(editorial.hair, editorial.text);
  });

  test('date helpers match the mock', () {
    expect(jsRound(2.5), 3);
    expect(jsRound(-2.5), -2); // JS Math.round rounds .5 toward +∞
    expect(hm(14 * 60 + 51), '14:51');
    expect(hm(24 * 60 + 5), '00:05');
    expect(hm(-30), '00:30');
    expect(minOf('23:59'), 1439);
    expect(whatDay('2026-10-14'), 3);
  });
}

/// Wednesdays are 3 (0 = Sunday) in the mock's day indexing.
int whatDay(String key) => dayOfWeek(key);
