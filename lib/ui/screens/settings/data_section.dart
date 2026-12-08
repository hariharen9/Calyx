import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../screen_exports.dart';

/// "Your data": Backup, Calendar file (.ics), Demo data and Clear all data.

class DataSection extends ConsumerWidget {
  const DataSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(appActionsProvider);
    final t = context.t;
    return SurfaceCard(
      child: Column(
        children: <Widget>[
          Srow(
            title: 'Backup',
            sub: 'One file with everything',
            trailing: RowActions(
              children: <Widget>[
                AddButton(label: 'Export', onTap: actions.exportBackup),
                AddButton(label: 'Import', onTap: actions.importBackup),
              ],
            ),
          ),
          Srow(
            title: 'Calendar file (.ics)',
            sub: 'Works with any calendar app',
            trailing: RowActions(
              children: <Widget>[
                AddButton(label: 'Export', onTap: actions.exportIcs),
                AddButton(label: 'Import', onTap: actions.importIcs),
              ],
            ),
          ),
          Srow(
            title: 'Demo data',
            sub: 'Reset to the sample schedule',
            trailing: AddButton(
              label: 'Load',
              onTap: () => ref.read(navProvider.notifier).openSheet(
                    const SheetRoute(kind: SheetKind.confirm, payload: 'demo'),
                  ),
            ),
          ),
          Srow(
            title: 'Clear all data',
            titleColor: t.hi,
            sub: 'Removes events, tasks, logs and countdowns',
            trailing: AddButton(label: 'Clear', color: t.hi, onTap: actions.clearAll),
          ),
        ],
      ),
    );
  }
}

/// Copy strings shared with tests.
class DataCopy {
  const DataCopy._();
  static const String exported = 'Backup exported';
  static const String pickBackup = 'Pick a backup file to import';
  static const String icsExported = 'Calendar exported as .ics';
  static const String pickIcs = 'Pick an .ics file to import';
  static const String demoLoaded = 'Demo schedule loaded';
  static const String cleared = 'Everything cleared';
  static const String lastEntry = Assumptions.lastEntry;
}
