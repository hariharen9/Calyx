import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/widgets/theme_card.dart';

/// Phase 1 stand-in for the optional Firebase state (Phase 5 wires the real
/// auth and sync services into this provider).
@immutable
class SyncState {
  const SyncState({
    this.available = false,
    this.signedIn = false,
    this.email,
    this.enabled = false,
    this.lastSynced,
    this.error,
  });

  final bool available;
  final bool signedIn;
  final String? email;
  final bool enabled;
  final String? lastSynced;
  final String? error;

  SyncState copyWith({bool? available, bool? signedIn, String? email, bool? enabled, String? lastSynced, String? error}) =>
      SyncState(
        available: available ?? this.available,
        signedIn: signedIn ?? this.signedIn,
        email: email ?? this.email,
        enabled: enabled ?? this.enabled,
        lastSynced: lastSynced ?? this.lastSynced,
        error: error ?? this.error,
      );
}

class SyncController extends Notifier<SyncState> {
  @override
  SyncState build() => const SyncState();
}

class CalyxVersionInfo {
  const CalyxVersionInfo._();
  static const String current = '1.0.0';
}

final syncStateProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);

/// Set while the circular theme reveal plays; the app root draws the snapshot
/// and clears it when the animation finishes.
class ThemeRevealController extends Notifier<RevealSnapshot?> {
  @override
  RevealSnapshot? build() => null;

  void show(RevealSnapshot? snap) => state = snap;
}

final themeRevealProvider = NotifierProvider<ThemeRevealController, RevealSnapshot?>(ThemeRevealController.new);
