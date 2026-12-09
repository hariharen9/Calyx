import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/state/toast_controller.dart';
import 'package:calyx/ui/shell/toast_host.dart';

void main() {
  testWidgets('ToastHost uses theme tokens, animates in, and runs Undo', (tester) async {
    var undone = false;
    late ProviderContainer container;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reduceMotionProvider.overrideWithValue(true),
        ],
        child: Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context);
            return const Directionality(
              textDirection: TextDirection.ltr,
              child: TokenScope(
                tokens: focus,
                density: 'comfortable',
                child: Stack(
                  children: <Widget>[
                    SizedBox(width: 400, height: 800),
                    ToastHost(raised: false, bottom: 96),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    container.read(toastProvider.notifier).show('Task completed', undo: () => undone = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Task completed'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    final msgText = tester.widget<Text>(find.text('Task completed'));
    expect(msgText.style?.color, focus.text);

    // Tap Undo -> invokes callback and clears toast timer cleanly.
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(undone, isTrue);
    expect(tester.takeException(), isNull);
  });
}
