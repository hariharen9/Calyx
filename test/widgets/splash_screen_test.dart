import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/shell/splash_screen.dart';

void main() {
  testWidgets('SplashScreen renders active theme colors, animates, and completes', (tester) async {
    var done = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reduceMotionProvider.overrideWithValue(false),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: focus,
            density: 'comfortable',
            child: SplashScreen(onDone: () => done = true),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Calyx'), findsOneWidget);
    expect(find.text('Focus · Local-first'), findsOneWidget);
    expect(done, isFalse);

    await tester.pump(const Duration(milliseconds: 700));
    expect(done, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SplashScreen can be tapped to skip immediately', (tester) async {
    var done = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reduceMotionProvider.overrideWithValue(false),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: editorial,
            density: 'comfortable',
            child: SplashScreen(onDone: () => done = true),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Editorial · Local-first'), findsOneWidget);

    await tester.tap(find.byType(SplashScreen));
    await tester.pump();
    expect(done, isTrue);
    expect(tester.takeException(), isNull);
  });
}
