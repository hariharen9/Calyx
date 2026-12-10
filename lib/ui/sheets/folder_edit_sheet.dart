import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/note_page.dart';
import '../screens/screen_exports.dart';

/// Create or edit a [PageFolder].
class FolderEditSheet extends ConsumerStatefulWidget {
  const FolderEditSheet({super.key, this.folderId});

  final String? folderId;

  @override
  ConsumerState<FolderEditSheet> createState() => _FolderEditSheetState();
}

class _FolderEditSheetState extends ConsumerState<FolderEditSheet> {
  final TextEditingController _nameCtl = TextEditingController();
  String _emoji = '📁';
  int _k = 1;
  bool _loaded = false;
  int _shake = 0;

  @override
  void dispose() {
    _nameCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    final folders = foldersOrEmpty(ref.watch(foldersProvider));

    PageFolder? existing;
    if (widget.folderId != null) {
      for (final f in folders) {
        if (f.id == widget.folderId) {
          existing = f;
          break;
        }
      }
    }
    if (!_loaded && existing != null) {
      _loaded = true;
      _nameCtl.text = existing.name;
      _emoji = existing.emoji;
      _k = existing.k;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const GrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(existing == null ? 'New folder' : 'Edit folder', style: tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 14),
                Inp(
                  controller: _nameCtl,
                  placeholder: 'Folder name (e.g. Work, Ideas)',
                  autofocus: existing == null,
                  shakeKey: _shake,
                ),
                const SizedBox(height: 14),
                Text('Icon', style: tx.fld),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final em in kCuratedFolderEmojis)
                      GestureDetector(
                        onTap: () => setState(() => _emoji = em),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _emoji == em ? t.accentSoft : t.surface,
                            borderRadius: BorderRadius.circular(t.rMd),
                            border: Border.all(color: _emoji == em ? t.accent : t.line),
                          ),
                          alignment: Alignment.center,
                          child: Text(em, style: const TextStyle(fontSize: 20)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text('Colour', style: tx.fld),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    for (var kk = 1; kk <= 5; kk++)
                      GestureDetector(
                        onTap: () => setState(() => _k = kk),
                        child: Container(
                          width: 34,
                          height: 34,
                          margin: const EdgeInsets.only(right: 10),
                          decoration: BoxDecoration(
                            color: t.ck(kk),
                            shape: BoxShape.circle,
                            border: _k == kk ? Border.all(color: t.text, width: 2.5) : null,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                CalyxButton(
                  label: existing == null ? 'Create folder' : 'Save folder',
                  onTap: () {
                    final name = _nameCtl.text.trim();
                    if (name.isEmpty) {
                      setState(() => _shake++);
                      return;
                    }
                    final next = (existing ?? PageFolder(id: newId(), name: name, sortOrder: folders.length))
                        .copyWith(name: name, emoji: _emoji, k: _k);
                    actions.saveFolder(next);
                  },
                ),
                if (existing != null) ...<Widget>[
                  const SizedBox(height: 10),
                  CalyxButton(
                    label: 'Delete folder',
                    kind: BtnKind.danger,
                    small: true,
                    icon: 'trash',
                    onTap: () => actions.deleteFolder(existing!.id),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
