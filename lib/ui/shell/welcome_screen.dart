import 'package:flutter/widgets.dart';

import '../../core/icons/calyx_icon.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/themes.dart';
import '../../core/theme/token_scope.dart';
import '../widgets/theme_card.dart';

/// `.welcome` — first-run theme picker overlay with the logo, headline and
/// the four preview cards.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({
    super.key,
    required this.themeId,
    required this.onPick,
    required this.onStart,
  });

  final String themeId;
  final ValueChanged<String> onPick;
  final VoidCallback onStart;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _out = false;

  void _start() {
    setState(() => _out = true);
    Future<void>.delayed(const Duration(milliseconds: 600), widget.onStart);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = t.rFab < 0 ? 28.0 : t.rFab;
    final cards = themeCards(selected: widget.themeId, onTap: widget.onPick);
    return AnimatedScale(
      duration: const Duration(milliseconds: 600),
      curve: Motion.ease,
      scale: _out ? 1.04 : 1,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 500),
        opacity: _out ? 0 : 1,
        child: Container(
          color: t.bg,
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: t.accent,
                            borderRadius: BorderRadius.circular(radius),
                            border: t.bw > 0 ? Border.all(color: t.line, width: t.bw) : null,
                          ),
                          child: Center(child: CalyxIcon('hourglass', size: 28, color: t.onAccent)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Every date.\nEvery deadline.', style: context.tx.welcomeH1.copyWith(color: t.text)),
                    const SizedBox(height: 10),
                    Flexible(
                      flex: 2,
                      child: SingleChildScrollView(
                        child: Text(
                          'Events, tasks, countdowns and days-since logs in one fast place. Everything stays on your phone.',
                          style: context.tx.welcomeP,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Pick a look. You can change it any time.', style: context.tx.welcomeLab),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 176,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        children: <Widget>[
                          for (final card in cards) Padding(padding: const EdgeInsets.only(right: 12), child: card),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: _start,
                      child: Container(
                        height: 54,
                        decoration: BoxDecoration(
                          color: t.accent,
                          borderRadius: BorderRadius.circular(t.btnRadius ?? t.rPill),
                        ),
                        alignment: Alignment.center,
                        child: Text('Get started', style: context.tx.btn.copyWith(color: t.onAccent)),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The four `.tcard`s, each rendered with its own tokens.
List<Widget> themeCards({required String selected, required ValueChanged<String> onTap}) {
  const defs = <String, String>{
    'calm': 'Calm',
    'editorial': 'Editorial',
    'friendly': 'Friendly',
    'focus': 'Focus',
  };
  return <Widget>[
    for (final entry in defs.entries)
      TokenScope(
        tokens: themeById(entry.key),
        density: 'comfortable',
        child: ThemeCard(
          tokens: themeById(entry.key),
          label: entry.value,
          selected: selected == entry.key,
          onTap: () => onTap(entry.key),
        ),
      ),
  ];
}
