import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/screen_exports.dart';

/// `backdateSheet` — pick a past date and an optional cost and note.
class BackdateSheet extends ConsumerStatefulWidget {
  const BackdateSheet({super.key, required this.logId});

  final String logId;

  @override
  ConsumerState<BackdateSheet> createState() => _BackdateSheetState();
}

class _BackdateSheetState extends ConsumerState<BackdateSheet> {
  late String date;
  final TextEditingController costCtl = TextEditingController();
  final TextEditingController noteCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    date = addKey(ymd(ref.read(clockProvider).now()), -1);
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
    final today = ref.watch(todayProvider);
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
                Text('Backdate entry', style: context.tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text('When did it happen?', style: context.tx.sheadSmall),
                const SizedBox(height: 14),
                DateField(label: 'Date', value: date, first: addKey(today, -3650), last: today, onChanged: (v) => setState(() => date = v)),
                Fld(label: 'Cost (optional)', child: Inp(controller: costCtl, keyboardType: TextInputType.numberWithOptions(decimal: true), placeholder: '0.00')),
                Fld(label: 'Note (optional)', child: Inp(controller: noteCtl, placeholder: 'What happened?')),
                const SizedBox(height: 8),
                CalyxButton(
                  label: 'Add entry',
                  icon: 'check',
                  onTap: () async {
                    await actions.backdate(widget.logId, date);
                    final log = ref.read(logsWithStatsProvider).where((l) => l.def.id == widget.logId).firstOrNull;
                    final entry = log?.stats.entries.firstOrNull;
                    final cost = double.tryParse(costCtl.text);
                    if (entry != null && (cost != null || noteCtl.text.trim().isNotEmpty)) {
                      await actions.updateEntry(entry.copyWith(cost: cost ?? entry.cost, note: noteCtl.text.trim()));
                    }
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
