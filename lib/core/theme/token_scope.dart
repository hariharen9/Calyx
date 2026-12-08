import 'package:flutter/widgets.dart';

import 'text_styles.dart';
import 'tokens.dart';

/// Provides [CalyxTokens] to the subtree. The root scope follows the active
/// theme; theme tiles nest a second scope so each tile paints with its own
/// tokens (`data-theme` on the mock's `.tcard`).
class TokenScope extends InheritedWidget {
  const TokenScope({
    super.key,
    required this.tokens,
    required this.density,
    required super.child,
  });

  final CalyxTokens tokens;
  final String density;

  bool get compact => density == 'compact';

  static TokenScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<TokenScope>();
    assert(scope != null, 'No TokenScope found in context');
    return scope!;
  }

  /// Reads tokens without subscribing to changes (for handlers).
  static TokenScope read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<TokenScope>();
    assert(scope != null, 'No TokenScope found in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(TokenScope oldWidget) =>
      !identical(tokens, oldWidget.tokens) || density != oldWidget.density;
}

extension TokenContext on BuildContext {
  CalyxTokens get t => TokenScope.of(this).tokens;
  CalyxText get tx => CalyxText(TokenScope.of(this).tokens);
  bool get compactDensity => TokenScope.of(this).compact;
}
