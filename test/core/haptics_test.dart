import 'dart:convert';

import 'package:calyx/data/models/prefs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('haptics keeps all three states through JSON', () {
    for (final mode in HapticsMode.values) {
      final raw = const Prefs().copyWith(haptics: mode).encode();
      expect(Prefs.decode(raw).haptics, mode, reason: mode.id);
      expect(jsonDecode(raw)['haptics'], mode.id);
    }
  });

  test('haptics accepts the old boolean value from earlier builds', () {
    expect(Prefs.decode('{"haptics":true}').haptics, HapticsMode.full);
    expect(Prefs.decode('{"haptics":false}').haptics, HapticsMode.off);
    expect(Prefs.decode('{"haptics":"subtle"}').haptics, HapticsMode.subtle);
    expect(Prefs.decode('{}').haptics, HapticsMode.full);
  });

  test('copyWith changes subtler settings without dropping others', () {
    final p = const Prefs(theme: 'focus', haptics: HapticsMode.subtle, density: 'compact');
    final next = p.copyWith(haptics: HapticsMode.off);
    expect(next.haptics, HapticsMode.off);
    expect(next.theme, 'focus');
    expect(next.density, 'compact');
    expect(next.hapticsEnabled, isFalse);
    expect(p.copyWith(haptics: HapticsMode.subtle).hapticsEnabled, isTrue);
  });

  test('legacy boolean still maps to a mode', () {
    expect(const Prefs(haptics: HapticsMode.off).hapticsEnabled, isFalse);
    expect(const Prefs().hapticsEnabled, isTrue);
  });
}
