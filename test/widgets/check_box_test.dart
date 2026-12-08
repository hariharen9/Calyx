import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/ui/widgets/check_box.dart';
import 'package:calyx/ui/widgets/seg_control.dart';
import 'package:calyx/ui/widgets/toggle_switch.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget wrap(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: TokenScope(tokens: calm, density: 'comfortable', child: child),
    );

void main() {
  testWidgets('CheckBox toggles', (tester) async {
    var checked = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => CheckBox(checked: checked, onTap: () => setState(() => checked = !checked)),
        ),
      ),
    );
    expect(tester.widget<CheckBox>(find.byType(CheckBox)).checked, isFalse);
    await tester.tap(find.byType(CheckBox));
    await tester.pump();
    expect(checked, isTrue);
  });

  testWidgets('ToggleSwitch flips', (tester) async {
    var on = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => ToggleSwitch(value: on, onChanged: (v) => setState(() => on = v)),
        ),
      ),
    );
    await tester.tap(find.byType(ToggleSwitch));
    await tester.pump();
    expect(on, isTrue);
  });

  testWidgets('SegControl reports the tapped option', (tester) async {
    var value = 'today';
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => SegControl(
            options: const <SegOption>[SegOption('today', 'Today'), SegOption('done', 'Done')],
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(value, 'done');
  });
}
