import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/prefs.dart';
import '../data/repos/repos.dart';
import '../data/sync/auth_service.dart';
import '../data/sync/firebase_bootstrap.dart';
import '../data/sync/sync_service.dart';
import '../firebase_options.dart';
import 'providers.dart';

/// Account + sync state for the Settings section (PLAN.md 3.K.1).
class AccountState {
  const AccountState({
    this.available = false,
    this.initialised = false,
    this.signedIn = false,
    this.displayName,
    this.email,
    this.google = false,
    this.syncEnabled = false,
    this.status = const SyncStatus(),
  });

  final bool available;
  final bool initialised;
  final bool signedIn;
  final String? displayName;
  final String? email;
  final bool google;
  final bool syncEnabled;
  final SyncStatus status;

  String get accountName => (displayName != null && displayName!.isNotEmpty) ? displayName! : (email ?? '');

  AccountState copyWith({
    bool? available,
    bool? initialised,
    bool? signedIn,
    String? displayName,
    String? email,
    bool? google,
    bool? syncEnabled,
    SyncStatus? status,
  }) =>
      AccountState(
        available: available ?? this.available,
        initialised: initialised ?? this.initialised,
        signedIn: signedIn ?? this.signedIn,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        google: google ?? this.google,
        syncEnabled: syncEnabled ?? this.syncEnabled,
        status: status ?? this.status,
      );
}

/// Owns Firebase init, auth state and the sync engine.
class AccountController extends Notifier<AccountState> {
  AuthService get auth => ref.read(authServiceProvider);
  SyncService? get sync => ref.read(syncServiceProvider);
  PrefsRepo get prefsRepo => ref.read(prefsRepoProvider);

  @override
  AccountState build() {
    ref.onDispose(() {
      _authSub?.cancel();
      _statusSub?.cancel();
    });
    unawaited(_init());
    return const AccountState();
  }

  StreamSubscription<User?>? _authSub;
  StreamSubscription<SyncStatus>? _statusSub;
  bool _started = false;

  Future<void> _init() async {
    if (_started) return;
    _started = true;
    final available = await FirebaseBootstrap.tryInit(options: () => DefaultFirebaseOptions.currentPlatform);
    if (!available) {
      state = const AccountState(available: false, initialised: true);
      return;
    }
    _authSub = auth.changes.listen(_onUser);
    _onUser(auth.user);
    state = state.copyWith(available: true, initialised: true);
  }

  void _onUser(User? user) {
    final prefs = prefsRepo.current;
    if (user == null) {
      state = state.copyWith(signedIn: false, syncEnabled: false);
      return;
    }
    final isGoogle = user.providerData.any((p) => p.providerId == 'google.com');
    state = state.copyWith(
      signedIn: true,
      displayName: user.displayName,
      email: user.email,
      google: isGoogle,
      syncEnabled: prefs.syncEnabled,
    );
    _ensureStatusSub();
    if (prefs.syncEnabled) unawaited(syncNow().then((_) {}));
  }

  void _ensureStatusSub() {
    if (_statusSub != null) return;
    final engine = ref.read(syncServiceProvider);
    _statusSub = engine?.status.listen((s) => state = state.copyWith(status: s));
  }

  // -- auth ----------------------------------------------------------------

  Future<String?> signInGoogle() async {
    final err = await auth.signInWithGoogle();
    if (err == null && auth.uid != null) await _afterSignIn();
    return err;
  }

  Future<String?> signInEmail(String email, String password) async {
    final err = await auth.signInWithEmail(email, password);
    if (err == null) await _afterSignIn();
    return err;
  }

  Future<String?> createEmail(String email, String password) async {
    final err = await auth.createWithEmail(email, password);
    if (err == null) await _afterSignIn();
    return err;
  }

  Future<String?> resetPassword(String email) => auth.sendPasswordReset(email);

  /// First sign-in asks whether to turn sync on (handled by the caller's
  /// confirm sheet); the state flips to sync-off until confirmed.
  Future<void> _afterSignIn() async {
    await prefsRepo.update((Prefs p) => p.copyWith(syncEnabled: false));
    state = state.copyWith(syncEnabled: false);
  }

  Future<void> signOut() async {
    await prefsRepo.update((Prefs p) => p.copyWith(syncEnabled: false));
    sync?.clearCursors();
    await auth.signOut();
    state = state.copyWith(signedIn: false, syncEnabled: false);
  }

  // -- sync ----------------------------------------------------------------

  /// Turns sync on and runs the initial pull-then-merge. Returns whether the
  /// first sync succeeded.
  Future<bool> enableSync() async {
    _ensureStatusSub();
    await prefsRepo.update((Prefs p) => p.copyWith(syncEnabled: true));
    state = state.copyWith(syncEnabled: true);
    // Initial merge: pull, then push (PLAN.md 6.8.2).
    return syncNow();
  }

  Future<void> disableSync() async {
    await prefsRepo.update((Prefs p) => p.copyWith(syncEnabled: false));
    state = state.copyWith(syncEnabled: false);
  }

  Future<bool> syncNow() async {
    final uid = auth.uid;
    final engine = sync;
    if (uid == null || engine == null) return false;
    return engine.syncNow(uid);
  }

  Future<bool> deleteCloudData() async {
    final uid = auth.uid;
    final engine = sync;
    if (uid == null || engine == null) return false;
    await engine.deleteCloudData(uid);
    await prefsRepo.update((Prefs p) => p.copyWith(syncEnabled: false));
    state = state.copyWith(syncEnabled: false);
    return true;
  }

  /// Called after every local write so a push is queued when syncing.
  void requestPush() {
    if (!state.syncEnabled) return;
    sync?.requestPush(auth.uid);
  }

  void requestResumeSync() {
    if (!state.syncEnabled) return;
    sync?.requestResumeSync(auth.uid);
  }
}

final accountProvider = NotifierProvider<AccountController, AccountState>(AccountController.new);

/// The auth service; unavailable on builds without Firebase configuration.
final authServiceProvider = Provider<AuthService>((ref) {
  final auth = FirebaseBootstrap.auth;
  return auth == null ? AuthService.unavailable() : AuthService(firebaseAuth: auth);
});

/// The sync engine, created once the database and device id exist.
final syncServiceProvider = Provider<SyncService?>((ref) {
  if (!FirebaseBootstrap.available) return null;
  final db = ref.watch(databaseProvider);
  final deviceId = ref.watch(deviceIdProvider);
  final engine = SyncService(db: db, deviceId: deviceId, firestore: FirebaseBootstrap.firestore);
  ref.onDispose(engine.dispose);
  return engine;
});

/// The stable device id used to break merge ties.
final deviceIdProvider = Provider<String>((ref) => ref.watch(prefsRepoProvider).deviceId);
