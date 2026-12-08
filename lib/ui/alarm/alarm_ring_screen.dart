import 'dart:async';

import 'package:alarm/alarm.dart' as alarm_plugin;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';
import 'package:calyx/state/scheduler_providers.dart';
import 'package:calyx/data/notifications/alarm_service.dart';

/// Full-screen ringing alarm (PLAN.md 3.K.4): hero-card style with the live
/// dot, the reminder title in the display font, the time, and Snooze / Dismiss.
class AlarmRingScreen extends ConsumerStatefulWidget {
  const AlarmRingScreen({super.key, required this.alarm});

  final alarm_plugin.AlarmSettings alarm;

  @override
  ConsumerState<AlarmRingScreen> createState() => _AlarmRingScreenState();
}

class _AlarmRingScreenState extends ConsumerState<AlarmRingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  String get _title {
    final payload = AlertPayload.decode(widget.alarm.notificationSettings.body.isEmpty ? null : null);
    if (payload != null) {
      final it = ref.read(itemByIdProvider(payload.itemId));
      if (it != null) return it.title;
    }
    return widget.alarm.notificationSettings.title;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final hour = ref.watch(prefsProvider).value?.hour ?? '24h';
    final snooze = ref.watch(prefsProvider).value?.snooze ?? 10;
    final alarms = ref.read(alarmServiceProvider);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: t.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Spacer(),
                SurfaceCard(
                  color: t.heroBg,
                  borderColor: t.line,
                  padding: EdgeInsets.all(t.pad + 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          AnimatedBuilder(
                            animation: _pulse,
                            builder: (context, _) => Opacity(
                              opacity: 1 - .65 * _pulse.value,
                              child: Transform.scale(
                                scale: 1 + .7 * _pulse.value,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(color: t.heroRing, shape: BoxShape.circle),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('Alarm', style: context.tx.heroLabel),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(_title, style: context.tx.heroTitle.copyWith(color: t.heroInk)),
                      const SizedBox(height: 10),
                      Text(fmtTAlarm(widget.alarm.dateTime, hour), style: context.tx.heroHuge.copyWith(color: t.heroRing)),
                    ],
                  ),
                ),
                const Spacer(),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: CalyxButton(
                        label: 'Snooze $snooze min',
                        kind: BtnKind.secondary,
                        onTap: () async {
                          final nav = Navigator.of(context);
                          await alarms.snooze(
                            widget.alarm.id,
                            snooze,
                            title: _title,
                            body: widget.alarm.notificationSettings.body,
                          );
                          if (mounted) nav.pop();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CalyxButton(
                        label: 'Dismiss',
                        onTap: () async {
                          final nav = Navigator.of(context);
                          await alarms.stop(widget.alarm.id);
                          if (mounted) nav.pop();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [AlarmRingScreen] for each ringing alarm on a stack above the app.
class AlarmHost extends ConsumerStatefulWidget {
  const AlarmHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AlarmHost> createState() => _AlarmHostState();
}

class _AlarmHostState extends ConsumerState<AlarmHost> {
  final GlobalKey<NavigatorState> _nav = GlobalKey<NavigatorState>();
  StreamSubscription<alarm_plugin.AlarmSettings>? _sub;
  final Set<int> _shown = <int>{};

  @override
  void initState() {
    super.initState();
    // The alarm service initialises lazily; listen once it exists.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final service = ref.read(alarmServiceProvider);
      _sub = service.ringStream.listen(_show);
    });
  }

  void _show(alarm_plugin.AlarmSettings alarm) {
    if (!_shown.add(alarm.id)) return;
    final nav = _nav.currentState;
    if (nav == null) return;
    nav
        .push<void>(
          PageRouteBuilder<void>(
            opaque: true,
            pageBuilder: (context, animation, secondary) => AlarmRingScreen(alarm: alarm),
            transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
            transitionDuration: const Duration(milliseconds: 250),
          ),
        )
        .whenComplete(() => _shown.remove(alarm.id));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Navigator(
        key: _nav,
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (context, animation, secondary) => widget.child,
          transitionsBuilder: (context, animation, secondary, child) => child,
          transitionDuration: Duration.zero,
        ),
      );
}
