import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/note_page.dart';
import '../screen_exports.dart';
import 'page_cover.dart';

/// 5th Main Tab: Notion-inspired minimal Pages, Folders, Tags & Templates library.
class PagesScreen extends ConsumerStatefulWidget {
  const PagesScreen({super.key, required this.navSeq});

  final int navSeq;

  @override
  ConsumerState<PagesScreen> createState() => _PagesScreenState();
}

class _PagesScreenState extends ConsumerState<PagesScreen> {
  final TextEditingController _searchCtl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  /// `null` = All, `'__pinned__'` = Pinned, `'__unfiled__'` = Unfiled, else folderId.
  String? _selectedFolder;
  String? _selectedTag;
  bool _gridMode = true;
  NotePage? _contextPage;

  @override
  void dispose() {
    _searchCtl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  String _relativeDate(int epochMs, DateTime now) {
    if (epochMs <= 0) return 'Just now';
    final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final diff = now.difference(d);
    if (diff.inMinutes < 2) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24 && ymd(d) == ymd(now)) return '${diff.inHours}h ago';
    return dayLabel(ymd(d), today: ymd(now), short: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final actions = ref.read(appActionsProvider);
    final now = ref.watch(clockProvider).now();
    final folders = foldersOrEmpty(ref.watch(foldersProvider));
    final allPages = pagesOrEmpty(ref.watch(pagesProvider));
    final q = _searchCtl.text.trim().toLowerCase();

    final folderMap = <String, PageFolder>{for (final f in folders) f.id: f};

    // Collect distinct tags across all pages.
    final allTags = <String>{
      for (final p in allPages) ...p.tags,
    }.toList()
      ..sort();

    final filtered = allPages.where((p) {
      if (_selectedFolder == '__pinned__' && !p.pinned) return false;
      if (_selectedFolder == '__unfiled__' && p.folderId != null) return false;
      if (_selectedFolder != null &&
          _selectedFolder != '__pinned__' &&
          _selectedFolder != '__unfiled__' &&
          p.folderId != _selectedFolder) {
        return false;
      }
      if (_selectedTag != null && !p.tags.contains(_selectedTag)) return false;
      if (q.isNotEmpty) {
        final matchTitle = p.title.toLowerCase().contains(q);
        final matchTags = p.tags.any((tag) => tag.toLowerCase().contains(q));
        final matchBlocks = p.blocks.any((b) => '${b.text} ${b.detail}'.toLowerCase().contains(q));
        if (!matchTitle && !matchTags && !matchBlocks) return false;
      }
      return true;
    }).toList();

    final pinnedCount = allPages.where((p) => p.pinned).length;
    final unfiledCount = allPages.where((p) => p.folderId == null).length;

    Widget stg(int i, Widget child) => Staggered(
          key: ValueKey<String>('pages-${widget.navSeq}-$i'),
          index: i,
          child: child,
        );

    return Stack(
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Top Header
            stg(
              0,
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Pages', style: tx.h1.copyWith(color: t.text)),
                          const SizedBox(height: 2),
                          Text(
                            '${allPages.length} ${allPages.length == 1 ? 'page' : 'pages'} · ${folders.length} ${folders.length == 1 ? 'folder' : 'folders'}',
                            style: tx.topSub,
                          ),
                        ],
                      ),
                    ),
                    IconBtn(
                      icon: _gridMode ? 'more' : 'book',
                      label: _gridMode ? 'List view' : 'Grid view',
                      onTap: () {
                        actions.buzz(Haptics.tapSmall);
                        setState(() => _gridMode = !_gridMode);
                      },
                    ),
                    const SizedBox(width: 8),
                    PillBtn(
                      label: '+ Folder',
                      onTap: () => actions.openFolderEdit(),
                    ),
                  ],
                ),
              ),
            ),

            // Search Bar
            stg(
              1,
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(t.rPill),
                  border: Border.all(color: _searchFocus.hasFocus ? t.accent : t.line, width: t.bw > 0 ? t.bw : 1),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: <Widget>[
                    CalyxIcon('search', size: 16, color: t.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: <Widget>[
                          if (_searchCtl.text.isEmpty)
                            IgnorePointer(
                              child: Text('Search pages, ideas, #tags…', style: tx.body(14, color: t.muted)),
                            ),
                          EditableText(
                            controller: _searchCtl,
                            focusNode: _searchFocus,
                            style: tx.body(14, weight: FontWeight.w500, color: t.text),
                            cursorColor: t.accent,
                            backgroundCursorColor: t.muted,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                    if (_searchCtl.text.isNotEmpty)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          _searchCtl.clear();
                          setState(() {});
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: CalyxIcon('x', size: 14, color: t.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Folder Pills Strip
            stg(
              2,
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _FolderChip(
                      label: 'All',
                      count: allPages.length,
                      selected: _selectedFolder == null,
                      onTap: () => setState(() => _selectedFolder = null),
                    ),
                    if (pinnedCount > 0)
                      _FolderChip(
                        label: '📌 Pinned',
                        count: pinnedCount,
                        selected: _selectedFolder == '__pinned__',
                        onTap: () => setState(() => _selectedFolder = '__pinned__'),
                      ),
                    for (final f in folders)
                      GestureDetector(
                        onLongPress: () => actions.openFolderEdit(folderId: f.id),
                        child: _FolderChip(
                          label: '${f.emoji} ${f.name}',
                          count: allPages.where((p) => p.folderId == f.id).length,
                          accent: t.ck(f.k),
                          selected: _selectedFolder == f.id,
                          onTap: () => setState(() => _selectedFolder = f.id),
                        ),
                      ),
                    if (unfiledCount > 0)
                      _FolderChip(
                        label: 'Unfiled',
                        count: unfiledCount,
                        selected: _selectedFolder == '__unfiled__',
                        onTap: () => setState(() => _selectedFolder = '__unfiled__'),
                      ),
                  ],
                ),
              ),
            ),

            // Tag Filter Row
            if (allTags.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final tag in allTags)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: CalyxChip(
                          label: '#$tag',
                          selected: _selectedTag == tag,
                          onTap: () => setState(() => _selectedTag = _selectedTag == tag ? null : tag),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),

            // Pages Grid / List or Empty State
            if (filtered.isEmpty)
              SurfaceCard(
                child: EmptyBox(
                  icon: 'note',
                  message: allPages.isEmpty
                      ? 'A quiet studio for notes, specs, reading highlights and daily journals.'
                      : 'No pages match your current filter.',
                  footer: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AddButton(
                        label: 'Blank page',
                        icon: 'plus',
                        onTap: () => actions.createPageFromTemplate(
                          kPageTemplates.first,
                          folderId: (_selectedFolder != null && !_selectedFolder!.startsWith('__'))
                              ? _selectedFolder
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      AddButton(
                        label: 'Templates',
                        icon: 'spark',
                        onTap: () => actions.openPageTemplates(
                          folderId: (_selectedFolder != null && !_selectedFolder!.startsWith('__'))
                              ? _selectedFolder
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_gridMode)
              LayoutBuilder(
                builder: (context, constraints) {
                  final avail = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : (MediaQuery.sizeOf(context).width - 32);
                  final cols = avail >= 780 ? 3 : 2;
                  final width = (avail - 12 * (cols - 1)) / cols;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: <Widget>[
                      for (var i = 0; i < filtered.length; i++)
                        SizedBox(
                          width: width,
                          child: _PageGalleryCard(
                            page: filtered[i],
                            folder: filtered[i].folderId == null ? null : folderMap[filtered[i].folderId!],
                            updatedLabel: _relativeDate(filtered[i].updatedAt, now),
                            onTap: () => actions.openPageEditor(filtered[i].id),
                            onLongPress: () {
                              actions.buzz(Haptics.tapSmall);
                              setState(() => _contextPage = filtered[i]);
                            },
                          ),
                        ),
                    ],
                  );
                },
              )
            else
              SurfaceCard(
                child: Column(
                  children: <Widget>[
                    for (var i = 0; i < filtered.length; i++)
                      _PageListTile(
                        page: filtered[i],
                        folder: filtered[i].folderId == null ? null : folderMap[filtered[i].folderId!],
                        updatedLabel: _relativeDate(filtered[i].updatedAt, now),
                        showTopBorder: i > 0,
                        onTap: () => actions.openPageEditor(filtered[i].id),
                        onLongPress: () {
                          actions.buzz(Haptics.tapSmall);
                          setState(() => _contextPage = filtered[i]);
                        },
                      ),
                  ],
                ),
              ),

            // Quick Templates Strip
            const SectionHead('Start from a template', margin: EdgeInsets.fromLTRB(4, 22, 4, 10)),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final tpl in kPageTemplates)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => actions.createPageFromTemplate(
                          tpl,
                          folderId: (_selectedFolder != null && !_selectedFolder!.startsWith('__'))
                              ? _selectedFolder
                              : null,
                        ),
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(12),
                          child: SizedBox(
                            width: 132,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Text(tpl.emoji, style: const TextStyle(fontSize: 20)),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: CalyxTokens.mixTransparent(t.ck(tpl.k), 15),
                                        borderRadius: BorderRadius.circular(t.rPill),
                                      ),
                                      child: Text(
                                        tpl.style.label,
                                        style: tx.body(10, weight: FontWeight.w700, color: t.ck(tpl.k)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  tpl.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tx.body(13.5, weight: FontWeight.w700, color: t.text),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tpl.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: tx.body(11.5, color: t.muted, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),

        // Inline Quick Action Drawer on Long-Press
        if (_contextPage != null)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _contextPage = null),
              child: ColoredBox(
                color: t.backdrop,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
                            child: Row(
                              children: <Widget>[
                                Text(_contextPage!.emoji, style: const TextStyle(fontSize: 22)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _contextPage!.title.isEmpty ? 'Untitled page' : _contextPage!.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: tx.body(16, weight: FontWeight.w700, color: t.text),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Srow(
                            title: _contextPage!.pinned ? 'Unpin page' : 'Pin to top',
                            trailing: const SrowChevron(),
                            onTap: () {
                              final p = _contextPage!;
                              setState(() => _contextPage = null);
                              actions.togglePagePin(p.id);
                            },
                          ),
                          Srow(
                            title: 'Duplicate page',
                            trailing: const SrowChevron(),
                            onTap: () {
                              final p = _contextPage!;
                              setState(() => _contextPage = null);
                              actions.duplicatePage(p.id);
                            },
                          ),
                          Srow(
                            title: 'Delete page',
                            trailing: CalyxIcon('trash', size: 16, color: t.hi),
                            onTap: () {
                              final p = _contextPage!;
                              setState(() => _contextPage = null);
                              actions.deletePage(p.id);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.accent,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final c = accent ?? t.accent;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? CalyxTokens.mixTransparent(c, 16) : t.surface,
            borderRadius: BorderRadius.circular(t.rPill),
            border: Border.all(color: selected ? c : t.line, width: selected ? 1.5 : (t.bw > 0 ? t.bw : 1)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: tx.body(12.5, weight: FontWeight.w700, color: selected ? c : t.text),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: tx.body(11.5, weight: FontWeight.w600, color: selected ? c : t.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageGalleryCard extends StatelessWidget {
  const _PageGalleryCard({
    required this.page,
    required this.folder,
    required this.updatedLabel,
    required this.onTap,
    required this.onLongPress,
  });

  final NotePage page;
  final PageFolder? folder;
  final String updatedLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final accent = t.ck(page.k);
    final hasCover = page.cover != CoverPattern.none;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(t.rLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (hasCover)
                PageCoverBanner(pattern: page.cover, accentColor: accent, height: 52)
              else
                Container(
                  height: 6,
                  color: CalyxTokens.mixTransparent(accent, 45),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(page.emoji, style: const TextStyle(fontSize: 20)),
                        const Spacer(),
                        if (page.pinned)
                          const Text('📌', style: TextStyle(fontSize: 12))
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: t.surface2,
                              borderRadius: BorderRadius.circular(t.rPill),
                            ),
                            child: Text(page.style.label, style: tx.body(10, weight: FontWeight.w700, color: t.muted)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      page.title.isEmpty ? 'Untitled' : page.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tx.body(14.5, weight: FontWeight.w700, color: t.text, height: 1.25).copyWith(
                            fontFamily: page.style == PageStyle.editorial || page.style == PageStyle.journal
                                ? 'Georgia'
                                : (page.style == PageStyle.mono ? 'monospace' : null),
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      page.plainSnippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tx.body(12, color: t.muted, height: 1.35),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        if (folder != null) ...<Widget>[
                          Flexible(
                            child: Text(
                              '${folder!.emoji} ${folder!.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tx.body(11, weight: FontWeight.w600, color: accent),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (page.todoTotal > 0) ...<Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: CalyxTokens.mixTransparent(accent, 14),
                              borderRadius: BorderRadius.circular(t.rPill),
                            ),
                            child: Text(
                              '${page.todoDone}/${page.todoTotal}',
                              style: tx.body(10.5, weight: FontWeight.w700, color: accent),
                            ),
                          ),
                          const Spacer(),
                        ] else
                          const Spacer(),
                        Text(updatedLabel, style: tx.body(10.5, color: t.muted)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageListTile extends StatelessWidget {
  const _PageListTile({
    required this.page,
    required this.folder,
    required this.updatedLabel,
    required this.showTopBorder,
    required this.onTap,
    required this.onLongPress,
  });

  final NotePage page;
  final PageFolder? folder;
  final String updatedLabel;
  final bool showTopBorder;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final tx = context.tx;
    final accent = t.ck(page.k);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(border: showTopBorder ? Border(top: BorderSide(color: t.hair)) : null),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: CalyxTokens.mixTransparent(accent, 14),
                borderRadius: BorderRadius.circular(t.rMd),
              ),
              alignment: Alignment.center,
              child: Text(page.emoji, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          page.title.isEmpty ? 'Untitled' : page.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tx.body(15, weight: FontWeight.w700, color: t.text),
                        ),
                      ),
                      if (page.pinned) ...<Widget>[
                        const SizedBox(width: 4),
                        const Text('📌', style: TextStyle(fontSize: 12)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${folder != null ? '${folder!.name} · ' : ''}${page.plainSnippet}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tx.body(12.5, color: t.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(updatedLabel, style: tx.body(11, weight: FontWeight.w600, color: t.muted)),
                const SizedBox(height: 3),
                Text(page.style.label, style: tx.body(10.5, weight: FontWeight.w700, color: accent)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
