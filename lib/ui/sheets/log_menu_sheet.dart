import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// `logmenu` sheet — manage the log (delete) or one entry (edit / delete).
class LogMenuSheet extends ConsumerStatefulWidget {
  const LogMenuSheet({super.key, required this.logId, this.entryId});

  final String logId;
  final String? entryId;

  @override
  ConsumerState<LogMenuSheet> createState() => _LogMenuSheetState();
}

class _LogMenuSheetState extends ConsumerState<LogMenuSheet> {
  final TextEditingController costCtl = TextEditingController();
  final TextEditingController noteCtl = TextEditingController();
  bool editing = false;

  @override
  void initState() {
    super.initState();
    editing = widget.entryId != null;
    if (widget.entryId != null) {
      final log = ref.read(logsWithStatsProvider).where((l) => l.def.id == widget.logId).firstOrNull;
      final entry = log?.stats.entries.where((e) => e.id == widget.entryId).firstOrNull;
      if (entry != null) {
        costCtl.text = entry.cost == 0 ? '' : entry.cost.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
        noteCtl.text = entry.note;
      }
    }
  }

  @override
  void dispose() {
    costCtl.dispose();
    noteCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final actions = ref.read(appActionsProvider);
    final log = ref.watch(logsWithStatsProvider).where((l) => l.def.id == widget.logId).firstOrNull;
    final name = log?.def.name ?? '';
    if (!editing) {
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
                  Text('Manage log', style: context.tx.shead.copyWith(color: t.text)),
                  const SizedBox(height: 4),
                  Text(name, style: context.tx.sheadSmall),
                  const SizedBox(height: 16),
                  CalyxButton(
                    label: 'Rename log',
                    kind: BtnKind.secondary,
                    icon: 'edit',
                    onTap: () => setState(() => editing = true),
                  ),
                  const SizedBox(height: 10),
                  CalyxButton(label: 'Delete this log', kind: BtnKind.danger, icon: 'trash', onTap: () => actions.deleteLog(widget.logId)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final entry = log?.stats.entries.where((e) => e.id == widget.entryId).firstOrNull;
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
                Text('Edit entry', style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text(name, style: context.tx.sheadSmall),
                const SizedBox(height: 14),
                Fld(label: 'Cost', child: Inp(controller: costCtl, keyboardType: TextInputType.numberWithOptions(decimal: true), placeholder: '0.00')),
                Fld(label: 'Note', child: Inp(controller: noteCtl, placeholder: 'No note')),
                const SizedBox(height: 8),
                CalyxButton(
                  label: 'Save changes',
                  icon: 'check',
                  onTap: () {
                    if (entry != null) {
                      actions.updateEntry(entry.copyWith(cost: double.tryParse(costCtl.text) ?? 0, note: noteCtl.text.trim()));
                    }
                    ref.read(navProvider.notifier).closeSheet();
                  },
                ),
                const SizedBox(height: 10),
                CalyxButton(
                  label: 'Delete entry',
                  kind: BtnKind.danger,
                  small: true,
                  icon: 'trash',
                  onTap: () async {
                    ref.read(navProvider.notifier).closeSheet();
                    if (widget.entryId != null) await actions.deleteEntry(widget.logId, widget.entryId!);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
