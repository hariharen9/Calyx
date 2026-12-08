import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// Notification Health (PLAN.md 3.K.3): rows for Notifications, Exact alarms,
/// Full-screen alarms and Battery optimization with a Fix action each.
/// The real permission checks land in Phase 4; this sheet renders the four
/// mock rows with their status and a "Recheck" action.
class NotificationHealthSheet extends ConsumerWidget {
  const NotificationHealthSheet({super.key});

  static const List<(String, String)> rows = <(String, String)>[
    ('Notifications', 'Notifications are enabled'),
    ('Exact alarms', 'Exact alarms are allowed'),
    ('Full-screen alarms', 'Full-screen alarms are allowed'),
    ('Battery optimization', 'Battery optimization is off'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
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
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  child: Column(
                    children: <Widget>[
                      for (final r in rows)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: t.hair))),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(r.$1, style: context.tx.mrow.copyWith(color: t.muted)),
                                    Text(r.$2, style: context.tx.srowSmall),
                                  ],
                                ),
                              ),
                              Text('OK', style: context.tx.mrow.copyWith(color: t.lo)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                CalyxButton(label: 'Recheck', onTap: actions.recheckHealth),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
