import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/prefs.dart';
import 'repos.dart';

/// Preferences live in one JSON string under `calyx.prefs` plus the device id
/// under `calyx.deviceId` (PLAN.md section 2).
class SharedPrefsRepo implements PrefsRepo {
  SharedPrefsRepo._(this._prefs, this._deviceId);

  static const String prefsKey = 'calyx.prefs';
  static const String deviceIdKey = 'calyx.deviceId';

  final SharedPreferences _prefs;
  final String _deviceId;
  final StreamController<Prefs> _ctl = StreamController<Prefs>.broadcast();
  late Prefs _current = Prefs.decode(_prefs.getString(prefsKey));

  String get deviceId => _deviceId;

  static Future<SharedPrefsRepo> open() async {
    final prefs = await SharedPreferences.getInstance();
    var device = prefs.getString(deviceIdKey);
    if (device == null || device.isEmpty) {
      device = _uuidV4();
      await prefs.setString(deviceIdKey, device);
    }
    return SharedPrefsRepo._(prefs, device);
  }

  static String _uuidV4() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  Stream<Prefs> watch() async* {
    yield _current;
    yield* _ctl.stream;
  }

  @override
  Prefs get current => _current;

  @override
  Future<void> update(Prefs Function(Prefs) f) async {
    _current = f(_current);
    await _prefs.setString(prefsKey, _current.encode());
    _ctl.add(_current);
  }

  /// Persists a full snapshot (used by import, which never changes `seen` or
  /// `syncEnabled`).
  Future<void> replace(Prefs p) async {
    _current = p.copyWith(seen: _current.seen, syncEnabled: _current.syncEnabled);
    await _prefs.setString(prefsKey, _current.encode());
    _ctl.add(_current);
  }

  Future<void> dispose() => _ctl.close();
}
