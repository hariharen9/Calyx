import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';

@immutable
class ToastData {
  const ToastData({required this.message, this.undo, required this.seq});
  final String message;
  final FutureOr<void> Function()? undo;
  final int seq;
}

/// One toast at a time, 4.2 s lifetime, optional Undo (mock `toast()`).
class ToastController extends Notifier<ToastData?> {
  Timer? _timer;
  int _seq = 0;

  @override
  ToastData? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void show(String message, {FutureOr<void> Function()? undo}) {
    _timer?.cancel();
    state = ToastData(message: message, undo: undo, seq: ++_seq);
    _timer = Timer(Assumptions.toastLifetime, () => state = null);
  }

  void hide() {
    _timer?.cancel();
    state = null;
  }

  Future<void> runUndo() async {
    final current = state;
    state = null;
    _timer?.cancel();
    if (current?.undo != null) await current!.undo!();
  }
}

final toastProvider = NotifierProvider<ToastController, ToastData?>(ToastController.new);
