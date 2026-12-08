import 'package:flutter/widgets.dart';

import '../../core/theme/themes.dart';
import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';
import '../widgets/theme_card.dart';

/// The four `.tcard`s rendered with their own token sets, reporting the tap
/// position for the circular theme reveal.
List<Widget> themeCardWidgets({
  required String selected,
  required void Function(String, Offset) onTap,
  bool compact = false,
}) {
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
          // The card itself owns the tap so the tap always reports the right
          // tile and position (no competing outer gesture detector).
          onTap: () {},
          onTapPosition: (pos) => onTap(entry.key, pos),
          compact: compact,
        ),
      ),
  ];
}

/// Token lookup used by tests and the settings preview.
CalyxTokens themeTokens(String id) => themeById(id);
