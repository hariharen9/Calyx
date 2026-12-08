import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/notifications/permission_health.dart';
import '../screens/screen_exports.dart';

/// Notification Health (PLAN.md 3.K.3): the four checks with a Fix action each,
/// re-checked on resume.
class NotificationHealthSheet extends ConsumerStatefulWidget {
  const NotificationHealthSheet({super.key});

  @override
  ConsumerState<NotificationHealthSheet> createState() => _NotificationHealthSheetState();
}

class _NotificationHealthSheetState extends ConsumerState<NotificationHealthSheet> with WidgetsBindingObserver {
  final PermissionHealth health = PermissionHealth();
  List<HealthCheck>? _checks;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    List<HealthCheck> checks;
    try {
      checks = await health.check();
    } on Object {
      checks = const <HealthCheck>[];
    }
    if (mounted) setState(() => _checks = checks);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final checks = _checks;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Notification health', style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text('Check exact alarms, battery and permissions', style: context.tx.sheadSmall),
                const SizedBox(height: 14),
                if (checks == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CalyxSpinner(size: 18)),
                  )
                else
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < checks.length; i++)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              border: Border(top: BorderSide(color: i == 0 ? const Color(0x00000000) : t.hair)),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(checks[i].title, style: context.tx.mrow.copyWith(color: t.muted)),
                                      Text(checks[i].detail, style: context.tx.srowSmall),
                                    ],
                                  ),
                                ),
                                if (checks[i].ok)
                                  Text('OK', style: context.tx.mrow.copyWith(color: t.lo))
                                else
                                  AddButton(
                                    label: 'Fix',
                                    onTap: () async {
                                      final fix = checks[i].fix;
                                      if (fix != null) await fix();
                                      await _load();
                                    },
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                CalyxButton(
                  label: 'Recheck',
                  onTap: () async {
                    await _load();
                    final allOk = _checks?.isNotEmpty == true && _checks!.every((c) => c.ok);
                    actions.recheckResult(allOk);
                  },
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'Alerts are scheduled ${Assumptions.horizonDays} days ahead.',
                    style: context.tx.srowSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
