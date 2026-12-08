import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// The one piece of Firebase configuration the app needs, filled in by
/// `flutterfire configure` (`lib/firebase_options.dart`). Kept behind a
/// callback so the app never imports Firebase before it is known to be usable.
typedef FirebaseOptionsLoader = FirebaseOptions? Function();

/// Safe, optional Firebase bootstrap (PLAN.md 6.8.9).
///
/// `tryInit()` never throws: any failure (no `google-services.json`, missing
/// platform app, plugin unavailable) leaves [available] false and the app runs
/// fully local.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _tried = false;
  static bool _available = false;
  static Object? _error;

  static bool get available => _available;
  static bool get tried => _tried;
  static Object? get error => _error;

  static FirebaseAuth? get auth => _available ? FirebaseAuth.instance : null;

  static FirebaseFirestore? get firestore {
    if (!_available) return null;
    final db = FirebaseFirestore.instance;
    // SQLite is the source of truth; Firestore keeps nothing on disk.
    db.settings = const Settings(persistenceEnabled: false);
    return db;
  }

  /// Initialises Firebase once. Returns true only when auth and Firestore are
  /// usable on this build.
  static Future<bool> tryInit({FirebaseOptionsLoader? options}) async {
    if (_tried) return _available;
    _tried = true;
    try {
      if (Firebase.apps.isEmpty) {
        final opts = options?.call();
        if (opts == null) {
          _available = false;
          return false;
        }
        await Firebase.initializeApp(options: opts);
      }
      _available = true;
      return true;
    } on Object catch (e) {
      _error = e;
      _available = false;
      debugPrint('Firebase unavailable: $e');
      return false;
    }
  }

  /// For tests: forget the cached result.
  @visibleForTesting
  static void reset() {
    _tried = false;
    _available = false;
    _error = null;
  }
}
