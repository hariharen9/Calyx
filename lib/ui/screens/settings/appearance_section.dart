import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// "Look and feel" body: the four theme tiles rendered with their own tokens
/// plus reduce motion, haptics and density.

class AppearanceSection extends ConsumerWidget {
  const AppearanceSection({super.key, required this.onPickTheme});

  /// Receives the theme id and the global tap point (for the circular reveal).
  final void Function(String id, Offset globalPosition) onPickTheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider).value;
    final actions = ref.read(appActionsProvider);
    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 170,
              child: ListView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                children: <Widget>[
                  for (final card in themeCardWidgets(selected: prefs?.theme ?? 'calm', onTap: onPickTheme))
                    Padding(padding: const EdgeInsets.only(right: 12), child: card),
                ],
              ),
            ),
            Srow(
              title: 'Reduce motion',
              sub: 'Simpler transitions, no bounce',
              trailing: Tg(
                on: prefs?.reduce ?? false,
                onChanged: (v) => actions.setPrefer((p) => p.copyWith(reduce: v)),
              ),
            ),
            SrowCol(
              title: 'Haptics',
              sub: 'Vibration feedback on taps and check-offs',
              child: RowSeg(
                options: segHaptics,
                value: (prefs?.haptics ?? HapticsMode.full).id,
                onChanged: (v) {
                  final mode = HapticsMode.parse(v);
                  actions.setPrefer((p) => p.copyWith(haptics: mode));
                  // Buzz immediately at the new strength, so the choice is felt.
                  Haptics(mode: mode).buzz(Haptics.toggle);
                },
              ),
            ),
            SrowCol(
              title: 'Density',
              sub: 'How tightly lists are packed',
              child: RowSeg(
                options: segDensity,
                value: prefs?.density ?? 'comfortable',
                onChanged: (v) => actions.setPrefer((p) => p.copyWith(density: v)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
/// Segmented options used by the settings rows.
const List<SegOption> segHaptics = <SegOption>[
  SegOption('off', 'Off'),
  SegOption('subtle', 'Subtle'),
  SegOption('full', 'Full'),
];

const List<SegOption> segDensity = <SegOption>[
  SegOption('comfortable', 'Comfortable'),
  SegOption('compact', 'Compact'),
];