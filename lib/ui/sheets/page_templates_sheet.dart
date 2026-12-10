import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/note_page.dart';
import '../screens/screen_exports.dart';

/// Sheet for creating a new page from blank or curated templates.
class PageTemplatesSheet extends ConsumerStatefulWidget {
  const PageTemplatesSheet({super.key, this.folderId, this.linkedItemId});

  final String? folderId;
  final String? linkedItemId;

  @override
  ConsumerState<PageTemplatesSheet> createState() => _PageTemplatesSheetState();
}

class _PageTemplatesSheetState extends ConsumerState<PageTemplatesSheet> {
  final TextEditingController _titleCtl = TextEditingController();
  late String? _folderId = widget.folderId;

  @override
  void dispose() {
    _titleCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    final folders = foldersOrEmpty(ref.watch(foldersProvider));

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
                Text('New page', style: tx.shead.copyWith(color: t.text)),
                const SizedBox(height: 4),
                Text('Pick a template or start with a blank canvas', style: tx.sheadSmall),
                const SizedBox(height: 14),
                Inp(
                  controller: _titleCtl,
                  placeholder: 'Optional page title…',
                ),
                if (folders.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: CalyxChip(
                            label: 'Unfiled',
                            selected: _folderId == null,
                            onTap: () => setState(() => _folderId = null),
                          ),
                        ),
                        for (final f in folders)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: CalyxChip(
                              label: '${f.emoji} ${f.name}',
                              selected: _folderId == f.id,
                              onTap: () => setState(() => _folderId = f.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                for (var i = 0; i < kPageTemplates.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => actions.createPageFromTemplate(
                      kPageTemplates[i],
                      folderId: _folderId,
                      customTitle: _titleCtl.text.trim().isEmpty ? null : _titleCtl.text.trim(),
                      linkedItemId: widget.linkedItemId,
                    ),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: CalyxTokens.mixTransparent(t.ck(kPageTemplates[i].k), 15),
                              borderRadius: BorderRadius.circular(t.rMd),
                            ),
                            alignment: Alignment.center,
                            child: Text(kPageTemplates[i].emoji, style: const TextStyle(fontSize: 21)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(kPageTemplates[i].name, style: tx.body(15, weight: FontWeight.w700, color: t.text)),
                                const SizedBox(height: 2),
                                Text(kPageTemplates[i].description, style: tx.body(12.5, color: t.muted)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: t.surface2,
                              borderRadius: BorderRadius.circular(t.rPill),
                            ),
                            child: Text(
                              kPageTemplates[i].style.label,
                              style: tx.body(11, weight: FontWeight.w700, color: t.ck(kPageTemplates[i].k)),
                            ),
                          ),
                        ],
                      ),
                    ),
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
