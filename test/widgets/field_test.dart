import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/ui/widgets/field.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget wrap(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: TokenScope(tokens: calm, density: 'comfortable', child: Center(child: SizedBox(width: 320, child: child))),
    );

void main() {
  testWidgets('the placeholder shows while empty and hides when typing', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(wrap(Inp(controller: controller, placeholder: 'Event name')));
    await tester.pump();

    expect(find.text('Event name'), findsOneWidget);

    controller.text = 'Dentist';
    await tester.pump();
    expect(find.text('Event name'), findsNothing);
    expect(find.text('Dentist'), findsOneWidget);

    controller.clear();
    await tester.pump();
    expect(find.text('Event name'), findsOneWidget);
  });

  testWidgets('no placeholder renders nothing extra', (tester) async {
    await tester.pumpWidget(wrap(const Inp(initial: 'Hello')));
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
  });
}
