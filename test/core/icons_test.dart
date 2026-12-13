import 'package:calyx/core/icons/calyx_icon.dart';
import 'package:calyx/core/icons/icon_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every mock icon parses into at least one primitive', () {
    // The mock's ICONS object has 35 entries; voice adds `mic` and `wave`.
    expect(kIconMarkup.length, 37);
    for (final entry in kIconMarkup.entries) {
      final elements = parseSvgMarkup(entry.value);
      expect(elements, isNotEmpty, reason: '${entry.key} produced no geometry');
    }
  });

  test('shapes stay inside the 24×24 viewBox', () {
    for (final entry in kIconMarkup.entries) {
      for (final element in parseSvgMarkup(entry.value)) {
        final bounds = element.path.getBounds();
        expect(bounds.left, greaterThanOrEqualTo(-0.5), reason: entry.key);
        expect(bounds.top, greaterThanOrEqualTo(-0.5), reason: entry.key);
        expect(bounds.right, lessThanOrEqualTo(24.5), reason: entry.key);
        expect(bounds.bottom, lessThanOrEqualTo(24.5), reason: entry.key);
      }
    }
  });

  test('rounded rects and circles produce closed outlines, not stray segments', () {
    // The tasks glyph is a rounded square with the check inside.
    final tasks = parseSvgMarkup(kIconMarkup['tasks']!);
    expect(tasks.length, 2);
    final box = tasks.first.path.getBounds();
    expect(box.left, closeTo(3, .01));
    expect(box.top, closeTo(3, .01));
    expect(box.width, closeTo(18, .01));
    expect(box.height, closeTo(18, .01));

    // A circle must be one closed contour roughly 2r across.
    final clock = parseSvgMarkup(kIconMarkup['clock']!).first.path.getBounds();
    expect(clock.width, closeTo(18, .01));
    expect(clock.height, closeTo(18, .01));
  });

  test('the rotated pill keeps its 18×7 body after the -35° transform', () {
    final pill = parseSvgMarkup(kIconMarkup['pill']!);
    expect(pill.length, 2);
    final rotated = pill.first;
    final bounds = rotated.path.transform(rotated.matrix.storage).getBounds();
    // A rotated 18×7 capsule spans about 16.5 × 15.2 and stays centred.
    expect(bounds.center.dx, closeTo(12, .6));
    expect(bounds.center.dy, closeTo(12, .6));
    expect(bounds.width, greaterThan(14));
    expect(bounds.height, greaterThan(13));
  });

  test('scissors has two rings and two blades', () {
    final parts = parseSvgMarkup(kIconMarkup['scissors']!);
    expect(parts.length, 3);
    final rings = parts.take(2).map((e) => e.path.getBounds()).toList();
    expect(rings[0].center, const Offset(6, 6));
    expect(rings[1].center, const Offset(6, 18));
    expect(rings[0].width, closeTo(6, .01));
    final blades = parts.last.path.getBounds();
    expect(blades.right, closeTo(19.5, .1));
  });
}
